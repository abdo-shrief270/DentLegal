<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Requests;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Patients\PatientInput;
use App\Modules\Consent\Patients\PatientRules;
use App\Modules\Consent\Support\ConsentScope;
use Illuminate\Foundation\Http\FormRequest;

final class StorePatientRequest extends FormRequest
{
    /** Checked before validation, so a caller without the grant learns nothing from validation errors. */
    public function authorize(): bool
    {
        PatientDirectory::forAnyOf(ConsentScope::from($this), StaffPermission::PatientsManage);

        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge(PatientRules::normalise($this->all()));
    }

    /** @return array<string, list<mixed>> */
    public function rules(): array
    {
        return PatientRules::rules(creating: true) + [
            'confirm_file_no_duplicate' => ['sometimes', 'boolean'],
            // Staff looked at an identity document (§9.2); recorded as who and when, never as a government check.
            'id_document_checked' => ['sometimes', 'boolean'],
        ];
    }

    /** @return array<string, string|array<string, string>> */
    public function messages(): array
    {
        return PatientRules::messages();
    }

    public function patientInput(): PatientInput
    {
        $data = $this->validated();

        return PatientInput::from(
            $data['full_name'] ?? null, $data['national_id'] ?? null, $data['medical_file_no'] ?? null,
            $data['mobile'] ?? null, $data['mobile_owner'] ?? null, isset($data['age']) ? (int) $data['age'] : null,
            isset($data['sex']) && is_string($data['sex']) ? $data['sex'] : null,
        );
    }
}
