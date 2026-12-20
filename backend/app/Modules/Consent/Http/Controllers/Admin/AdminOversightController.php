<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers\Admin;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Docgen\DocgenClient;
use App\Modules\Consent\Docgen\DocgenException;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\ProposalStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Support\CursorMeta;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\ApiException;
use Carbon\CarbonImmutable;
use Illuminate\Database\Query\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Portal oversight of Dental Consent (docs/dental-consent-api.md §12.5, plan story C10.1): counts, clinics, the
 * consent event trail across clinics with a chain check, and the read-only settings. Counts and ids only: no patient
 * name, identifier or document text leaves these endpoints. Every read is written to `audit_logs` as
 * `dc.admin.viewed`.
 */
final class AdminOversightController
{
    /** Day filters of the audit list are read in the platform's default clinic time zone. */
    private const ZONE = 'Asia/Riyadh';

    public function __construct(
        private readonly AuditLogger $audit,
        private readonly ConsentEvents $events,
        private readonly DocgenClient $docgen,
    ) {}

    public function overview(): JsonResponse
    {
        $byStatus = array_fill_keys(array_map(fn (ConsentStatus $s): string => $s->value, ConsentStatus::cases()), 0);
        foreach (DB::table('consent_records')->selectRaw('status, count(*) as n')->groupBy('status')->get() as $row) {
            $byStatus[(string) $row->status] = (int) $row->n;
        }

        $byKind = array_fill_keys(array_map(fn (ConsentFileKind $k): string => $k->value, ConsentFileKind::cases()), ['files' => 0, 'bytes' => 0]);
        foreach (DB::table('consent_files')->selectRaw('kind, count(*) as files, coalesce(sum(size_bytes), 0) as bytes')->groupBy('kind')->get() as $row) {
            $byKind[(string) $row->kind] = ['files' => (int) $row->files, 'bytes' => (int) $row->bytes];
        }

        $active = DB::table('clinic_memberships')->where('status', MembershipStatus::Active->value);
        $doctorRoles = array_map(fn (MembershipRole $r): string => $r->value, array_filter(MembershipRole::cases(), fn (MembershipRole $r): bool => $r->actsAsDoctor()));

        $this->viewed('overview');

        return response()->json(['data' => [
            'clinics' => DB::table('clinics')->count(),
            'doctors' => (clone $active)->whereIn('role', $doctorRoles)->distinct()->count('user_id'),
            'staff' => (clone $active)->where('role', MembershipRole::Staff->value)->distinct()->count('user_id'),
            'consents_by_status' => $byStatus,
            'signed_last_30_days' => DB::table('consent_records')->where('signed_at', '>=', CarbonImmutable::now()->subDays(30))->count(),
            'pending_proposals' => DB::table('template_change_proposals')->where('status', ProposalStatus::Pending->value)->count(),
            'storage' => [
                'files' => array_sum(array_column($byKind, 'files')),
                'bytes' => array_sum(array_column($byKind, 'bytes')),
                'by_kind' => $byKind,
            ],
        ]]);
    }

    public function clinics(Request $request): JsonResponse
    {
        $data = $request->validate([
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ], ValidationMessages::with());
        $doctorRoles = array_map(fn (MembershipRole $r): string => $r->value, array_filter(MembershipRole::cases(), fn (MembershipRole $r): bool => $r->actsAsDoctor()));
        $members = fn (bool $doctorsOnly) => fn (Builder $q) => $q->from('clinic_memberships')->selectRaw('count(*)')
            ->whereColumn('clinic_memberships.clinic_id', 'clinics.id')->where('clinic_memberships.status', MembershipStatus::Active->value)
            ->when($doctorsOnly, fn (Builder $q) => $q->whereIn('clinic_memberships.role', $doctorRoles));
        $q = trim((string) ($data['q'] ?? ''));

        $page = DB::table('clinics')
            ->select(['clinics.id', 'clinics.name_ar', 'clinics.name_en', 'clinics.city', 'clinics.status', 'clinics.is_demo', 'clinics.created_at'])
            ->selectSub($members(false), 'members_count')
            ->selectSub($members(true), 'doctors_count')
            ->selectSub(fn (Builder $s) => $s->from('consent_records')->selectRaw('count(*)')->whereColumn('consent_records.clinic_id', 'clinics.id'), 'consents_count')
            ->selectSub(fn (Builder $s) => $s->from('consent_files')->selectRaw('coalesce(sum(size_bytes), 0)')->whereColumn('consent_files.clinic_id', 'clinics.id'), 'storage_bytes')
            ->when($q !== '', function (Builder $b) use ($q): void {
                $like = '%'.addcslashes($q, '\\%_').'%';
                $b->where(fn (Builder $w) => $w->where('clinics.name_ar', 'ilike', $like)->orWhere('clinics.name_en', 'ilike', $like));
            })
            ->orderByDesc('clinics.created_at')->orderByDesc('clinics.id')
            ->cursorPaginate((int) ($data['per_page'] ?? 50));

        $this->viewed('clinics');

        return response()->json([
            'data' => collect($page->items())->map(fn (object $c): array => [
                'id' => (string) $c->id,
                'name_ar' => (string) $c->name_ar,
                'name_en' => $c->name_en === null ? null : (string) $c->name_en,
                'city' => $c->city === null ? null : (string) $c->city,
                'status' => (string) $c->status,
                'is_demo' => (bool) $c->is_demo,
                'members_count' => (int) $c->members_count,
                'doctors_count' => (int) $c->doctors_count,
                'consents_count' => (int) $c->consents_count,
                'storage_bytes' => (int) $c->storage_bytes,
                'created_at' => self::iso($c->created_at),
            ])->values(),
            'meta' => CursorMeta::of($page),
        ]);
    }

