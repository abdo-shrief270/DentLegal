<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

/**
 * Arabic messages for the generic validation rules the Dental Consent endpoints use. The platform has no `lang/ar`
 * files; like the DentLegal endpoints, each validation passes its own Arabic messages. These lines never name the
 * field, so they fit any field; a field-specific line passed in `$specific` wins.
 */
final class ValidationMessages
{
    private const GENERIC = [
        'required' => 'هذا الحقل مطلوب.',
        'required_without' => 'هذا الحقل مطلوب.',
        'required_without_all' => 'هذا الحقل مطلوب.',
        'present' => 'هذا الحقل مطلوب.',
        'string' => 'يجب أن تكون القيمة نصًا.',
        'integer' => 'يجب أن تكون القيمة رقمًا صحيحًا.',
        'boolean' => 'يجب أن تكون القيمة نعم أو لا.',
        'array' => 'يجب أن تكون القيمة قائمة.',
        'file' => 'أرفق ملفًا.',
        'uuid' => 'المعرّف غير صالح.',
        'in' => 'القيمة المختارة غير صالحة.',
        'enum' => 'القيمة المختارة غير صالحة.',
        'exists' => 'العنصر المختار غير موجود.',
        'unique' => 'هذه القيمة مستخدمة بالفعل.',
        'regex' => 'صيغة القيمة غير صحيحة.',
        'distinct' => 'القيمة مكررة.',
        'different' => 'يجب أن تختلف القيمتان.',
        'confirmed' => 'التأكيد لا يطابق القيمة.',
        'date_format' => 'التاريخ يُكتب بالصيغة :format.',
        'before_or_equal' => 'يجب ألا يكون التاريخ بعد اليوم.',
        'between' => ['numeric' => 'يجب أن تكون القيمة بين :min و:max.', 'string' => 'يجب أن يكون عدد أحرف النص بين :min و:max.'],
        'min' => [
            'string' => 'يجب ألا يقل عدد أحرف النص عن :min.',
            'numeric' => 'يجب ألا تقل القيمة عن :min.',
            'array' => 'يجب ألا يقل عدد العناصر عن :min.',
            'file' => 'حجم الملف أصغر من المسموح.',
        ],
        'max' => [
            'string' => 'يجب ألا يزيد عدد أحرف النص على :max.',
            'numeric' => 'يجب ألا تزيد القيمة على :max.',
            'array' => 'يجب ألا يزيد عدد العناصر على :max.',
            'file' => 'حجم الملف أكبر من المسموح.',
        ],
        // The password policy (Illuminate\Validation\Rules\Password) reports these sub-rules.
        'password.letters' => 'يجب أن تحتوي كلمة المرور على حرف واحد على الأقل.',
        'password.numbers' => 'يجب أن تحتوي كلمة المرور على رقم واحد على الأقل.',
        'password.mixed' => 'يجب أن تحتوي كلمة المرور على حروف كبيرة وصغيرة.',
        'password.symbols' => 'يجب أن تحتوي كلمة المرور على رمز واحد على الأقل.',
        'password.uncompromised' => 'كلمة المرور هذه ظهرت في تسريب بيانات؛ اختر كلمة مرور أخرى.',
    ];

    /**
     * @param  array<string, string>  $specific
     * @return array<string, string|array<string, string>>
     */
    public static function with(array $specific = []): array
    {
        return $specific + self::GENERIC;
    }
}
