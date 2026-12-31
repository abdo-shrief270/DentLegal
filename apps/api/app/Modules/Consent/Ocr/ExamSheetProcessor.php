<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Consent\Logos\LogoProcessor;
use GdImage;

/**
 * Checks an uploaded examination-sheet photo and re-encodes it (docs/dental-consent-api.md §7), the same way logos
 * are handled (LogoProcessor):
 *
 * - The type is decided by the bytes, not the name or the declared type: JPEG, PNG or WebP, at most 10 MB.
 * - The size is read from the header before anything is decoded, and a picture too large to decode safely is refused.
 * - It is decoded and encoded again with GD, which writes pixels only: EXIF (GPS, device), XMP, ICC and text chunks
 *   are left behind. A JPEG's EXIF orientation is applied first, so the stored sheet is upright.
 * - Transparency is flattened onto white, and the long edge is brought down to 2,400 px if the app sent more.
 */
final class ExamSheetProcessor
{
    public const MAX_BYTES = 10 * 1024 * 1024;

    public const LONG_EDGE = 2400;

    public const MIN_EDGE = 200;

    /** About 100 MB of decoded pixels; a phone photo of 48 MP is refused as too large rather than decoded. */
    public const MAX_PIXELS = 25_000_000;

    public const JPEG_QUALITY = 90;

    /** @return array{jpeg: string, width: int, height: int} */
    public function process(string $contents): array
    {
        if (strlen($contents) > self::MAX_BYTES) {
            throw OcrImageInvalid::because(OcrImageInvalid::TOO_LARGE);
        }
        $mime = LogoProcessor::sniff($contents);
        if (! in_array($mime, ['image/jpeg', 'image/png', 'image/webp'], true)) {
            throw OcrImageInvalid::because(OcrImageInvalid::UNSUPPORTED_TYPE);
        }
        $info = @getimagesizefromstring($contents);
        if ($info === false || $info['mime'] !== $mime || min($info[0], $info[1]) < 1) {
            throw OcrImageInvalid::because(OcrImageInvalid::UNREADABLE);
        }
        if ($info[0] * $info[1] > self::MAX_PIXELS) {
            throw OcrImageInvalid::because(OcrImageInvalid::TOO_LARGE);
        }
        if (max($info[0], $info[1]) < self::MIN_EDGE) {
            throw OcrImageInvalid::because(OcrImageInvalid::UNREADABLE);
        }
        $image = @imagecreatefromstring($contents);
        if ($image === false) {
            throw OcrImageInvalid::because(OcrImageInvalid::UNREADABLE);
        }
        if ($mime === 'image/jpeg') {
            $image = LogoProcessor::upright($image, $contents);
        }
        $image = self::fitted(self::flattened($image));

        return ['jpeg' => self::encode($image), 'width' => imagesx($image), 'height' => imagesy($image)];
    }

    /** A truecolor copy on a white background, so transparent areas don't turn black in the JPEG. */
    private static function flattened(GdImage $image): GdImage
    {
        $width = imagesx($image);
        $height = imagesy($image);
        $canvas = imagecreatetruecolor($width, $height);
        imagefilledrectangle($canvas, 0, 0, $width - 1, $height - 1, (int) imagecolorallocate($canvas, 255, 255, 255));
        imagealphablending($canvas, true);
        imagecopy($canvas, $image, 0, 0, 0, 0, $width, $height);

        return $canvas;
    }

    private static function fitted(GdImage $image): GdImage
    {
        $width = imagesx($image);
        $height = imagesy($image);
        if (max($width, $height) <= self::LONG_EDGE) {
            return $image;
        }
        $scale = self::LONG_EDGE / max($width, $height);
        $scaled = imagescale($image, max(1, (int) round($width * $scale)), max(1, (int) round($height * $scale)), IMG_BICUBIC);

        return $scaled === false ? $image : $scaled;
    }

    private static function encode(GdImage $image): string
    {
        ob_start();
        imagejpeg($image, null, self::JPEG_QUALITY);

        return (string) ob_get_clean();
    }
}
