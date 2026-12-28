<?php

declare(strict_types=1);

namespace App\Modules\Security\Http\Controllers;

use App\Modules\Security\Health\HealthProbe;
use App\Modules\Security\Models\SecurityEvent;
use App\Modules\Security\SecurityEventType;
use App\Modules\Security\Severity;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * «الأمان والمراقبة» (portal, admin): the security events with filters, counts for the last 24 hours and 7 days, and
 * the deep health check run from the server. Read-only. Gated by `can:admin.security.view` (SecurityAccess).
 */
final class AdminSecurityController
{
    private const PER_PAGE = 50;

    public function events(Request $request): JsonResponse
    {
        $f = $request->validate([
            'type' => ['nullable', Rule::enum(SecurityEventType::class)],
            'severity' => ['nullable', Rule::enum(Severity::class)],
            'user_id' => ['nullable', 'uuid'],
            'from' => ['nullable', 'date'],
            'to' => ['nullable', 'date'],
            'page' => ['nullable', 'integer', 'min:1'],
        ]);
        $page = SecurityEvent::query()->with(['user:id,name', 'user.roles'])
            ->when($f['type'] ?? null, fn (Builder $q, string $t) => $q->where('type', $t))
            ->when($f['severity'] ?? null, fn (Builder $q, string $s) => $q->where('severity', $s))
            ->when($f['user_id'] ?? null, fn (Builder $q, string $u) => $q->where('user_id', $u))
            ->when($f['from'] ?? null, fn (Builder $q, string $d) => $q->where('created_at', '>=', $d))
            ->when($f['to'] ?? null, fn (Builder $q, string $d) => $q->where('created_at', '<', now()->parse($d)->addDay()))
            ->orderByDesc('created_at')->orderByDesc('id')
            ->paginate(self::PER_PAGE);

        return response()->json([
            'data' => collect($page->items())->map(fn (SecurityEvent $e): array => [
                'id' => $e->id,
                'type' => $e->type->value,
                'severity' => $e->severity->value,
                'user' => $e->user === null ? null : ['id' => $e->user->id, 'name' => $e->user->name, 'role' => $e->user->primaryRole()?->value],
                'ip' => $e->ip,
                'details' => (object) $e->details,
                'created_at' => $e->created_at->toIso8601ZuluString(),
            ])->all(),
            'meta' => ['page' => $page->currentPage(), 'per_page' => $page->perPage(), 'total' => $page->total(), 'last_page' => $page->lastPage()],
        ]);
    }

    public function summary(): JsonResponse
    {
        $count = fn (int $hours): array => self::counts(SecurityEvent::query()->where('created_at', '>=', now()->subHours($hours)));
        $byType = SecurityEvent::query()->where('created_at', '>=', now()->subDays(7))
            ->toBase()->selectRaw('type, count(*) as n')->groupBy('type')->pluck('n', 'type')->map(fn ($n): int => (int) $n);

        return response()->json(['data' => [
            'last_24h' => $count(24),
            'last_7d' => $count(24 * 7),
            'by_type_7d' => (object) $byType->all(),
            'types' => array_map(fn (SecurityEventType $t): array => ['value' => $t->value, 'label' => $t->label(), 'severity' => $t->defaultSeverity()->value], SecurityEventType::cases()),
        ]]);
    }

    /** The deep health check, run here on the server (cached for a few seconds). */
    public function health(HealthProbe $probe): JsonResponse
    {
        return response()->json(['data' => $probe->run()]);
    }

    /**
     * @param  Builder<SecurityEvent>  $query
     * @return array{total: int, high: int, medium: int, low: int}
     */
    private static function counts(Builder $query): array
    {
        $row = $query->toBase()->selectRaw(
            "count(*) as total, count(*) filter (where severity = 'high') as high, count(*) filter (where severity = 'medium') as medium, count(*) filter (where severity = 'low') as low"
        )->first();

        return ['total' => (int) ($row->total ?? 0), 'high' => (int) ($row->high ?? 0), 'medium' => (int) ($row->medium ?? 0), 'low' => (int) ($row->low ?? 0)];
    }
}
