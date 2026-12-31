<?php

declare(strict_types=1);

namespace App\Support\Api;

use Illuminate\Validation\ValidationException;

/** A validation failure that carries its own codes per field; thrown through FieldErrors. */
final class CodedValidationException extends ValidationException
{
    /** @var array<string, list<string>> */
    public array $codes = [];
}
