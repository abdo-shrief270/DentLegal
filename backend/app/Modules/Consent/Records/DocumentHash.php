<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use stdClass;

/**
 * The SHA-256 a patient's review and confirmation are bound to (docs/dental-consent-api.md §11, "Canonical document").
 * The app computes the same value from the ConsentDocument it shows, so the canonical form is fixed here and in the
 * contract, and nowhere else:
 *
 * 1. The ConsentDocument JSON exactly as the API returns it, minus `header.clinic.logo.url` (a signed link that changes
 *    with every request). `logo` stays: null, or the object with its other keys.
 * 2. Objects: keys sorted by their UTF-8 bytes, at every depth. Arrays: order kept (blocks stay in document order).
 *    An empty object stays `{}`, an empty array `[]`.
 * 3. Written without any whitespace; strings as UTF-8, escaping only `"`, `\` and U+0000–U+001F (`\b \f \n \r \t`,
 *    otherwise `\u00xx` in lower case); `/` and every other character unescaped; integers in decimal; true, false, null.
 * 4. `document_sha256` = lower-case hex SHA-256 of those bytes.
 */
final class DocumentHash
{
    private const FLAGS = JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_LINE_TERMINATORS | JSON_THROW_ON_ERROR;

    /** @param array<string, mixed>|stdClass $document */
    public static function of(array|stdClass $document): string
    {
        return hash('sha256', self::canonical($document));
    }

    /** @param array<string, mixed>|stdClass $document */
    public static function canonical(array|stdClass $document): string
    {
        // Through JSON first, so a PHP array and the decoded response give the same value ({} vs [] included).
        $doc = json_decode(json_encode($document, self::FLAGS), false, 512, JSON_THROW_ON_ERROR);
        if ($doc instanceof stdClass && ($doc->header ?? null) instanceof stdClass && ($doc->header->clinic ?? null) instanceof stdClass
            && ($doc->header->clinic->logo ?? null) instanceof stdClass) {
            unset($doc->header->clinic->logo->url);
        }

        return json_encode(self::sorted($doc), self::FLAGS);
    }

    private static function sorted(mixed $value): mixed
    {
        if ($value instanceof stdClass) {
            $props = get_object_vars($value);
            ksort($props, SORT_STRING);
            $out = new stdClass;
            foreach ($props as $k => $v) {
                $out->{$k} = self::sorted($v);
            }

            return $out;
        }
        if (is_array($value)) {
            return array_map(self::sorted(...), $value);
        }

        return $value;
    }
}
