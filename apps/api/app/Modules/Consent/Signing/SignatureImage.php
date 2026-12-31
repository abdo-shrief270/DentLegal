<?php

declare(strict_types=1);

namespace App\Modules\Consent\Signing;

use App\Support\Api\ApiException;
use GdImage;

/**
 * Checks a drawn signature before it is stored (docs/dental-consent-api.md §11, plan §8.1): a PNG on white, 1,600–4,000
 * px wide, at most 2 MB, with enough ink spread over enough of the box. The same thresholds run on the device; these
 * are the server's. Only the image's pixels are looked at: nothing about strokes, timing or pressure exists here.
 *
 * The image is shrunk to a working copy {@see WORK_WIDTH} px wide by area averaging (a 2–6 px stroke stays visible as
 * grey), flattened onto white, then a pixel counts as ink when its luminance is below {@see INK_LUMINANCE}.
 *
 * - `bad_image`: not a PNG, unreadable, the size or dimensions out of range, or not on a white background (more than
 *   {@see MAX_INK_SHARE} of the pixels dark).
 * - `blank`: fewer than {@see MIN_INK_SHARE_BLANK} of the pixels are ink.
 * - `too_small`: the ink covers less than {@see MIN_BOX_WIDTH_SHARE} of the width or {@see MIN_BOX_HEIGHT_SHARE} of the
 *   height, falls in fewer than {@see MIN_CELLS} cells of an 8 × 4 grid, or is less than {@see MIN_INK_SHARE} of the
 *   pixels: a dot, a tick or a short line is not a signature.
 */
final class SignatureImage
{
    public const MAX_BYTES = 2 * 1024 * 1024;

    public const MIN_WIDTH = 1600;

    public const MAX_WIDTH = 4000;

    public const MIN_HEIGHT = 300;

    public const MAX_HEIGHT = 2000;

    private const WORK_WIDTH = 400;

    private const INK_LUMINANCE = 200;

    private const MAX_INK_SHARE = 0.5;

    private const MIN_INK_SHARE_BLANK = 0.0005;

    private const MIN_INK_SHARE = 0.003;

    private const MIN_BOX_WIDTH_SHARE = 0.2;

    private const MIN_BOX_HEIGHT_SHARE = 0.1;

    private const GRID_COLUMNS = 8;

    private const GRID_ROWS = 4;

    private const MIN_CELLS = 3;

    /** Throws 422 `signature_invalid` with `details.reason` unless the bytes are an acceptable signature. */
    public static function assertAcceptable(string $png): void
    {
        self::assertEnoughInk(self::workingCopy(self::decode($png)));
    }

    public static function invalid(string $reason): ApiException
    {
        $message = match ($reason) {
            'blank' => 'لم يُرسم توقيع. اطلب من الموقّع التوقيع داخل المربع.',
            'too_small' => 'التوقيع صغير جدًا. اطلب من الموقّع التوقيع بحجم أكبر داخل المربع.',
            'reused' => 'لا يمكن استخدام توقيع سابق. اطلب من الموقّع رسم توقيعه من جديد.',
            default => 'صورة التوقيع غير صالحة. أعد رسم التوقيع.',
        };

        return new ApiException(422, 'signature_invalid', $message, ['reason' => $reason]);
    }

    private static function decode(string $png): GdImage
    {
        if (strlen($png) > self::MAX_BYTES || ! str_starts_with($png, "\x89PNG\r\n\x1a\n")) {
            throw self::invalid('bad_image');
        }
        // Dimensions from the header first, so an oversized image is never decoded.
        $size = @getimagesizefromstring($png);
        if ($size === false || $size[2] !== IMAGETYPE_PNG
            || $size[0] < self::MIN_WIDTH || $size[0] > self::MAX_WIDTH || $size[1] < self::MIN_HEIGHT || $size[1] > self::MAX_HEIGHT) {
            throw self::invalid('bad_image');
        }
        $image = @imagecreatefromstring($png);
        if (! $image instanceof GdImage) {
            throw self::invalid('bad_image');
        }

        return $image;
    }

    /** Shrunk by area averaging onto white, so transparency reads as background. */
    private static function workingCopy(GdImage $image): GdImage
    {
        $w = imagesx($image);
        $h = imagesy($image);
        $workH = max(1, (int) round($h * self::WORK_WIDTH / $w));
        $work = imagecreatetruecolor(self::WORK_WIDTH, $workH);
        imagefill($work, 0, 0, (int) imagecolorallocate($work, 255, 255, 255));
        imagealphablending($work, true);
        imagecopyresampled($work, $image, 0, 0, 0, 0, self::WORK_WIDTH, $workH, $w, $h);

        return $work;
    }

    private static function assertEnoughInk(GdImage $work): void
    {
        $w = imagesx($work);
        $h = imagesy($work);
        $ink = 0;
        $minX = $w;
        $maxX = -1;
        $minY = $h;
        $maxY = -1;
        $cells = [];
        for ($y = 0; $y < $h; $y++) {
            for ($x = 0; $x < $w; $x++) {
                $rgb = imagecolorat($work, $x, $y);
                $luminance = 0.299 * (($rgb >> 16) & 0xFF) + 0.587 * (($rgb >> 8) & 0xFF) + 0.114 * ($rgb & 0xFF);
                if ($luminance >= self::INK_LUMINANCE) {
                    continue;
                }
                $ink++;
                $minX = min($minX, $x);
                $maxX = max($maxX, $x);
                $minY = min($minY, $y);
                $maxY = max($maxY, $y);
                $cells[intdiv($y * self::GRID_ROWS, $h) * self::GRID_COLUMNS + intdiv($x * self::GRID_COLUMNS, $w)] = true;
            }
        }

        $share = $ink / ($w * $h);
        if ($share > self::MAX_INK_SHARE) {
            throw self::invalid('bad_image');
        }
        if ($share < self::MIN_INK_SHARE_BLANK) {
            throw self::invalid('blank');
        }
        if ($share < self::MIN_INK_SHARE || count($cells) < self::MIN_CELLS
            || ($maxX - $minX + 1) < $w * self::MIN_BOX_WIDTH_SHARE || ($maxY - $minY + 1) < $h * self::MIN_BOX_HEIGHT_SHARE) {
            throw self::invalid('too_small');
        }
    }
}
