<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Requests;

use App\Modules\Consent\Enums\ClinicStatus;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Support\ClinicAccess;
use App\Modules\Consent\Support\ConsentCaller;
use App\Modules\Consent\Support\ValidationMessages;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** Owner or admin only; checked before the body, so a stranger gets 404 whatever they send. */
final class UpdateClinicRequest extends FormRequest
{
    public ClinicMembership $membership;

    public function authorize(): bool
    {
        $this->membership = ClinicAccess::manager(ConsentCaller::from($this)->user, (string) $this->route('clinic'));

        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            ...StoreClinicRequest::detailRules(false),
            'logo_max_height_mm' => ['sometimes', 'integer', 'between:12,30'],
            'status' => ['sometimes', Rule::enum(ClinicStatus::class)],
            // An IANA zone name (`Asia/Riyadh`); event times are stored in UTC and shown in this zone (§9.6).
            'timezone' => ['sometimes', 'string', 'max:64', 'timezone:all'],
        ];
    }

    /** @return array<string, string|array<string, string>> */
    public function messages(): array
    {
        return ValidationMessages::with(['timezone.timezone' => 'المنطقة الزمنية غير معروفة.']);
    }
}
