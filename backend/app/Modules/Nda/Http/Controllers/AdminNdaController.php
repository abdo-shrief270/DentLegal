<?php

declare(strict_types=1);

namespace App\Modules\Nda\Http\Controllers;

use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Modules\Nda\Actions\PublishNda;
use App\Modules\Nda\Actions\SaveNdaDraft;
use App\Modules\Nda\Models\NdaAcceptance;
use App\Modules\Nda\Models\NdaVersion;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * «اتفاقية عدم الإفصاح» in the portal (role admin): versions (one draft at a time), publish, and who accepted which
 * version, when, from where (`?format=csv` exports the same rows).
 */
final class AdminNdaController
{
    private const LIMIT = 1000;

    private const CSV_COLUMNS = ['accepted_at', 'dentist_name', 'signer_name', 'version', 'ip', 'app_version', 'platform', 'user_agent', 'content_sha256'];

    public function index(): JsonResponse
    {
        $versions = NdaVersion::query()->withCount('acceptances')->orderByDesc('version')->get();
        $current = $versions->first(fn (NdaVersion $v): bool => ! $v->isDraft());
        $names = User::withTrashed()->whereIn('id', $versions->pluck('published_by')->merge($versions->pluck('created_by'))->filter()->unique())->pluck('name', 'id');

        return response()->json([
            'data' => $versions->map(fn (NdaVersion $v): array => [
                ...NdaController::version($v),
                'status' => $v->isDraft() ? 'draft' : ($v->id === $current?->id ? 'current' : 'superseded'),
                'acceptances_count' => (int) $v->getAttribute('acceptances_count'),
                'created_by_name' => $v->created_by === null ? null : $names[$v->created_by] ?? null,
                'published_by_name' => $v->published_by === null ? null : $names[$v->published_by] ?? null,
                'created_at' => $v->created_at->toIso8601ZuluString(),
                'updated_at' => $v->updated_at->toIso8601ZuluString(),
            ])->values(),
            'meta' => [
                // Active dentists, to show «x of y accepted» for the current version.
                'dentists_count' => User::role(Role::Dentist->value)->where('status', UserStatus::Active)->count(),
            ],
        ]);
    }

    public function store(Request $request, SaveNdaDraft $save): JsonResponse
    {
        /** @var array{title: string, body_ar: string, body_en?: string|null} $data */
        $data = $request->validate(self::rules(required: true));

        return response()->json(['data' => NdaController::version($save->create($this->admin($request), $data))], 201);
    }

    public function update(Request $request, NdaVersion $ndaVersion, SaveNdaDraft $save): JsonResponse
    {
        /** @var array{title?: string, body_ar?: string, body_en?: string|null} $data */
        $data = $request->validate(self::rules(required: false));

        return response()->json(['data' => NdaController::version($save->update($this->admin($request), $ndaVersion, $data))]);
    }

    public function destroy(Request $request, NdaVersion $ndaVersion, SaveNdaDraft $save): Response
    {
        $save->delete($this->admin($request), $ndaVersion);

        return response()->noContent();
    }

    public function publish(Request $request, NdaVersion $ndaVersion, PublishNda $publish): JsonResponse
    {
        return response()->json(['data' => NdaController::version($publish($this->admin($request), $ndaVersion))]);
    }

    public function acceptances(Request $request): JsonResponse|StreamedResponse
    {
        $filters = $request->validate([
            'nda_version_id' => ['nullable', 'uuid'],
            'q' => ['nullable', 'string', 'max:100'],
            'from' => ['nullable', 'date'], 'to' => ['nullable', 'date'],
            'format' => ['nullable', 'in:json,csv'],
        ]);
        $rows = NdaAcceptance::query()->with('user:id,name')
            ->when($filters['nda_version_id'] ?? null, fn ($q, $id) => $q->where('nda_version_id', $id))
            ->when($filters['q'] ?? null, fn ($q, $term) => $q->whereHas('user', fn ($u) => $u->withTrashed()->where('name', 'ilike', '%'.addcslashes($term, '%_\\').'%')))
            ->when($filters['from'] ?? null, fn ($q, $d) => $q->where('accepted_at', '>=', $d))
            ->when($filters['to'] ?? null, fn ($q, $d) => $q->where('accepted_at', '<', now()->parse($d)->addDay()))
            ->orderByDesc('accepted_at')->orderByDesc('id')->limit(self::LIMIT)->get()
            ->map(fn (NdaAcceptance $a): array => [
                ...$a->toApi(),
                'dentist_id' => $a->user_id,
                'dentist_name' => $a->user?->name,
                'signer_name' => $a->signer_name,
                'ip' => $a->ip,
                'user_agent' => $a->user_agent,
                'app_version' => $a->app_version,
                'platform' => $a->platform,
            ])->values()->all();

        return ($filters['format'] ?? 'json') === 'csv' ? self::csv($rows) : response()->json(['data' => $rows]);
    }

    /** @return array<string, list<string>> */
    private static function rules(bool $required): array
    {
        $presence = $required ? 'required' : 'sometimes';

        return [
            'title' => [$presence, 'string', 'min:3', 'max:200'],
            'body_ar' => [$presence, 'string', 'min:20', 'max:60000'],
            'body_en' => ['nullable', 'string', 'max:60000'],
        ];
    }

    /**
     * UTF-8 with a BOM for Excel; cells that start with = + - @ are quoted against formula injection (as the
     * feedback export).
     *
     * @param  list<array<string, mixed>>  $rows
     */
    private static function csv(array $rows): StreamedResponse
    {
        return response()->streamDownload(function () use ($rows): void {
            $out = fopen('php://output', 'w');
            if ($out === false) {
                return;
            }
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, self::CSV_COLUMNS, escape: '');
            foreach ($rows as $row) {
                fputcsv($out, array_map(function (string $c) use ($row): string {
                    $value = (string) ($row[$c] ?? '');

                    return preg_match('/^[=+\-@\t\r]/', $value) === 1 ? "'".$value : $value;
                }, self::CSV_COLUMNS), escape: '');
            }
            fclose($out);
        }, 'nda-acceptances-'.now()->format('Y-m-d').'.csv', ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    private function admin(Request $request): User
    {
        /** @var User $admin */
        $admin = $request->user();

        return $admin;
    }
}
