<?php

declare(strict_types=1);

namespace App\Modules\Consent\Logos;

use App\Support\Api\ApiException;

/** 422 `logo_invalid` with a machine-readable `details.reason` (docs/dental-consent-api.md §3). */
final class LogoInvalid
{
    public const UNSUPPORTED_TYPE = 'unsupported_type';

    public const TOO_LARGE = 'too_large';

    public const TOO_SMALL = 'too_small';

    public const DIMENSIONS_TOO_LARGE = 'dimensions_too_large';

    public const UNREADABLE = 'unreadable';

    public const SVG_UNSAFE = 'svg_unsafe';

    public const SVG_NO_SIZE = 'svg_no_size';

    public const SVG_UNAVAILABLE = 'svg_unavailable';

    private const MESSAGES = [
        self::UNSUPPORTED_TYPE => 'يقبل النظام شعارات PNG أو JPEG أو WebP أو SVG فقط.',
        self::TOO_LARGE => 'حجم ملف الشعار أكبر من 2 ميجابايت.',
        self::TOO_SMALL => 'الشعار صغير جدًا: يجب ألا يقل الضلع الأطول عن 200 بكسل.',
        self::DIMENSIONS_TOO_LARGE => 'أبعاد الشعار كبيرة جدًا: يجب ألا يزيد الضلع الأطول على 4000 بكسل.',
        self::UNREADABLE => 'تعذّرت قراءة ملف الشعار. جرّب حفظه بصيغة PNG.',
        self::SVG_UNSAFE => 'ملف SVG يحتوي على عناصر غير مسموح بها (نصوص برمجية أو مراجع خارجية).',
        self::SVG_NO_SIZE => 'ملف SVG بلا أبعاد. احفظه مع تحديد viewBox أو استخدم PNG.',
        self::SVG_UNAVAILABLE => 'تعذّرت معالجة ملفات SVG حاليًا. استخدم PNG.',
    ];

    public static function because(string $reason): ApiException
    {
        return new ApiException(422, 'logo_invalid', self::MESSAGES[$reason] ?? self::MESSAGES[self::UNREADABLE], ['reason' => $reason]);
    }
}
