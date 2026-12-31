<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Requests;

use App\Modules\Consent\Support\ConsentScope;
use App\Support\Api\ApiException;

/**
 * The body of `POST /dc/consents/{consent}/correction` (docs/dental-consent-api.md §12.3): the body of
 * `POST /dc/consents` without `patient_id`, because a corrected consent is always for the same patient. Doctor only.
 */
final class StoreCorrectionRequest extends StoreConsentRequest
{
    /** Checked before validation: an employee learns nothing from validation errors, whatever the grant says. */
    public function authorize(): bool
    {
        if (! ConsentScope::from($this)->isDoctor()) {
            throw ApiException::forbidden('doctor_required', 'إصدار إقرار مصحّح من صلاحية الطبيب فقط.');
        }

        return true;
    }

    /** @return array<string, list<mixed>> */
    public function rules(): array
    {
        return ['patient_id' => ['prohibited'], ...array_diff_key(parent::rules(), ['patient_id' => true])];
    }

    /** @return array<string, string|array<string, string>> */
    public function messages(): array
    {
        return [...parent::messages(), 'patient_id.prohibited' => 'الإقرار المصحّح يكون للمريض نفسه دائمًا؛ لا يُرسل رقم المريض.'];
    }
}
