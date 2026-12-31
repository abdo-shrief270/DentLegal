<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Requests;

use App\Modules\Consent\Support\ConsentCaller;
use App\Modules\Consent\Support\ValidationMessages;
use Illuminate\Foundation\Http\FormRequest;

final class StoreClinicRequest extends FormRequest
{
    /** Doctors only: an employee's token can't create a clinic. */
    public function authorize(): bool
    {
        return ConsentCaller::from($this)->isDoctor();
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return self::detailRules(true);
    }

    /** @return array<string, string|array<string, string>> */
    public function messages(): array
    {
        return ValidationMessages::with();
    }

    /** @return array<string, mixed> */
    public static function detailRules(bool $creating): array
    {
        return [
            'name_ar' => [$creating ? 'required' : 'sometimes', 'string', 'min:2', 'max:160'],
            'name_en' => ['sometimes', 'nullable', 'string', 'max:160'],
            'city' => ['sometimes', 'nullable', 'string', 'max:60'],
            'address' => ['sometimes', 'nullable', 'string', 'max:240'],
            'phone' => ['sometimes', 'nullable', 'string', 'max:20', 'regex:/^\+?[0-9 ]{5,19}$/'],
            'licence_no' => ['sometimes', 'nullable', 'string', 'max:40'],
        ];
    }
}
