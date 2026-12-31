<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Support\Api\ApiException;

/** 422 `ocr_image_invalid` with `details.reason` (docs/dental-consent-api.md §7). */
final class OcrImageInvalid
{
    public const UNSUPPORTED_TYPE = 'unsupported_type';

    public const TOO_LARGE = 'too_large';

    public const UNREADABLE = 'unreadable';

    private const MESSAGES = [
        self::UNSUPPORTED_TYPE => 'يقبل النظام صور JPEG أو PNG أو WebP فقط.',
        self::TOO_LARGE => 'الصورة أكبر من المسموح (10 ميجابايت).',
        self::UNREADABLE => 'تعذّرت قراءة الصورة. أعد التصوير وحاول مرة أخرى.',
    ];

    public static function because(string $reason): ApiException
    {
        return new ApiException(422, 'ocr_image_invalid', self::MESSAGES[$reason] ?? self::MESSAGES[self::UNREADABLE], ['reason' => $reason]);
    }
}
