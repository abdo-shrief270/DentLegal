<?php

declare(strict_types=1);

namespace App\Modules\Credits\Support;

/** Unit conversions: 1 credit = $0.01 = 10 000 micro-USD. Storage is always integer micro-USD. */
final class Credits
{
    public const MICROS_PER_CREDIT = 10_000;

    public static function toMicros(float|int $credits): int
    {
        return (int) round($credits * self::MICROS_PER_CREDIT);
    }

    public static function fromMicros(int $micros): float
    {
        return round($micros / self::MICROS_PER_CREDIT, 2);
    }

    public static function usdToMicros(float $usd): int
    {
        return (int) round($usd * 1_000_000);
    }

    public static function microsToUsd(int $micros): float
    {
        return round($micros / 1_000_000, 6);
    }
}
