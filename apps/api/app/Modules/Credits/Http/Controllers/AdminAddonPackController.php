<?php

declare(strict_types=1);

namespace App\Modules\Credits\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Credits\Models\AddonPack;
use App\Modules\Credits\Models\CreditTransaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** «الإضافات»: packs admins grant to dentists who paid outside the app. Packs are deactivated, never deleted (history keeps their name). */
final class AdminAddonPackController
{
    public function __construct(private readonly AuditLogger $audit) {}

    public function index(): JsonResponse
    {
        $packs = AddonPack::query()->orderByDesc('active')->orderBy('credits')->get();
        $granted = CreditTransaction::query()->where('type', 'addon')->whereNotNull('addon_pack_id')
            ->groupBy('addon_pack_id')->selectRaw('addon_pack_id, count(*) as n')->pluck('n', 'addon_pack_id');

        return response()->json(['data' => $packs->map(fn (AddonPack $p): array => [...$p->toApi(), 'times_granted' => (int) ($granted[$p->id] ?? 0)])]);
    }

    public function store(Request $request): JsonResponse
    {
        $pack = AddonPack::query()->create($this->validated($request, true));
        $this->audit->record('credits.pack_created', null, $pack, ['credits' => $pack->credits]);

        return response()->json(['data' => $pack->toApi()], 201);
    }

    public function update(Request $request, AddonPack $pack): JsonResponse
    {
        $pack->update($this->validated($request, false));
        $this->audit->record('credits.pack_updated', null, $pack, ['credits' => $pack->credits, 'active' => $pack->active]);

        return response()->json(['data' => $pack->toApi()]);
    }

    /** @return array<string, mixed> */
    private function validated(Request $request, bool $creating): array
    {
        $required = $creating ? 'required' : 'sometimes';

        return $request->validate([
            'name' => [$required, 'string', 'min:2', 'max:80'],
            'credits' => [$required, 'integer', 'min:1', 'max:10000000'],
            'price_sar' => ['sometimes', 'nullable', 'numeric', 'min:0', 'max:1000000'],
            'description' => ['sometimes', 'nullable', 'string', 'max:240'],
            'active' => ['sometimes', 'boolean'],
        ]);
    }
}
