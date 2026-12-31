<?php

declare(strict_types=1);

namespace App\Modules\Cases\Http\Requests;

use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseType;
use App\Modules\Cases\Enums\ClaimType;
use App\Modules\Cases\Support\StageData;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

final class StoreCaseRequest extends FormRequest
{
    /** @return array<string, mixed> */
    public function rules(): array
    {
        // The stage the complaint is at (picked in the app); older app builds don't send it.
        $stage = CaseStage::tryFrom((string) $this->input('stage'));
        // A settlement has no authority or reference to answer yet.
        $common = $stage === CaseStage::Settlement ? ['nullable', 'string'] : ['required', 'string'];

        return [
            'case_type' => ['required', Rule::enum(CaseType::class)],
            'stage' => ['nullable', Rule::enum(CaseStage::class)],
            ...($stage !== null ? StageData::rules($stage) : []),
            'authority' => [...$common, 'max:200'],
            'complaint_no' => [...$common, 'max:60'],
            'received_on' => ['required', 'date_format:Y-m-d', 'before_or_equal:today'],
            'title' => ['required', 'string', 'min:5', 'max:160'],
            'procedure' => ['required', 'string', 'max:200'],
            'procedure_date' => ['required', 'date_format:Y-m-d', 'before_or_equal:today'],
            // An internal code from the dentist's own records, never the patient's name or ID.
            'patient_code' => ['required', 'string', 'max:30', 'regex:/^[A-Za-z0-9\-_\/]+$/'],
            'claim_type' => ['required', Rule::enum(ClaimType::class)],
            'facts' => ['required', 'string', 'min:20', 'max:8000'],
        ];
    }

    /** @return array<string, string> */
    public function messages(): array
    {
        return ['patient_code.regex' => 'استخدم رمزًا داخليًا (حروف لاتينية وأرقام) وليس اسم المريض أو هويته.'];
    }
}
