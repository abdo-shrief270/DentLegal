<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Consent\Support\BlindIndex;

/**
 * A patient's name and identifiers: the name and file number as typed (trimmed), the national ID normalised. Passed
 * around as one object so the readable values never appear as plain arguments in a stack trace, and hidden from dumps.
 */
final class PatientInput
{
    public const NATIONAL_ID_PATTERN = '/^[12][0-9]{9}$/';

    /** A file number as typed: letters, digits, `/ . _ #`, spaces and dashes, with at least one letter or digit. */
    public const FILE_NO_PATTERN = '/^(?=.*[\p{L}\p{N}])[\p{L}\p{N}\/._#\s\p{Z}\-\x{2010}-\x{2015}\x{2212}\x{0640}]+$/u';

    private function __construct(
        public readonly ?string $fullName,
        public readonly ?string $nationalId,
        public readonly ?string $medicalFileNo,
    ) {}

    public static function from(?string $fullName, ?string $nationalId, ?string $medicalFileNo): self
    {
        return new self(self::displayName($fullName), self::identifier($nationalId), self::fileNoDisplay($medicalFileNo));
    }

    /** A file number as shown and stored: what was typed, trimmed. Matching uses its normalised form (keyed hash). */
    public static function fileNoDisplay(?string $value): ?string
    {
        $value = (string) preg_replace('/^[\s\p{Z}]+|[\s\p{Z}]+$/u', '', (string) $value);

        return $value === '' ? null : $value;
    }

    /** The name as shown: trimmed, with runs of whitespace collapsed. Spelling is kept as typed. */
    public static function displayName(?string $name): ?string
    {
        $name = trim((string) preg_replace('/[\s\p{Z}]+/u', ' ', (string) $name));

        return $name === '' ? null : $name;
    }

    public static function identifier(?string $value): ?string
    {
        $value = BlindIndex::normaliseIdentifier((string) $value);

        return $value === '' ? null : $value;
    }

    /** @return array<string, string> */
    public function __debugInfo(): array
    {
        return ['fullName' => '[redacted]', 'nationalId' => '[redacted]', 'medicalFileNo' => '[redacted]'];
    }
}
