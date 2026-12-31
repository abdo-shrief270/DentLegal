<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Consent\Support\ValidationMessages;
use Closure;

/**
 * Validation shared by match and create (docs/dental-consent-api.md §4, §9.2). A national ID is normalised before the rules run (Arabic-Indic digits,
 * spaces, dashes), so «١٠٢٣ ٤٥٦ ٧٨٩» is the same ID as 1023456789. A file number is only trimmed: it is stored and
 * shown as typed, and normalised only for its keyed hash. Messages never repeat what was typed.
 */
final class PatientRules
{
    public const NAME_MAX = 160;

    public const FILE_NO_MAX = 40;

    public const AGE_MIN = 0;

    public const AGE_MAX = 120;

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
        if (isset($input['mobile']) && is_string($input['mobile'])) {
            // A valid number becomes +9665XXXXXXXX; anything else is left as sent, so the pattern rule refuses it.
            $out['mobile'] = PatientInput::identifier($input['mobile']) === null ? null
                : (PatientInput::mobile($input['mobile']) ?? $input['mobile']);
        }
        if (isset($input['age']) && is_string($input['age'])) {
            $out['age'] = PatientInput::age($input['age']) ?? $input['age'];
        }

        return $out;
    }

    /**
     * Creating needs the name, the national ID and the mobile (§9.2); the duplicate check takes any of them.
     *
     * @return array<string, list<mixed>>
     */
    public static function rules(bool $creating): array
    {
        $required = $creating ? 'required' : 'nullable';

        return [
            'full_name' => [$required, 'string', 'max:'.self::NAME_MAX, self::hasNameWords(...)],
            'national_id' => [$required, 'string', 'regex:'.PatientInput::NATIONAL_ID_PATTERN],
            // Kept as typed; spaces and dashes are allowed here and ignored by the keyed hash.
            'medical_file_no' => ['nullable', 'string', 'max:'.self::FILE_NO_MAX, 'regex:'.PatientInput::FILE_NO_PATTERN],
            'mobile' => [$required, 'string', 'regex:'.PatientInput::MOBILE_PATTERN],
            'mobile_owner' => ['sometimes', 'nullable', 'in:'.implode(',', PatientInput::MOBILE_OWNERS)],
            // Whole years as written on the sheet or typed; never computed (§9.2).
            'age' => ['nullable', 'integer', 'between:'.self::AGE_MIN.','.self::AGE_MAX],
            // «الجنس / Sex» of the paper form: optional, never read from the sheet.
            'sex' => ['sometimes', 'nullable', 'in:'.implode(',', PatientInput::SEXES)],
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
            'national_id.required' => 'اكتب رقم هوية المريض.',
            'mobile.required' => 'اكتب رقم جوال المريض أو رقم جوال وليّ أمره.',
            'mobile.regex' => 'يجب أن يكون رقم الجوال سعوديًا، مثل 05XXXXXXXX.',
            'mobile.string' => 'رقم الجوال غير صالح.',
            'mobile_owner.in' => 'صاحب رقم الجوال إما المريض أو وليّ أمره.',
            'age.integer' => 'العمر يُكتب بالسنوات رقمًا صحيحًا.',
            'sex.in' => 'الجنس إما ذكر أو أنثى.',
            'age.between' => 'يجب أن يكون العمر بين '.self::AGE_MIN.' و'.self::AGE_MAX.' سنة.',
            'id_document_checked.boolean' => 'قيمة التحقق من الهوية غير صالحة.',
            'medical_file_no.regex' => 'رقم الملف يقبل الحروف والأرقام والشرطة فقط.',
            'medical_file_no.max' => 'رقم الملف أطول من المسموح.',
            'medical_file_no.string' => 'رقم الملف غير صالح.',
            'required_without_all' => 'أدخل الاسم أو رقم الهوية أو رقم الجوال أو رقم الملف.',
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
