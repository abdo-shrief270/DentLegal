<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\FieldErrors;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Query\Builder as QueryBuilder;
use Illuminate\Http\Request;

/**
 * The filters of `GET /dc/consents` (docs/dental-consent-api.md §12.4, plan story C9.1). Every filter is optional and
 * they are AND-ed on top of ConsentDirectory's query, so a search never leaves the caller's doctor and clinic, even
 * when a national ID or a name also exists for another doctor or clinic. Patient values are matched through the
 * keyed hashes of §4 only (PatientDirectory::search); nothing readable is compared in SQL.
 */
final class ConsentSearch
{
    public const PER_PAGE_DEFAULT = 20;

    public const PER_PAGE_MAX = 50;

    /** `DC-2026-000123`, `DC-2026-000123-GA`, or a prefix of one that has at least the year. */
    private const NUMBER_PATTERN = '/^DC-[0-9]{4}(-[0-9]{0,6}(-G?A?)?)?$/';

    public const AGE_MAX = 120;

    /**
     * @param  array<string, mixed>  $filters  validated by `validated()`
     */
    private function __construct(private readonly ConsentDirectory $consents, private readonly array $filters) {}

    /** Validates the query string (422 with field codes) and returns the search. */
    public static function fromRequest(ConsentDirectory $consents, Request $request): self
    {
        // Query strings carry booleans as words.
        if (in_array($request->query('has_ga'), ['true', 'false'], true)) {
            $request->merge(['has_ga' => $request->query('has_ga') === 'true' ? '1' : '0']);
        }
        $data = $request->validate([
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
            'status' => ['sometimes', 'nullable', 'string', 'max:300'],
            'kind' => ['sometimes', 'nullable', 'string', 'max:100'],
            'patient_id' => ['sometimes', 'nullable', 'uuid'],
            'procedure_id' => ['sometimes', 'nullable', 'uuid'],
            'specialty_id' => ['sometimes', 'nullable', 'uuid'],
            'from' => ['sometimes', 'nullable', 'date_format:Y-m-d'],
            'to' => ['sometimes', 'nullable', 'date_format:Y-m-d', 'after_or_equal:from'],
            'signed_from' => ['sometimes', 'nullable', 'date_format:Y-m-d'],
            'signed_to' => ['sometimes', 'nullable', 'date_format:Y-m-d', 'after_or_equal:signed_from'],
            'has_ga' => ['sometimes', 'nullable', 'boolean'],
            'age_min' => ['sometimes', 'nullable', 'integer', 'between:0,'.self::AGE_MAX],
            'age_max' => ['sometimes', 'nullable', 'integer', 'between:0,'.self::AGE_MAX],
            'sort' => ['sometimes', 'nullable', 'in:created_at,signed_at'],
            'per_page' => ['sometimes', 'integer', 'between:1,'.self::PER_PAGE_MAX],
        ], ValidationMessages::with([
            'to.after_or_equal' => 'تاريخ النهاية يكون في تاريخ البداية أو بعده.',
            'signed_to.after_or_equal' => 'تاريخ النهاية يكون في تاريخ البداية أو بعده.',
            'date_format' => 'التاريخ يُكتب بالصيغة YYYY-MM-DD.',
        ]));

        $errors = FieldErrors::make();
        if (isset($data['age_min'], $data['age_max']) && (int) $data['age_max'] < (int) $data['age_min']) {
            $errors->add('age_max', 'gte', 'العمر الأعلى لا يكون أقل من العمر الأدنى.');
        }
        $data['status'] = self::list($data['status'] ?? null, array_map(fn (ConsentStatus $s): string => $s->value, ConsentStatus::cases()), 'status', $errors);
        $data['kind'] = self::list($data['kind'] ?? null, array_map(fn (ConsentKind $k): string => $k->value, ConsentKind::cases()), 'kind', $errors);
        $errors->throwIfAny();

        return new self($consents, $data);
    }

    public function perPage(): int
    {
        return (int) ($this->filters['per_page'] ?? self::PER_PAGE_DEFAULT);
    }

