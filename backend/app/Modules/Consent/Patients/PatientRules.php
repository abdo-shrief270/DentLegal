<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Consent\Support\ValidationMessages;
use Closure;

/**
 * Validation shared by match and create. A national ID is normalised before the rules run (Arabic-Indic digits,
 * spaces, dashes), so «١٠٢٣ ٤٥٦ ٧٨٩» is the same ID as 1023456789. A file number is only trimmed: it is stored and
 * shown as typed, and normalised only for its keyed hash. Messages never repeat what was typed.
 */
final class PatientRules
{
    public const NAME_MAX = 160;

    public const FILE_NO_MAX = 40;

    /**
     * @param  array<string, mixed>  $input
     * @return array<string, mixed>
     */
    public static function normalise(array $input): array
    {
        $out = [];
        if (isset($input['national_id']) && is_string($input['national_id'])) {
            $out['national_id'] = PatientInput::identifier($input['national_id']);
        }
        if (isset($input['medical_file_no']) && is_string($input['medical_file_no'])) {
            $out['medical_file_no'] = PatientInput::fileNoDisplay($input['medical_file_no']);
        }
        if (isset($input['full_name']) && is_string($input['full_name'])) {
            $out['full_name'] = PatientInput::displayName($input['full_name']);
        }

        return $out;
    }

    /** @return array<string, list<mixed>> */
    public static function rules(bool $nameRequired): array
    {
        return [
            'full_name' => [$nameRequired ? 'required' : 'nullable', 'string', 'max:'.self::NAME_MAX, self::hasNameWords(...)],
            'national_id' => ['nullable', 'string', 'regex:'.PatientInput::NATIONAL_ID_PATTERN],
            // Kept as typed; spaces and dashes are allowed here and ignored by the keyed hash.
            'medical_file_no' => ['nullable', 'string', 'max:'.self::FILE_NO_MAX, 'regex:'.PatientInput::FILE_NO_PATTERN],
        ];
    }

    /** @return array<string, string|array<string, string>> */
    public static function messages(): array
    {
        return ValidationMessages::with([
            'full_name.required' => 'اكتب اسم المريض.',
            'full_name.max' => 'اسم المريض أطول من المسموح.',
            'full_name.string' => 'اسم المريض غير صالح.',
            'national_id.regex' => 'رقم الهوية يتكون من 10 أرقام ويبدأ بـ 1 أو 2.',
            'national_id.string' => 'رقم الهوية غير صالح.',
            'medical_file_no.regex' => 'رقم الملف يقبل الحروف والأرقام والشرطة فقط.',
            'medical_file_no.max' => 'رقم الملف أطول من المسموح.',
            'medical_file_no.string' => 'رقم الملف غير صالح.',
            'required_without_all' => 'أدخل الاسم أو رقم الهوية أو رقم الملف.',
            'confirm_file_no_duplicate.boolean' => 'قيمة التأكيد غير صالحة.',
        ]);
    }

    private static function hasNameWords(string $attribute, mixed $value, Closure $fail): void
    {
        if (is_string($value) && BlindIndex::nameWords($value) === []) {
            $fail('اسم المريض يجب أن يحتوي على حروف.');
        }
    }
}
