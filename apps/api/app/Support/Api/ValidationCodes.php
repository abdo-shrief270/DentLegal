<?php

declare(strict_types=1);

namespace App\Support\Api;

use Illuminate\Support\Str;
use Illuminate\Validation\ClosureValidationRule;
use Illuminate\Validation\Rules\Enum;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

/**
 * Stable codes per failing field (`error.details.codes`), so clients branch on a code instead of on message text.
 *
 * A rule's code is its Laravel name in snake_case (`required`, `min`, `required_without_all`, …), except where a
 * clearer word is used: a pattern rule is `invalid_format`, `exists` is `not_found`, a closure rule is `invalid`,
 * the password policy is `password_weak`, an enum is `in`. Failures raised by code carry their own codes
 * (FieldErrors). A field with a message but no known rule gets `invalid`.
 */
final class ValidationCodes
{
    private const RENAMED = [
        'regex' => 'invalid_format',
        'not_regex' => 'invalid_format',
        'exists' => 'not_found',
    ];

    private const CLASSES = [
        ClosureValidationRule::class => 'invalid',
        Password::class => 'password_weak',
        Enum::class => 'in',
    ];

    /** @return array<string, list<string>> */
    public static function of(ValidationException $e): array
    {
        $codes = $e instanceof CodedValidationException ? $e->codes : self::fromRules($e->validator->failed());
        foreach (array_keys($e->errors()) as $field) {
            $codes[$field] ??= ['invalid'];
        }

        return array_intersect_key($codes, $e->errors());
    }

    /**
     * @param  array<string, array<string, mixed>>  $failed
     * @return array<string, list<string>>
     */
    private static function fromRules(array $failed): array
    {
        $codes = [];
        foreach ($failed as $field => $rules) {
            foreach (array_keys($rules) as $rule) {
                $codes[$field][] = self::code($rule);
            }
            $codes[$field] = array_values(array_unique($codes[$field] ?? []));
        }

        return $codes;
    }

    private static function code(string $rule): string
    {
        if (str_contains($rule, '\\')) {
            return self::CLASSES[$rule] ?? (string) preg_replace('/_rule$/', '', Str::snake(class_basename($rule)));
        }
        $snake = Str::snake($rule);

        return self::RENAMED[$snake] ?? $snake;
    }
}