    /** @return Builder<ConsentRecord> The filtered, ordered query of ConsentSummary rows. */
    public function query(): Builder
    {
        $f = $this->filters;
        $query = $this->consents->presentable();

        if (($q = trim((string) ($f['q'] ?? ''))) !== '') {
            $this->matchText($query, $q);
        }
        if ($f['status'] !== []) {
            $query->whereIn('consent_records.status', $f['status']);
        }
        if ($f['kind'] !== []) {
            $query->whereIn('consent_records.kind', $f['kind']);
        }
        if (($f['patient_id'] ?? null) !== null) {
            $query->where('consent_records.patient_id', strtolower((string) $f['patient_id']));
        }
        if (($f['procedure_id'] ?? null) !== null) {
            $query->whereExists(fn (QueryBuilder $s) => $s->selectRaw('1')->from('consent_procedures')
                ->whereColumn('consent_procedures.consent_id', 'consent_records.id')
                ->where('consent_procedures.procedure_id', strtolower((string) $f['procedure_id'])));
        }
        if (($f['specialty_id'] ?? null) !== null) {
            $specialty = strtolower((string) $f['specialty_id']);
            $query->where(fn (Builder $w) => $w->where('consent_records.specialty_id', $specialty)
                ->orWhereExists(fn (QueryBuilder $s) => $s->selectRaw('1')->from('consent_procedures')
                    ->join('procedures', 'procedures.id', '=', 'consent_procedures.procedure_id')
                    ->whereColumn('consent_procedures.consent_id', 'consent_records.id')
                    ->where('procedures.specialty_id', $specialty)));
        }
        $this->dateRange($query, 'created_at', $f['from'] ?? null, $f['to'] ?? null);
        $this->dateRange($query, 'signed_at', $f['signed_from'] ?? null, $f['signed_to'] ?? null);
        if (($f['has_ga'] ?? null) !== null) {
            $ga = fn (QueryBuilder $s) => $s->selectRaw('1')->from('consent_records as ga')
                ->whereColumn('ga.parent_id', 'consent_records.id')->where('ga.kind', ConsentKind::Ga->value);
            (bool) $f['has_ga'] ? $query->whereExists($ga) : $query->whereNotExists($ga);
        }
        if (($f['age_min'] ?? null) !== null || ($f['age_max'] ?? null) !== null) {
            $this->ageRange($query, (int) ($f['age_min'] ?? 0), (int) ($f['age_max'] ?? self::AGE_MAX));
        }

        if (($f['sort'] ?? 'created_at') === 'signed_at') {
            return $query->whereNotNull('consent_records.signed_at')
                ->orderByDesc('consent_records.signed_at')->orderByDesc('consent_records.id');
        }

        return $query->orderByDesc('consent_records.created_at')->orderByDesc('consent_records.id');
    }

    /**
     * A consent number (exact or a prefix with at least the year), else the patient: mobile, national ID, file number
     * or name words, the same tiers as `GET /dc/patients/search` (§4, §9.2).
     *
     * @param  Builder<ConsentRecord>  $query
     */
    private function matchText(Builder $query, string $q): void
    {
        $number = strtoupper((string) preg_replace('/\s+/u', '', strtr($q, BlindIndex::ARABIC_DIGITS)));
        if (preg_match(self::NUMBER_PATTERN, $number) === 1) {
            $query->where('consent_records.number', 'like', $number.'%');

            return;
        }
        $patients = PatientDirectory::for($this->consents->scope)->search($q)->select('patients.id');
        $query->whereIn('consent_records.patient_id', $patients->toBase());
    }

    /**
     * Whole days in the clinic's time zone, both ends included.
     *
     * @param  Builder<ConsentRecord>  $query
     */
    private function dateRange(Builder $query, string $column, ?string $from, ?string $to): void
    {
        if ($from === null && $to === null) {
            return;
        }
        $tz = $this->timezone();
        if ($from !== null) {
            $query->where("consent_records.{$column}", '>=', CarbonImmutable::createFromFormat('!Y-m-d', $from, $tz)?->utc());
        }
        if ($to !== null) {
            $query->where("consent_records.{$column}", '<', CarbonImmutable::createFromFormat('!Y-m-d', $to, $tz)?->addDay()->utc());
        }
    }

    /**
     * Patients with a recorded age in the range: the age is encrypted, so the range becomes the keyed hashes of each
     * whole year in it (at most 121).
     *
     * @param  Builder<ConsentRecord>  $query
     */
    private function ageRange(Builder $query, int $min, int $max): void
    {
        $index = app(BlindIndex::class);
        $hashes = array_map(fn (int $age): string => $index->ageHash($age), range($min, $max));
        $patients = PatientDirectory::for($this->consents->scope)->query()->whereIn('patients.age_hash', $hashes)->select('patients.id');
        $query->whereIn('consent_records.patient_id', $patients->toBase());
    }

    private function timezone(): string
    {
        $tz = Clinic::query()->whereKey($this->consents->clinicId())->value('timezone');

        return is_string($tz) && $tz !== '' ? $tz : Clinic::DEFAULT_TIMEZONE;
    }

    /**
     * A comma list of known values (`signed,withdrawn`); an unknown value is 422 `in` on that field.
     *
     * @param  list<string>  $allowed
     * @return list<string>
     */
    private static function list(mixed $value, array $allowed, string $field, FieldErrors $errors): array
    {
        $items = array_values(array_unique(array_filter(array_map('trim', explode(',', (string) $value)), fn (string $v): bool => $v !== '')));
        if (array_diff($items, $allowed) !== []) {
            $errors->add($field, 'in', 'القيمة المختارة غير صالحة.');

            return [];
        }

        return $items;
    }
}
