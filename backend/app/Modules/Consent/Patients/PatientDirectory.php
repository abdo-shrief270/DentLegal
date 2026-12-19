<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Consent\Support\ConsentScope;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Query\Builder as QueryBuilder;
use LogicException;

/**
 * The only way to query patients from a request (DENTAL_CONSENT_PLAN.md §3.3): it can't be built without a scope,
 * and every query it hands out is already limited to the scope's doctor and clinic. Searches go through keyed hashes
 * (DC-D4); nothing readable is compared in SQL.
 */
final class PatientDirectory
{
    public const SIMILAR_NAMES_MAX = 5;

    private function __construct(
        public readonly ConsentScope $scope,
        private readonly string $clinicId,
        private readonly BlindIndex $index,
    ) {}

    public static function for(ConsentScope $scope): self
    {
        if ($scope->clinicId === null) {
            throw new LogicException('Patients are always looked up in one clinic: the route needs dc.scope:clinic.');
        }

        return new self($scope, $scope->clinicId, app(BlindIndex::class));
    }

    /** The directory, once the caller holds one of the permissions (a doctor holds them all); 403 otherwise. */
    public static function forAnyOf(ConsentScope $scope, StaffPermission ...$anyOf): self
    {
        foreach ($anyOf as $permission) {
            if ($scope->can($permission)) {
                return self::for($scope);
            }
        }

        throw ApiException::forbidden('grant_required', 'لم يمنحك هذا الطبيب صلاحية العمل على مرضاه.');
    }

    public function clinicId(): string
    {
        return $this->clinicId;
    }

    /** @return Builder<Patient> */
    public function query(): Builder
    {
        return Patient::query()
            ->where('patients.doctor_id', $this->scope->doctorId)
            ->where('patients.clinic_id', $this->clinicId);
    }

    /**
     * The query with what the Patient resource shows.
     *
     * @param  Builder<Patient>|null  $query
     * @return Builder<Patient>
     */
    public function presentable(?Builder $query = null): Builder
    {
        return ($query ?? $this->query())->with('identifiers')->withCount('consents');
    }

    public function find(string $id): ?Patient
    {
        return $this->presentable()->whereKey($id)->first();
    }

    /** @return Builder<Patient> */
    public function withIdentifier(IdentifierType $type, string $value): Builder
    {
        $hash = $this->index->identifierHash($type, $value);

        return $this->query()->whereIn('patients.id', fn (QueryBuilder $q) => $q->select('patient_id')->from('patient_identifiers')
            ->where('doctor_id', $this->scope->doctorId)->where('clinic_id', $this->clinicId)
            ->where('type', $type->value)->where('value_hash', $hash));
    }

    /**
     * Patients whose name has every word of the text, as a whole word or as the start of one.
     *
     * @return Builder<Patient>
     */
    public function withAllNameWords(string $text): Builder
    {
        $tokens = $this->index->searchTokens($text);
        if ($tokens === []) {
            return $this->query()->whereRaw('false');
        }

        return $this->query()->whereIn('patients.id', fn (QueryBuilder $q) => $q->select('patient_id')->from('patient_name_tokens')
            ->whereIn('token_hash', $tokens)->groupBy('patient_id')->havingRaw('count(*) = ?', [count($tokens)]));
    }

    /**
     * Possible duplicates by name (§7): all words of a one- or two-word name, all but one word of a longer one.
     * Closest first. Never linked automatically.
     *
     * @param  list<string>  $exclude
     * @return Collection<int, Patient>
     */
    public function similarNames(string $name, array $exclude = []): Collection
    {
        $tokens = $this->index->searchTokens($name);
        if ($tokens === []) {
            return new Collection;
        }
        $needed = count($tokens) <= 2 ? count($tokens) : count($tokens) - 1;
        $hits = fn (QueryBuilder $q) => $q->from('patient_name_tokens')->select('patient_id')->selectRaw('count(*) as hits')
            ->whereIn('token_hash', $tokens)->groupBy('patient_id')->havingRaw('count(*) >= ?', [$needed]);

        return $this->presentable()
            ->joinSub($hits, 'name_hits', 'name_hits.patient_id', '=', 'patients.id')
            ->whereNotIn('patients.id', $exclude)
            ->select('patients.*')
            ->orderByDesc('name_hits.hits')->orderByDesc('patients.created_at')->orderByDesc('patients.id')
            ->limit(self::SIMILAR_NAMES_MAX)
            ->get();
    }

    /**
     * `GET /dc/patients/search?q=&age=` (§4, §9.2): a mobile (exact), else a national ID (exact), else a file number
     * (exact), else the words of a name. The first of these that finds anyone answers; `age`, when given, is an exact
     * filter applied inside every tier, so a tier answers only with patients of that age. A mobile written with its
     * prefix, and any ten digits, are identifiers, never a name: when they find nothing the answer is empty rather
     * than a name search.
     *
     * @return Builder<Patient>
     */
    public function search(string $q, ?int $age = null): Builder
    {
        $filtered = fn (Builder $query): Builder => $age === null ? $query : $query->where('patients.age_hash', $this->index->ageHash($age));
        $identifier = PatientInput::identifier($q);
        $mobile = PatientInput::searchMobile($q);
        if ($mobile !== null) {
            $byMobile = $filtered($this->withIdentifier(IdentifierType::Mobile, $mobile));
            if ($byMobile->exists()) {
                return $byMobile;
            }
        }
        if ($identifier !== null && preg_match(PatientInput::NATIONAL_ID_PATTERN, $identifier) === 1) {
            $byId = $filtered($this->withIdentifier(IdentifierType::NationalId, $identifier));
            if ($byId->exists()) {
                return $byId;
            }
        }
        if ($identifier !== null && mb_strlen($identifier) <= PatientRules::FILE_NO_MAX) {
            $byFileNo = $filtered($this->withIdentifier(IdentifierType::MedicalFileNo, $identifier));
            if ($byFileNo->exists() || $mobile !== null || preg_match('/^[0-9]{10}$/', $identifier) === 1) {
                return $byFileNo;
            }
        }
        if ($mobile !== null) {
            return $this->query()->whereRaw('false');
        }

        return $filtered($this->withAllNameWords($q));
    }

    /**
     * Patients registered with this mobile, newest first (§9.2: not unique, family members may share one).
     *
     * @return Collection<int, Patient>
     */
    public function withMobile(string $mobile, int $limit = self::SIMILAR_NAMES_MAX): Collection
    {
        return $this->presentable($this->withIdentifier(IdentifierType::Mobile, $mobile))
            ->orderByDesc('patients.created_at')->orderByDesc('patients.id')->limit($limit)->get();
    }
}
