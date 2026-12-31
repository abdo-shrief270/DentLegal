<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\PatientIdentifier;
use App\Modules\Consent\Models\PatientNameToken;
use App\Modules\Consent\Support\BlindIndex;
use App\Support\Api\ApiException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;

/**
 * Creates a patient of the scope's doctor in the scope's clinic with the duplicate rules of DENTAL_CONSENT_PLAN.md §7:
 * a national ID already registered is refused; a file number already registered needs the user's confirmation.
 * The patient, its identifiers and its name tokens are written in one transaction.
 */
final class RegisterPatient
{
    public function __construct(private readonly BlindIndex $index, private readonly AuditLogger $audit) {}

    public function __invoke(PatientDirectory $patients, PatientInput $input, bool $confirmFileNoDuplicate, bool $idDocumentChecked = false): Patient
    {
        try {
            $patient = DB::transaction(fn (): Patient => $this->create($patients, $input, $confirmFileNoDuplicate, $idDocumentChecked));
        } catch (UniqueConstraintViolationException $e) {
            // Two requests registered the same national ID at once; the database kept the first.
            if ($input->nationalId === null) {
                throw $e;
            }
            throw self::duplicate($this->holderOfNationalId($patients, $input));
        }

        return $patients->find($patient->id) ?? $patient;
    }

    private function create(PatientDirectory $patients, PatientInput $input, bool $confirmFileNoDuplicate, bool $idDocumentChecked): Patient
    {
        if ($input->nationalId !== null) {
            $existing = $patients->withIdentifier(IdentifierType::NationalId, $input->nationalId)->value('patients.id');
            if (is_string($existing)) {
                throw self::duplicate($existing);
            }
        }
        if ($input->medicalFileNo !== null && ! $confirmFileNoDuplicate) {
            $existing = $patients->withIdentifier(IdentifierType::MedicalFileNo, $input->medicalFileNo)
                ->orderByDesc('patients.created_at')->value('patients.id');
            if (is_string($existing)) {
                throw new ApiException(409, 'patient_file_no_exists', 'رقم الملف مسجل لمريض آخر. افتح الملف الموجود أو أكّد إضافة مريض جديد.', ['patient_id' => $existing]);
            }
        }

        $scope = $patients->scope;
        $patient = Patient::query()->create([
            'doctor_id' => $scope->doctorId, 'clinic_id' => $patients->clinicId(),
            'full_name' => (string) $input->fullName, 'created_by' => $scope->user->id, 'mobile_owner' => $input->mobileOwner,
            ...$input->age === null ? [] : [
                'age' => (string) $input->age, 'age_hash' => $this->index->ageHash($input->age), 'age_recorded_at' => now(),
            ],
            ...$input->sex === null ? [] : ['sex' => $input->sex],
        ]);
        $identifiers = [
            IdentifierType::NationalId->value => $input->nationalId,
            IdentifierType::MedicalFileNo->value => $input->medicalFileNo,
            IdentifierType::Mobile->value => $input->mobile,
        ];
        foreach ($identifiers as $type => $value) {
            if ($value === null) {
                continue;
            }
            $type = IdentifierType::from($type);
            PatientIdentifier::query()->create([
                'patient_id' => $patient->id, 'doctor_id' => $patient->doctor_id, 'clinic_id' => $patient->clinic_id,
                'type' => $type, 'value' => $value, 'value_hash' => $this->index->identifierHash($type, $value),
                'last4' => mb_substr(BlindIndex::normaliseIdentifier($value), -4),
            ]);
        }
        PatientNameToken::query()->insert(array_map(
            fn (string $hash): array => ['patient_id' => $patient->id, 'token_hash' => $hash],
            $this->index->nameTokens((string) $input->fullName),
        ));

        // Ids and kinds only: never the name or an identifier (§12.1).
        $this->audit->record('dc.patient.created', $scope->user, $patient, [
            'doctor_id' => $patient->doctor_id, 'clinic_id' => $patient->clinic_id,
            'identifiers' => array_keys(array_filter($identifiers)),
            'mobile_owner' => $input->mobileOwner, 'age_recorded' => $input->age !== null,
            'sex_recorded' => $input->sex !== null,
            'file_no_duplicate_confirmed' => $confirmFileNoDuplicate && $input->medicalFileNo !== null,
            // Who and when are the audit row's actor and time (§9.2).
            'id_document_checked' => $idDocumentChecked,
        ]);

        return $patient;
    }

    private function holderOfNationalId(PatientDirectory $patients, PatientInput $input): ?string
    {
        if ($input->nationalId === null) {
            return null;
        }
        $id = $patients->withIdentifier(IdentifierType::NationalId, $input->nationalId)->withTrashed()->value('patients.id');

        return is_string($id) ? $id : null;
    }

    private static function duplicate(?string $patientId): ApiException
    {
        return new ApiException(409, 'patient_duplicate', 'رقم الهوية مسجّل مسبقًا لمريض في هذه العيادة.', $patientId === null ? [] : ['patient_id' => $patientId]);
    }
}
