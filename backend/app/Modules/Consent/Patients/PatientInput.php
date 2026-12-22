<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

use App\Modules\Consent\Support\BlindIndex;
use App\Support\Phone;

/**
 * A patient's name, identifiers, age and sex: the name and file number as typed (trimmed), the national ID
 * normalised, the mobile as `+9665XXXXXXXX`. Passed around as one object so the readable values never appear as plain arguments in a
 * stack trace, and hidden from dumps.
 */
final class PatientInput
{
    public const NATIONAL_ID_PATTERN = '/^[12][0-9]{9}$/';

    /** A file number as typed: letters, digits, `/ . _ #`, spaces and dashes, with at least one letter or digit. */
    public const FILE_NO_PATTERN = '/^(?=.*[\p{L}\p{N}])[\p{L}\p{N}\/._#\s\p{Z}\-\x{2010}-\x{2015}\x{2212}\x{0640}]+$/u';

    /** A Saudi mobile as stored (§9.2). */
    public const MOBILE_PATTERN = '/^\+9665[0-9]{8}$/';

    public const MOBILE_OWNERS = ['patient', 'guardian'];

    /** «الجنس / Sex» of the paper form; optional, typed by staff, never read from the sheet. */
    public const SEXES = ['male', 'female'];

    private function __construct(
        public readonly ?string $fullName,
        public readonly ?string $nationalId,
        public readonly ?string $medicalFileNo,
        public readonly ?string $mobile = null,
        public readonly string $mobileOwner = 'patient',
        public readonly ?int $age = null,
        public readonly ?string $sex = null,
    ) {}

    public static function from(
        ?string $fullName,
        ?string $nationalId,
        ?string $medicalFileNo,
        ?string $mobile = null,
        ?string $mobileOwner = null,
        ?int $age = null,
        ?string $sex = null,
    ): self {
        return new self(
            self::displayName($fullName), self::identifier($nationalId), self::fileNoDisplay($medicalFileNo),
            self::mobile($mobile), in_array($mobileOwner, self::MOBILE_OWNERS, true) ? $mobileOwner : 'patient', $age,
            in_array($sex, self::SEXES, true) ? $sex : null,
        );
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

    /**
     * `05XXXXXXXX`, `5XXXXXXXX`, `9665…`, `+9665…`, with spaces, dashes or Arabic-Indic digits, as `+9665XXXXXXXX`;
     * null when it is not a Saudi mobile number.
     */
    public static function mobile(?string $value): ?string
    {
        $value = self::identifier($value);

        return $value === null ? null : Phone::normalizeSaudiMobile($value);
    }

    /**
     * A search text that is a Saudi mobile written with its prefix (`05…`, `9665…`, `+9665…`), as `+9665XXXXXXXX`.
     * A bare `5XXXXXXXX` is not taken as a mobile in a search: it could be a file number.
     */
    public static function searchMobile(string $q): ?string
    {
        $value = self::identifier($q);

        return $value !== null && preg_match('/^(?:\+9665|009665|9665|05)[0-9]{8}$/', $value) === 1 ? self::mobile($value) : null;
    }

    /** Whole years written with ASCII or Arabic-Indic digits (`34`, `٣٤`) as a number; anything else null. */
    public static function age(string|int|null $value): ?int
    {
        if (is_int($value)) {
            return $value >= 0 ? $value : null;
        }
        $digits = trim(strtr((string) $value, BlindIndex::ARABIC_DIGITS));

        return preg_match('/^[0-9]{1,3}$/', $digits) === 1 ? (int) $digits : null;
    }

    /** @return array<string, string> */
    public function __debugInfo(): array
    {
        return [
            'fullName' => '[redacted]', 'nationalId' => '[redacted]', 'medicalFileNo' => '[redacted]',
            'mobile' => '[redacted]', 'mobileOwner' => $this->mobileOwner, 'age' => '[redacted]',
            'sex' => '[redacted]',
        ];
    }
}
