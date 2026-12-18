<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Consent\Support\BlindIndex;

/**
 * A patient's name and identifiers as typed, normalised for storage and hashing. Passed around as one object so the
 * readable values never appear as plain arguments in a stack trace, and hidden from dumps.
 */
final class PatientInput
{
    public const NATIONAL_ID_PATTERN = '/^[12][0-9]{9}$/';

    private function __construct(
        public readonly ?string $fullName,
        public readonly ?string $nationalId,
        public readonly ?string $medicalFileNo,
    ) {}

    public static function from(?string $fullName, ?string $nationalId, ?string $medicalFileNo): self
    {
        return new self(self::displayName($fullName), self::identifier($nationalId), self::identifier($medicalFileNo));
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
