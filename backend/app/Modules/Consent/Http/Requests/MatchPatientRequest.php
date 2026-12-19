<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Requests;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Patients\PatientInput;
use App\Modules\Consent\Patients\PatientRules;
use App\Modules\Consent\Support\ConsentScope;
use Illuminate\Foundation\Http\FormRequest;

/** The duplicate check before creating a patient (§7): any of the three fields, at least one. */
final class MatchPatientRequest extends FormRequest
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
        $rules = PatientRules::rules(nameRequired: false);
        $rules['full_name'][] = 'required_without_all:national_id,medical_file_no';

        return $rules;
    }

    /** @return array<string, string|array<string, string>> */
    public function messages(): array
    {
        return PatientRules::messages();
    }

    public function patientInput(): PatientInput
    {
        $data = $this->validated();

        return PatientInput::from($data['full_name'] ?? null, $data['national_id'] ?? null, $data['medical_file_no'] ?? null);
    }
}