    /**
     * PATCH /admin/dc/clinics/{clinic}: marks a clinic as a demo clinic or not (§6.6, §17.1). A demo clinic may use
     * draft template versions and its documents carry the demo watermark; used for the store-review and acceptance
     * demo accounts with synthetic patients. Existing consents keep the watermark they were made with.
     */
    public function updateClinic(Request $request, Clinic $clinic): JsonResponse
    {
        $data = $request->validate(['is_demo' => ['required', 'boolean']], ValidationMessages::with());
        $before = (bool) $clinic->is_demo;
        $clinic->forceFill(['is_demo' => (bool) $data['is_demo']])->save();
        if ($before !== (bool) $clinic->is_demo) {
            $this->audit->record('dc.admin.clinic_demo_changed', null, $clinic, ['is_demo' => (bool) $clinic->is_demo]);
        }

        return response()->json(['data' => ['id' => (string) $clinic->id, 'is_demo' => (bool) $clinic->is_demo]]);
    }

    public function audit(Request $request): JsonResponse
    {
        $data = $request->validate([
            'consent_number' => ['sometimes', 'nullable', 'string', 'max:40', 'regex:/^[A-Za-z0-9\-]+$/'],
            'event' => ['sometimes', 'nullable', 'string', 'max:500'],
            'from' => ['sometimes', 'nullable', 'date_format:Y-m-d'],
            'to' => ['sometimes', 'nullable', 'date_format:Y-m-d', 'after_or_equal:from'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ], ValidationMessages::with());
        // Event names are checked for shape, not against today's list: the trail keeps names a later release may
        // rename, and an unknown name simply matches nothing.
        $eventFilter = array_values(array_unique(array_filter(array_map('trim', explode(',', (string) ($data['event'] ?? ''))))));
        foreach ($eventFilter as $e) {
            if (preg_match('/^[a-z][a-z0-9_]{0,39}$/', $e) !== 1) {
                throw new ApiException(422, 'validation_failed', 'تحقق من البيانات المدخلة.', [
                    'fields' => ['event' => ['نوع الحدث غير صالح.']], 'codes' => ['event' => ['invalid_format']],
                ]);
            }
        }
        $number = strtoupper(trim((string) ($data['consent_number'] ?? '')));

        $page = DB::table('consent_events')
            ->join('consent_records', 'consent_records.id', '=', 'consent_events.consent_id')
            ->join('clinics', 'clinics.id', '=', 'consent_records.clinic_id')
            ->leftJoin('users', 'users.id', '=', 'consent_events.actor_id')
            ->select([
                'consent_events.id', 'consent_events.event', 'consent_events.occurred_at', 'consent_events.metadata',
                'consent_events.actor_id', 'consent_events.actor_role', 'users.name as actor_name',
                'consent_records.id as consent_id', 'consent_records.number', 'clinics.name_ar as clinic_name_ar', 'clinics.name_en as clinic_name_en',
            ])
            ->when($number !== '', fn (Builder $b) => $b->where('consent_records.number', 'like', addcslashes($number, '\\%_').'%'))
            ->when($eventFilter !== [], fn (Builder $b) => $b->whereIn('consent_events.event', $eventFilter))
            ->when($data['from'] ?? null, fn (Builder $b, string $d) => $b->where('consent_events.occurred_at', '>=', CarbonImmutable::parse($d, self::ZONE)->startOfDay()->utc()))
            ->when($data['to'] ?? null, fn (Builder $b, string $d) => $b->where('consent_events.occurred_at', '<', CarbonImmutable::parse($d, self::ZONE)->addDay()->startOfDay()->utc()))
            ->orderByDesc('consent_events.id')
            ->cursorPaginate((int) ($data['per_page'] ?? 50));

        $this->viewed('audit');

        return response()->json([
            'data' => collect($page->items())->map(fn (object $e): array => [
                'id' => (int) $e->id,
                'consent_id' => (string) $e->consent_id,
                'consent_number' => (string) $e->number,
                'clinic_name' => (string) $e->clinic_name_ar,
                'clinic_name_en' => $e->clinic_name_en === null ? null : (string) $e->clinic_name_en,
                'event' => (string) $e->event,
                'actor' => $e->actor_id === null && $e->actor_role === null ? null : [
                    'id' => $e->actor_id === null ? null : (string) $e->actor_id,
                    'name' => $e->actor_name === null ? null : (string) $e->actor_name,
                    'role' => $e->actor_role === null ? null : (string) $e->actor_role,
                ],
                'occurred_at' => self::iso($e->occurred_at),
                'metadata' => self::safeMetadata((string) $e->metadata),
            ])->values(),
            'meta' => CursorMeta::of($page),
        ]);
    }

    public function chain(string $number): JsonResponse
    {
        $consent = ConsentRecord::query()->with('clinic:id,name_ar,name_en')->where('number', strtoupper(trim($number)))->first()
            ?? throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
        $result = $this->events->verify($consent->id);
        $total = DB::table('consent_events')->where('consent_id', $consent->id)->count();
        // A consent with no events at all is broken too: `created` is written with the record (§8.6).
        $ok = $result->ok && $total > 0;

        $this->viewed('audit_chain', $consent);

        return response()->json(['data' => [
            'consent_id' => $consent->id,
            'consent_number' => $consent->number,
            'clinic_name' => $consent->clinic->name_ar,
            'ok' => $ok,
            'events' => $total,
            'checked' => $result->checked,
            'first_break_id' => $result->brokenAtEventId,
            'reason' => $ok ? null : ($result->reason ?? 'no_events'),
        ]]);
    }

    public function settings(): JsonResponse
    {
        try {
            $health = $this->docgen->health(timeout: 2);
            $docgen = [
                'reachable' => true,
                'status' => is_string($health['status'] ?? null) ? $health['status'] : null,
                'version' => is_scalar($health['version'] ?? null) ? (string) $health['version'] : null,
                'components' => [
                    'tesseract' => is_scalar($health['tesseract'] ?? null) ? (string) $health['tesseract'] : null,
                    'weasyprint' => is_scalar($health['weasyprint'] ?? null) ? (string) $health['weasyprint'] : null,
                ],
            ];
        } catch (DocgenException) {
            $docgen = ['reachable' => false, 'status' => null, 'version' => null, 'components' => ['tesseract' => null, 'weasyprint' => null]];
        }

        $this->viewed('settings');

        return response()->json(['data' => [
            'digital_signature_provider' => ['id' => 'none', 'configured' => false],
            'docgen' => $docgen,
            'retention' => ['exam_sheet' => 'indefinite'],
        ]]);
    }

    private function viewed(string $view, ?ConsentRecord $subject = null): void
    {
        $this->audit->record('dc.admin.viewed', null, $subject, ['view' => $view]);
    }

    /**
     * Event metadata already holds ids, codes and counts only (ConsentEvents::assertSafeMetadata). Patient ids are
     * dropped as well, so nothing here points at a patient.
     *
     * @return array<string, mixed>
     */
    private static function safeMetadata(string $json): array
    {
        $metadata = (array) json_decode($json, true, 512, JSON_THROW_ON_ERROR);

        return array_filter($metadata, fn (mixed $v, int|string $k): bool => ! str_contains((string) $k, 'patient'), ARRAY_FILTER_USE_BOTH);
    }

    private static function iso(mixed $at): ?string
    {
        return $at === null ? null : CarbonImmutable::parse((string) $at)->utc()->toIso8601ZuluString();
    }
}
