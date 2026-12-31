<?php

declare(strict_types=1);

namespace App\Modules\Credits\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Credits\Models\AddonPack;
use App\Modules\Credits\Models\CreditTransaction;
use App\Modules\Credits\Support\CreditLedger;
use App\Modules\Credits\Support\Credits;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use App\Support\Phone;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

/** One dentist in the admin dashboard: profile (editable), AI credits, add-on grants and usage history. */
final class AdminDentistController
{
    public function __construct(private readonly CreditLedger $ledger, private readonly AuditLogger $audit) {}

    public function show(string $id): JsonResponse
    {
        $dentist = $this->dentist($id);

        return response()->json(['data' => $this->detail($dentist)]);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        $dentist = $this->dentist($id);
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'min:3', 'max:120'],
            'phone' => ['sometimes', 'string', 'max:20'],
            'email' => ['sometimes', 'nullable', 'email', 'max:255', Rule::unique('users', 'email')->ignore($dentist->id)],
            'specialty' => ['sometimes', 'nullable', 'string', 'max:80'],
            'city' => ['sometimes', 'nullable', 'string', 'max:60'],
            'facility_name' => ['sometimes', 'nullable', 'string', 'max:160'],
            'scfhs_license_no' => ['sometimes', 'nullable', 'string', 'max:40', 'regex:/^[0-9A-Za-z\-]+$/'],
        ]);
        if (array_key_exists('phone', $data)) {
            $data['phone_e164'] = Phone::normalizeSaudiMobile($data['phone']) ?? throw ValidationException::withMessages(['phone' => 'رقم الجوال غير صحيح.']);
            if (User::query()->where('phone_e164', $data['phone_e164'])->whereKeyNot($dentist->id)->exists()) {
                throw ValidationException::withMessages(['phone' => 'رقم الجوال مستخدم في حساب آخر.']);
            }
        }

        DB::transaction(function () use ($dentist, $data): void {
            $dentist->fill(array_intersect_key($data, array_flip(['name', 'email', 'phone_e164'])))->save();
            $profile = array_intersect_key($data, array_flip(['specialty', 'city', 'facility_name', 'scfhs_license_no']));
            if ($profile !== []) {
                $dentist->dentistProfile()->updateOrCreate(['user_id' => $dentist->id], $profile);
            }
        });
        // Field names only: values are personal data.
        $this->audit->record('admin.dentist_updated', null, $dentist, ['fields' => array_values(array_diff(array_keys($data), ['phone']))]);

        return response()->json(['data' => $this->detail($dentist->refresh())]);
    }

    public function setAllowance(Request $request, string $id): JsonResponse
    {
        $dentist = $this->dentist($id);
        $data = $request->validate(['credits' => ['required', 'numeric', 'min:0', 'max:10000000'], 'note' => ['nullable', 'string', 'max:240']]);
        $line = $this->ledger->setAllowance($dentist, Credits::toMicros((float) $data['credits']), $this->admin($request), $data['note'] ?? null);
        $this->audit->record('credits.allowance_set', null, $dentist, ['credits' => (float) $data['credits']]);

        return response()->json(['data' => ['transaction' => $line->toApi(true), 'credits' => $this->ledger->account($dentist->id)->summary()]]);
    }

    /** A pack (its credits and reference price), or a custom amount. */
    public function grantAddon(Request $request, string $id): JsonResponse
    {
        $dentist = $this->dentist($id);
        $data = $request->validate([
            'pack_id' => ['nullable', 'uuid', 'required_without:credits'],
            'credits' => ['nullable', 'numeric', 'min:1', 'max:10000000', 'required_without:pack_id'],
            'price_sar' => ['nullable', 'numeric', 'min:0', 'max:1000000'],
            'note' => ['nullable', 'string', 'max:240'],
        ]);
        $pack = isset($data['pack_id']) ? AddonPack::query()->where('active', true)->findOrFail($data['pack_id']) : null;
        $credits = isset($data['credits']) ? (float) $data['credits'] : (float) $pack?->credits;
        $price = isset($data['price_sar']) ? (float) $data['price_sar'] : null;
        $line = $this->ledger->grantAddon($dentist, Credits::toMicros($credits), $pack, $price, $this->admin($request), $data['note'] ?? null);
        $this->audit->record('credits.addon_granted', null, $dentist, ['credits' => $credits, 'pack_id' => $pack?->id]);

        return response()->json(['data' => ['transaction' => $line->toApi(true), 'credits' => $this->ledger->account($dentist->id)->summary()]], 201);
    }

    public function history(Request $request, string $id): JsonResponse
    {
        return response()->json(CreditController::historyPage($this->dentist($id)->id, $request, true));
    }

    /** @return array<string, mixed> */
    private function detail(User $u): array
    {
        $u->loadMissing('dentistProfile')->loadCount(['cases', 'consultations']);
        $usage = CreditTransaction::query()->where('user_id', $u->id)->where('type', 'usage')
            ->toBase()
            ->selectRaw('count(*) as requests, coalesce(sum(cost_micros), 0) as cost, coalesce(sum(cost_micros) filter (where waived), 0) as waived')->first();
        $tokens = DB::table('ai_runs')->where('user_id', $u->id)
            ->selectRaw('coalesce(sum(input_tokens), 0) as input, coalesce(sum(output_tokens), 0) as output, coalesce(sum(cache_read_tokens), 0) as cache_read, coalesce(sum(cache_write_tokens), 0) as cache_write')
            ->first();

        return [
            'id' => $u->id, 'name' => $u->name, 'phone' => $u->phone_e164, 'email' => $u->email, 'status' => $u->status->value,
            'specialty' => $u->dentistProfile?->specialty, 'city' => $u->dentistProfile?->city,
            'facility_name' => $u->dentistProfile?->facility_name, 'scfhs_license_no' => $u->dentistProfile?->scfhs_license_no,
            'joined_at' => $u->created_at->toIso8601ZuluString(), 'last_active_at' => $u->last_login_at?->toIso8601ZuluString(),
            'cases' => (int) $u->getAttribute('cases_count'), 'consultations' => (int) $u->getAttribute('consultations_count'),
            'credits' => CreditController::balance($this->ledger, $u->id),
            'usage' => [
                'requests' => (int) ($usage->requests ?? 0),
                'cost' => Credits::fromMicros((int) ($usage->cost ?? 0)),
                'cost_usd' => Credits::microsToUsd((int) ($usage->cost ?? 0)),
                'waived' => Credits::fromMicros((int) ($usage->waived ?? 0)),
                'tokens' => [
                    'input' => (int) ($tokens->input ?? 0), 'output' => (int) ($tokens->output ?? 0),
                    'cache_read' => (int) ($tokens->cache_read ?? 0), 'cache_write' => (int) ($tokens->cache_write ?? 0),
                ],
            ],
        ];
    }

    private function dentist(string $id): User
    {
        return User::query()->role(Role::Dentist->value)->whereKey($id)->firstOrFail();
    }

    private function admin(Request $request): User
    {
        /** @var User $user */
        $user = $request->user();

        return $user;
    }
}
