<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Support\ConsentScope;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Str;
use LogicException;

/**
 * The only way to reach OCR jobs from a request, like PatientDirectory for patients: built from a scope with a clinic,
 * for a caller who may manage the doctor's patients, and every query is limited to that doctor and clinic. A job
 * outside the scope is the same 404 as one that doesn't exist.
 */
final class OcrJobs
{
    private function __construct(public readonly ConsentScope $scope, private readonly string $clinicId) {}

    public static function for(ConsentScope $scope): self
    {
        if ($scope->clinicId === null) {
            throw new LogicException('OCR jobs are always in one clinic: the route needs dc.scope:clinic.');
        }
        if (! $scope->can(StaffPermission::PatientsManage)) {
            throw ApiException::forbidden('grant_required', 'لم يمنحك هذا الطبيب صلاحية العمل على مرضاه.');
        }

        return new self($scope, $scope->clinicId);
    }

    public function clinicId(): string
    {
        return $this->clinicId;
    }

    /** @return Builder<OcrJob> */
    public function query(): Builder
    {
        return OcrJob::query()->where('doctor_id', $this->scope->doctorId)->where('clinic_id', $this->clinicId);
    }

    public function findOrFail(string $id, bool $lock = false): OcrJob
    {
        $query = $this->query()->whereKey(Str::isUuid($id) ? strtolower($id) : null);
        $job = ($lock ? $query->lockForUpdate() : $query)->first();

        return $job ?? throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
    }
}
