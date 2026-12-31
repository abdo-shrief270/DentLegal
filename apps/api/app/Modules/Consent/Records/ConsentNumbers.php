<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use Illuminate\Support\Facades\DB;
use LogicException;

/**
 * Consent numbers `DC-<year>-<000123>` (docs/dental-consent-api.md §8): one sequence per year across the platform.
 *
 * The upsert bumps the year's row and keeps it locked until the surrounding transaction ends, so concurrent creates
 * queue on that row: no two transactions can hold the same value, and a rolled-back create gives its number back.
 * Must run inside the create transaction; outside one the number would be committed before the record exists.
 */
final class ConsentNumbers
{
    public const GA_SUFFIX = '-GA';

    /** The statement itself, shared with the concurrency test that runs it on separate connections. */
    public const UPSERT = 'INSERT INTO consent_number_sequences (year, last_value) VALUES (?, 1)
        ON CONFLICT (year) DO UPDATE SET last_value = consent_number_sequences.last_value + 1 RETURNING last_value';

    public function next(int $year): string
    {
        if (DB::transactionLevel() === 0) {
            throw new LogicException('Consent numbers are allocated inside the create transaction.');
        }

        return self::format($year, self::allocate($year));
    }

    public static function format(int $year, int $value): string
    {
        return sprintf('DC-%04d-%06d', $year, $value);
    }

    public static function ga(string $treatmentNumber): string
    {
        return $treatmentNumber.self::GA_SUFFIX;
    }

    private static function allocate(int $year): int
    {
        $row = DB::selectOne(self::UPSERT, [$year]);

        return (int) $row->last_value;
    }
}
