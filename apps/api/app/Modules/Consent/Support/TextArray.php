<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use BackedEnum;
use Illuminate\Contracts\Database\Eloquent\CastsAttributes;
use Illuminate\Database\Eloquent\Model;

/**
 * A PostgreSQL text[] column as a PHP list of strings.
 *
 * @implements CastsAttributes<list<string>, list<string|BackedEnum>>
 */
final class TextArray implements CastsAttributes
{
    /** @return list<string> */
    public function get(Model $model, string $key, mixed $value, array $attributes): array
    {
        if (! is_string($value) || $value === '' || $value === '{}') {
            return [];
        }
        // Elements are bare words or double-quoted with backslash escapes.
        preg_match_all('/"((?:[^"\\\\]|\\\\.)*)"|([^,{}]+)/', $value, $matches, PREG_SET_ORDER);

        return array_map(
            static fn (array $m): string => ($m[2] ?? '') !== '' ? $m[2] : stripslashes($m[1]),
            $matches,
        );
    }

    public function set(Model $model, string $key, mixed $value, array $attributes): string
    {
        $items = array_map(
            static fn (mixed $v): string => '"'.addcslashes($v instanceof BackedEnum ? (string) $v->value : (string) $v, '"\\').'"',
            (array) $value,
        );

        return '{'.implode(',', $items).'}';
    }
}
