<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Support\ConsentScope;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use LogicException;

/**
 * The only way to query consent records from a request, like PatientDirectory: it can't be built without a scope,
 * and every query starts from the scope's doctor and clinic. Routes take `{consent}` as a plain id and look it up
 * here, so no implicit route-model binding can reach a record outside the scope; such a record is a 404.
 */
final class ConsentDirectory
{
    private function __construct(public readonly ConsentScope $scope, private readonly string $clinicId) {}

    public static function for(ConsentScope $scope): self
    {
        if ($scope->clinicId === null) {
            throw new LogicException('Consents are always looked up in one clinic: the route needs dc.scope:clinic.');
        }

        return new self($scope, $scope->clinicId);
    }

    /** The directory, once the caller holds one of the permissions (a doctor holds them all); 403 otherwise. */
    public static function forAnyOf(ConsentScope $scope, StaffPermission ...$anyOf): self
    {
        foreach ($anyOf as $permission) {
            if ($scope->can($permission)) {
                return self::for($scope);
            }
        }

        throw ApiException::forbidden('grant_required', 'لم يمنحك هذا الطبيب صلاحية العمل على إقراراته.');
    }

    public function clinicId(): string
    {
        return $this->clinicId;
    }

    public function doctorId(): string
    {
        return $this->scope->doctorId;
    }

    /** @return Builder<ConsentRecord> */
    public function query(): Builder
    {
        return ConsentRecord::query()
            ->where('consent_records.doctor_id', $this->scope->doctorId)
            ->where('consent_records.clinic_id', $this->clinicId);
    }

    /**
     * The query with what ConsentSummary and Consent show.
     *
     * @param  Builder<ConsentRecord>|null  $query
     * @return Builder<ConsentRecord>
     */
    public function presentable(?Builder $query = null): Builder
    {
        return ($query ?? $this->query())
            ->with(['patient', 'gaConsent:id,parent_id,kind', 'episode', 'currentRevision:id,consent_id,revision_no,is_current',
                'procedures.procedure', 'procedures.templateVersion', 'doctor', 'clinic', 'generalTemplateVersion.template',
                // §12.1: the records hanging off it, who finalised it and the correction that replaced it.
                'children' => fn ($q) => $q->select(['id', 'parent_id', 'number', 'kind', 'status', 'created_at'])->orderBy('created_at')->orderBy('id'),
                'finalizer:id,name', 'supersededBy:id,supersedes_id,signed_at'])
            ->withCount('procedures');
    }

    public function find(string $id): ?ConsentRecord
    {
        return $this->presentable()->whereKey($id)->first();
    }

    public function findOrFail(string $id): ConsentRecord
    {
        return $this->find($id) ?? throw new ModelNotFoundException;
    }
}
