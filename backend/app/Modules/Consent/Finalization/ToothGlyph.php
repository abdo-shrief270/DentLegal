<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

/**
 * The tooth outlines of the PDF's tooth charts, as inline SVG: the same coordinates as the Dental Consent app's chart
 * (consent/lib/features/wizard/presentation/widgets/tooth_glyph.dart), so the doctor marks and the patient signs the
 * same picture. A 24 × 36 box, root at the top and crown at the bottom (an upper tooth); a lower tooth is flipped.
 */
final class ToothGlyph
{
    /** Start point, then (control 1, control 2, end) triples of cubic segments. */
    private const OUTLINES = [
        'molar' => [3, 22, 2, 15, 3, 6, 5, 2, 6, 0, 8, 1, 8.5, 4, 9, 6.5, 9.5, 9, 10, 12, 10.5, 9, 11, 4, 12, 3, 13, 4, 13.5, 9, 14, 12, 14.5, 9, 15, 6.5, 15.5, 4, 16, 1, 18, 0, 19, 2, 21, 6, 22, 15, 21, 22, 22.5, 26, 22.5, 30, 21, 33, 19.5, 35.5, 17, 35, 15.5, 33.5, 14.5, 35, 13, 35.5, 12, 34, 11, 35.5, 9.5, 35, 8.5, 33.5, 7, 35, 4.5, 35.5, 3, 33, 1.5, 30, 1.5, 26, 3, 22],
        'premolar' => [5, 22, 4, 15, 6, 6, 9, 2, 10, 0.5, 11.5, 1.5, 12, 5, 12.5, 1.5, 14, 0.5, 15, 2, 18, 6, 20, 15, 19, 22, 20.5, 26, 20.5, 30, 19, 33, 17.5, 35.5, 14.5, 35, 12, 33.5, 9.5, 35, 6.5, 35.5, 5, 33, 3.5, 30, 3.5, 26, 5, 22],
        'canine' => [6, 21, 6, 13, 9, 3, 12, 1, 15, 3, 18, 13, 18, 21, 19.5, 25, 19, 29, 16.5, 32, 15, 34, 13.5, 35.5, 12, 36, 10.5, 35.5, 9, 34, 7.5, 32, 5, 29, 4.5, 25, 6, 21],
        'incisor' => [6.5, 20, 7, 12, 9.5, 3, 12, 1.5, 14.5, 3, 17, 12, 17.5, 20, 19, 25, 19, 30, 18.5, 34, 18.3, 35.3, 17.5, 35.8, 16.5, 35.8, 13.5, 35.8, 10.5, 35.8, 7.5, 35.8, 6.5, 35.8, 5.7, 35.3, 5.5, 34, 5, 30, 5, 25, 6.5, 20],
    ];

    /** The gum line: from, control, to (quadratic). */
    private const NECKS = [
        'molar' => [3, 22, 12, 25, 21, 22],
        'premolar' => [5, 22, 12, 24.5, 19, 22],
        'canine' => [6, 21, 12, 23.5, 18, 21],
        'incisor' => [6.5, 20, 12, 22.5, 17.5, 20],
    ];

    /** incisor (1, 2), canine (3), premolar (4, 5 of the permanent teeth) or molar (6–8, and 4–5 of the primary teeth). */
    public static function kind(int $fdi): string
    {
        $position = $fdi % 10;

        return match (true) {
            $position <= 2 => 'incisor',
            $position === 3 => 'canine',
            intdiv($fdi, 10) >= 5, $position >= 6 => 'molar',
            default => 'premolar',
        };
    }

    /** The `d` of the outline of tooth [fdi]; the lower jaw (quadrants 3, 4, 7, 8) is flipped so its root points down. */
    public static function outline(int $fdi): string
    {
        $p = self::OUTLINES[self::kind($fdi)];
        $upper = self::upper($fdi);
        $d = 'M'.self::point($p[0], $p[1], $upper);
        for ($i = 2; $i + 5 < count($p); $i += 6) {
            $d .= ' C'.self::point($p[$i], $p[$i + 1], $upper).' '.self::point($p[$i + 2], $p[$i + 3], $upper).' '.self::point($p[$i + 4], $p[$i + 5], $upper);
        }

        return $d.' Z';
    }

    public static function neck(int $fdi): string
    {
        $n = self::NECKS[self::kind($fdi)];
        $upper = self::upper($fdi);

        return 'M'.self::point($n[0], $n[1], $upper).' Q'.self::point($n[2], $n[3], $upper).' '.self::point($n[4], $n[5], $upper);
    }

    public static function upper(int $fdi): bool
    {
        return in_array(intdiv($fdi, 10), [1, 2, 5, 6], true);
    }

    private static function point(int|float $x, int|float $y, bool $upper): string
    {
        return self::num($x).','.self::num($upper ? $y : 36 - $y);
    }

    private static function num(int|float $v): string
    {
        return rtrim(rtrim(number_format((float) $v, 2, '.', ''), '0'), '.');
    }
}
