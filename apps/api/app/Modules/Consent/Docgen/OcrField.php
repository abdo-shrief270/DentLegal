<?php

declare(strict_types=1);

namespace App\Modules\Consent\Docgen;

/**
 * One field read from an examination sheet (docs/dental-consent-api.md §7, §9.3). A field docgen could not read has no
 * value and is uncertain; the box is normalised to the image (0–1, origin top-left). The value is text, except `age`,
 * which is whole years (see OcrFields).
 *
 * @phpstan-type Box array{x: float, y: float, w: float, h: float}
 */
final class OcrField
{
    public const VALUE_MAX = 200;

    /** @param Box|null $box */
    public function __construct(
        public readonly string|int|null $value,
        public readonly float $confidence,
        public readonly bool $uncertain,
        public readonly ?array $box,
    ) {}

    public static function unread(): self
    {
        return new self(null, 0.0, true, null);
    }

    /** Lenient on shape: anything malformed is dropped rather than trusted. */
    public static function fromArray(mixed $raw): self
    {
        if (! is_array($raw)) {
            return self::unread();
        }
        $value = $raw['value'] ?? null;
        // An integer (an age) is taken as its digits; OcrFields turns it back into a number.
        $value = is_string($value) ? trim($value) : (is_int($value) ? (string) $value : null);
        if ($value === '' || ($value !== null && mb_strlen($value) > self::VALUE_MAX)) {
            $value = null;
        }
        $confidence = is_int($raw['confidence'] ?? null) || is_float($raw['confidence'] ?? null) ? (float) $raw['confidence'] : 0.0;
        $confidence = max(0.0, min(1.0, $confidence));

        return new self(
            $value,
            $value === null ? 0.0 : round($confidence, 4),
            // Nothing read is always uncertain, whatever docgen says.
            $value === null || ($raw['uncertain'] ?? true) !== false,
            $value === null ? null : self::box($raw['box'] ?? null),
        );
    }

    /** The same reading with another value; no value makes it unread. */
    public function withValue(string|int|null $value, bool $uncertain): self
    {
        return $value === null ? self::unread() : new self($value, $this->confidence, $this->uncertain || $uncertain, $this->box);
    }

    /** @return array{value: string|int|null, confidence: float, uncertain: bool, box: Box|null} */
    public function toArray(): array
    {
        return ['value' => $this->value, 'confidence' => $this->confidence, 'uncertain' => $this->uncertain, 'box' => $this->box];
    }

    /** @return Box|null */
    private static function box(mixed $raw): ?array
    {
        if (! is_array($raw)) {
            return null;
        }
        $box = [];
        foreach (['x', 'y', 'w', 'h'] as $key) {
            $n = $raw[$key] ?? null;
            if (! (is_int($n) || is_float($n)) || $n < 0 || $n > 1) {
                return null;
            }
            $box[$key] = round((float) $n, 4);
        }

        return $box;
    }
}
