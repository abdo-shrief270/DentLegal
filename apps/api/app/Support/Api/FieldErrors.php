<?php

declare(strict_types=1);

namespace App\Support\Api;

/**
 * Validation failures found by code rather than by a rule, each with a stable machine-readable code next to its
 * Arabic message. Rendered like any validation error, with `details.codes` taken from here (see ErrorRenderer).
 */
final class FieldErrors
{
    /** @var array<string, list<string>> */
    private array $messages = [];

    /** @var array<string, list<string>> */
    private array $codes = [];

    public static function make(): self
    {
        return new self;
    }

    /** Throws at once with one failing field. */
    public static function fail(string $field, string $code, string $message): never
    {
        throw self::make()->add($field, $code, $message)->exception();
    }

    public function add(string $field, string $code, string $message): self
    {
        $this->messages[$field][] = $message;
        $this->codes[$field][] = $code;

        return $this;
    }

    /** @return list<string> The fields with at least one error so far. */
    public function fields(): array
    {
        return array_keys($this->messages);
    }

    public function throwIfAny(): void
    {
        if ($this->messages !== []) {
            throw $this->exception();
        }
    }

    private function exception(): CodedValidationException
    {
        $e = CodedValidationException::withMessages($this->messages);
        $e->codes = $this->codes;

        return $e;
    }
}
