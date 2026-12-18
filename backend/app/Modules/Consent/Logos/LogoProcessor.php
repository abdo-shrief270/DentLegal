<?php

declare(strict_types=1);

namespace App\Modules\Consent\Logos;

use GdImage;

/**
 * Checks an uploaded logo and re-encodes it as PNG (docs/dental-consent-api.md §3).
 *
 * - The type is decided by the bytes, not the name or the declared type: PNG, JPEG, WebP or SVG, at most 2 MB.
 * - Raster images: the long edge must be 200–4000 px; the size is read from the header before anything is decoded.
 * - SVG: inspected (SvgInspector), rasterised to a 1200 px long edge, and the SVG itself is not kept.
 * - Every result is decoded and encoded again with GD, which writes pixels only: EXIF, XMP, ICC and text chunks are
 *   left behind. A JPEG's EXIF orientation is applied first, so a rotated photo of a logo stays upright.
 */
final class LogoProcessor
{
    public const MAX_BYTES = 2 * 1024 * 1024;

    public const MIN_EDGE = 200;

    public const MAX_EDGE = 4000;

    public const SVG_LONG_EDGE = 1200;

    public function __construct(private readonly SvgInspector $inspector, private readonly SvgRasterizer $rasterizer) {}

    /** @return array{png: string, width: int, height: int, original_mime: string} */
    public function process(string $contents): array
    {
        if (strlen($contents) > self::MAX_BYTES) {
            throw LogoInvalid::because(LogoInvalid::TOO_LARGE);
        }
        $mime = self::sniff($contents) ?? throw LogoInvalid::because(LogoInvalid::UNSUPPORTED_TYPE);

        $image = $mime === 'image/svg+xml' ? $this->fromSvg($contents) : $this->fromRaster($contents, $mime);
        $png = self::encode($image);

        return ['png' => $png, 'width' => imagesx($image), 'height' => imagesy($image), 'original_mime' => $mime];
    }

    public static function sniff(string $contents): ?string
    {
        return match (true) {
            str_starts_with($contents, "\x89PNG\r\n\x1a\n") => 'image/png',
            str_starts_with($contents, "\xFF\xD8\xFF") => 'image/jpeg',
            str_starts_with($contents, 'RIFF') && substr($contents, 8, 4) === 'WEBP' => 'image/webp',
            // Markup that mentions <svg> early; SvgInspector then decides whether it really is a safe SVG document.
            preg_match('/^(\xEF\xBB\xBF)?\s*</', $contents) === 1 && preg_match('/<svg[\s>]/i', substr($contents, 0, 8192)) === 1 => 'image/svg+xml',
            default => null,
        };
    }

    private function fromRaster(string $contents, string $mime): GdImage
    {
        $info = @getimagesizefromstring($contents);
        if ($info === false || $info['mime'] !== $mime) {
            throw LogoInvalid::because(LogoInvalid::UNREADABLE);
        }
        self::assertEdges(max($info[0], $info[1]));
        $image = @imagecreatefromstring($contents);
        if ($image === false) {
            throw LogoInvalid::because(LogoInvalid::UNREADABLE);
        }

        return $mime === 'image/jpeg' ? self::upright($image, $contents) : $image;
    }

    private function fromSvg(string $svg): GdImage
    {
        $size = $this->inspector->inspect($svg);
        $scale = self::SVG_LONG_EDGE / max($size['width'], $size['height']);
        $width = max(1, (int) round($size['width'] * $scale));
        $height = max(1, (int) round($size['height'] * $scale));
        try {
            $png = $this->rasterizer->rasterize($svg, $width, $height);
        } catch (SvgRasterizerUnavailable $e) {
            report($e);

            throw LogoInvalid::because(LogoInvalid::SVG_UNAVAILABLE);
        }
        $image = @imagecreatefromstring($png);
        if ($image === false) {
            throw LogoInvalid::because(LogoInvalid::UNREADABLE);
        }

        return $image;
    }

    private static function assertEdges(int $longEdge): void
    {
        if ($longEdge < self::MIN_EDGE) {
            throw LogoInvalid::because(LogoInvalid::TOO_SMALL);
        }
        if ($longEdge > self::MAX_EDGE) {
            throw LogoInvalid::because(LogoInvalid::DIMENSIONS_TOO_LARGE);
        }
    }

    /** Applies the EXIF rotation of a JPEG (orientations 3, 6 and 8), when the exif extension is there. */
    private static function upright(GdImage $image, string $jpeg): GdImage
    {
        if (! function_exists('exif_read_data')) {
            return $image;
        }
        $exif = @exif_read_data('data://image/jpeg;base64,'.base64_encode($jpeg));
        $angle = match (is_array($exif) ? ($exif['Orientation'] ?? 1) : 1) {
            3 => 180,
            6 => 270,
            8 => 90,
            default => 0,
        };
        if ($angle === 0) {
            return $image;
        }
        $rotated = imagerotate($image, $angle, 0);

        return $rotated === false ? $image : $rotated;
    }

    private static function encode(GdImage $image): string
    {
        if (! imageistruecolor($image)) {
            imagepalettetotruecolor($image);
        }
        imagealphablending($image, false);
        imagesavealpha($image, true);
        ob_start();
        imagepng($image, null, 9);

        return (string) ob_get_clean();
    }
}
