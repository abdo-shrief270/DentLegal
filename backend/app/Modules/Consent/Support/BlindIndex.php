<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use App\Modules\Consent\Enums\IdentifierType;
use Illuminate\Container\Attributes\Config;
use Illuminate\Container\Attributes\Singleton;
use Normalizer;
use RuntimeException;

/**
 * Keyed hashes for searching encrypted patient data (DENTAL_CONSENT_PLAN.md §4.2, DC-D4): HMAC-SHA256 with a
 * dedicated key (`DC_BLIND_INDEX_KEY`), never APP_KEY itself. Without the key the hashes can't be recomputed, so a
 * copy of the database doesn't reveal names or IDs by guessing. Changing the key means re-indexing every patient.
 *
 * Identifiers hash as one exact value per type. Names hash as words and word prefixes of 3 or more letters, after a
 * normalisation that makes the usual spelling variants of one Arabic name equal.
 */
#[Singleton]
final class BlindIndex
{
    public const MIN_PREFIX = 3;

    private const DOMAIN_NAME = 'name';

    private const DOMAIN_AGE = 'age';

    public const ARABIC_DIGITS = [
        '٠' => '0', '١' => '1', '٢' => '2', '٣' => '3', '٤' => '4', '٥' => '5', '٦' => '6', '٧' => '7', '٨' => '8', '٩' => '9',
        '۰' => '0', '۱' => '1', '۲' => '2', '۳' => '3', '۴' => '4', '۵' => '5', '۶' => '6', '۷' => '7', '۸' => '8', '۹' => '9',
    ];

    private const ARABIC_LETTERS = [
        'أ' => 'ا', 'إ' => 'ا', 'آ' => 'ا', 'ٱ' => 'ا', // alef forms
        'ة' => 'ه', // ta marbuta
        'ى' => 'ي', 'ی' => 'ي', // alef maqsura, and the Persian ya some keyboards type for it
    ];

    private readonly string $key;

    public function __construct(#[Config('dentlegal.dc_blind_index_key')] ?string $key = null)
    {
        $this->key = self::resolveKey($key);
    }

    public function identifierHash(IdentifierType $type, string $value): string
    {
        return $this->hash($type->value, self::normaliseIdentifier($value));
    }

    /** An age in whole years, for the exact `?age=` filter (§9.2). */
    public function ageHash(int $age): string
    {
        return $this->hash(self::DOMAIN_AGE, (string) $age);
    }

    /**
     * Every hash stored for a name: each normalised word, and each of its prefixes of MIN_PREFIX letters or more.
     *
     * @return list<string>
     */
    public function nameTokens(string $name): array
    {
        $hashes = [];
        foreach (self::nameWords($name) as $word) {
            $hashes[] = $this->hash(self::DOMAIN_NAME, $word);
            for ($length = self::MIN_PREFIX, $max = mb_strlen($word); $length < $max; $length++) {
                $hashes[] = $this->hash(self::DOMAIN_NAME, mb_substr($word, 0, $length));
            }
        }

        return array_values(array_unique($hashes));
    }

    /**
     * One hash per word typed in a search. A word matches a stored name word equal to it or starting with it, since
     * stored prefixes and words share one hash space.
     *
     * @return list<string>
     */
    public function searchTokens(string $text): array
    {
        return array_values(array_unique(array_map(fn (string $w): string => $this->hash(self::DOMAIN_NAME, $w), self::nameWords($text))));
    }

    /** Spaces and dashes removed, Arabic-Indic digits as ASCII, letters upper-cased (file numbers). */
    public static function normaliseIdentifier(string $value): string
    {
        $value = strtr($value, self::ARABIC_DIGITS);
        $value = (string) preg_replace('/[\s\p{Z}\-\x{2010}-\x{2015}\x{2212}\x{0640}]+/u', '', $value);

        return mb_strtoupper($value, 'UTF-8');
    }

    /**
     * Arabic: tashkeel and tatweel removed, alef forms unified, ta marbuta as ha, alef maqsura as ya. Latin lower-cased.
     * Anything that is neither a letter nor a digit separates words; whitespace is collapsed.
     */
    public static function normaliseName(string $name): string
    {
        // Compatibility forms (Arabic presentation forms, ligatures, full-width Latin) become plain letters first.
        $name = Normalizer::normalize($name, Normalizer::FORM_KC) ?: $name;
        $name = (string) preg_replace('/[\x{0610}-\x{061A}\x{064B}-\x{065F}\x{0670}\x{06D6}-\x{06ED}\x{0640}]/u', '', $name);
        $name = strtr($name, self::ARABIC_LETTERS + self::ARABIC_DIGITS);
        $name = mb_strtolower($name, 'UTF-8');
        $name = (string) preg_replace('/[^\p{L}\p{N}]+/u', ' ', $name);

        return trim($name);
    }

    /** @return list<string> */
    public static function nameWords(string $name): array
    {
        $normalised = self::normaliseName($name);

        return $normalised === '' ? [] : array_values(array_unique(explode(' ', $normalised)));
    }

    private function hash(string $domain, string $value): string
    {
        return hash_hmac('sha256', $domain."\x1F".$value, $this->key);
    }

    /** `base64:`-prefixed keys are decoded like APP_KEY. Outside production a missing key is derived from APP_KEY. */
    private static function resolveKey(?string $configured): string
    {
        $configured = trim((string) $configured);
        if ($configured !== '') {
            $key = str_starts_with($configured, 'base64:') ? base64_decode(substr($configured, 7), true) : $configured;
            if ($key === false || strlen($key) < 32) {
                throw new RuntimeException('DC_BLIND_INDEX_KEY must be at least 32 bytes.');
            }

            return $key;
        }
        if (app()->environment('production')) {
            throw new RuntimeException('DC_BLIND_INDEX_KEY is not set.');
        }
        $appKey = (string) config('app.key');
        if ($appKey === '') {
            throw new RuntimeException('Neither DC_BLIND_INDEX_KEY nor APP_KEY is set.');
        }

        return hash_hmac('sha256', 'dental-consent/blind-index/v1', $appKey, true);
    }
}
