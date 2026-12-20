<?php

declare(strict_types=1);

namespace App\Modules\Consent\Customization;

use App\Modules\Consent\Enums\ContentChangeType;
use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Consent\Enums\EditPolicy;

/**
 * Applies a list of Change operations to the blocks of a revision (docs/dental-consent-api.md §10) and enforces each
 * block's edit policy. Pure: it reads nothing and writes nothing. Changes apply in order to a working copy, so a later
 * change sees an earlier one (a block added by change 0 can be appended to by change 1). Every failing change is
 * reported, each with its index and code; if any fails, nothing is applied.
 *
 * Rules, checked in this order for the block a change targets:
 * - the key must be a block of the working copy (`block_not_found`);
 * - `locked` takes no change at all (`block_locked`);
 * - mode `additional_text` adds text only: `replace` and `remove_block` on a template block need mode `advanced`
 *   or `saved_version` (`advanced_mode_required`); the doctor's own `x<n>` blocks stay fully editable;
 * - `append`: allowed on `editable`, `addition_only` and `deletion_restricted`;
 * - `replace`: `editable`, or `deletion_restricted` with a reason (`reason_required`); `addition_only` refuses it;
 * - `remove_block`: never a `mandatory` block (`block_mandatory`); `addition_only` refuses it; `deletion_restricted`
 *   needs a reason;
 * - the text after the change is at most MAX_TEXT characters (`text_too_long`), and a change must change something
 *   (`no_change`).
 */
final class ChangeApplier
{
    public const MAX_TEXT = 4000;

    public const ADDITION_PREFIX = 'x';

    private const MESSAGES = [
        'block_not_found' => 'هذا القسم غير موجود في النسخة الحالية من الإقرار.',
        'block_locked' => 'هذا القسم مقفل ولا يمكن تعديله.',
        'block_mandatory' => 'هذا القسم إلزامي ولا يمكن حذفه.',
        'addition_only' => 'هذا القسم يقبل الإضافة في آخره فقط.',
        'reason_required' => 'اكتب سبب الحذف أو الاستبدال في هذا القسم.',
        'advanced_mode_required' => 'تعديل نص النموذج أو حذفه يتطلّب تفعيل وضع التعديل المتقدم.',
        'text_too_long' => 'يجب ألا يتجاوز نص القسم 4000 حرف.',
        'no_change' => 'هذا التعديل لا يغيّر النص.',
    ];

    /** @var list<array<string, mixed>> */
    private array $blocks;

    /** @var list<array{section_ref: string, lang: string, change_type: ContentChangeType, original_text: ?string, new_text: ?string, reason: ?string, review_flag: bool}> */
    private array $rows = [];

    /** @var list<array{index: int, code: string, message: string}> */
    private array $errors = [];

    /** @var array<string, true> */
    private array $reviewKeys = [];

    /** @param list<array<string, mixed>> $blocks */
    private function __construct(array $blocks, private readonly CustomizationMode $mode, private int $nextAddition)
    {
        $this->blocks = $blocks;
    }

    /**
     * @param  list<array<string, mixed>>  $blocks  the base revision's content
     * @param  list<array<string, mixed>>  $changes  validated Change objects
     * @param  int  $nextAddition  the number of the next `x<n>` block (never reused within a consent)
     */
    public static function apply(array $blocks, array $changes, CustomizationMode $mode, int $nextAddition): AppliedChanges
    {
        $applier = new self($blocks, $mode, $nextAddition);
        foreach ($changes as $index => $change) {
            $code = $applier->one($change);
            if ($code !== null) {
                $applier->errors[] = ['index' => $index, 'code' => $code, 'message' => self::MESSAGES[$code]];
            }
        }

        return new AppliedChanges($applier->blocks, $applier->rows, $applier->errors, array_keys($applier->reviewKeys));
    }

    public static function message(string $code): string
    {
        return self::MESSAGES[$code];
    }

    public static function isAddition(string $key): bool
    {
        return preg_match('/^'.self::ADDITION_PREFIX.'\d+$/', $key) === 1;
    }

    /** @param array<string, mixed> $change */
    private function one(array $change): ?string
    {
        $op = (string) $change['op'];
        $reason = self::reason($change['reason'] ?? null);
        if ($op === 'add_block') {
            return $this->addBlock((string) $change['after_key'], self::text($change['body_ar'] ?? null), self::text($change['body_en'] ?? null), $reason);
        }

        $key = (string) $change['key'];
        $at = $this->find($key);
        if ($at === null) {
            return 'block_not_found';
        }
        $block = $this->blocks[$at];
        $policy = EditPolicy::tryFrom((string) ($block['edit_policy'] ?? '')) ?? EditPolicy::Locked;
        if ($policy === EditPolicy::Locked) {
            return 'block_locked';
        }
        if ($op !== 'append' && $this->mode === CustomizationMode::AdditionalText && ! self::isAddition($key)) {
            return 'advanced_mode_required';
        }

        return match ($op) {
            'append' => $this->append($at, (string) $change['lang'], self::text($change['text'] ?? null), $reason),
            'replace' => $this->replace($at, $policy, (string) $change['lang'], self::text($change['text'] ?? null), $reason),
            default => $this->remove($at, $policy, $reason),
        };
    }

    private function addBlock(string $afterKey, string $bodyAr, string $bodyEn, ?string $reason): ?string
    {
        $at = $this->find($afterKey);
        if ($at === null) {
            return 'block_not_found';
        }
        $key = self::ADDITION_PREFIX.$this->nextAddition++;
        array_splice($this->blocks, $at + 1, 0, [self::additionBlock($key, $bodyAr, $bodyEn)]);
        foreach (['ar' => $bodyAr, 'en' => $bodyEn] as $lang => $text) {
            if ($text !== '') {
                $this->row($key, $lang, ContentChangeType::Added, null, $text, $reason, false);
            }
        }

        return null;
    }

    private function append(int $at, string $lang, string $text, ?string $reason): ?string
    {
        $old = (string) ($this->blocks[$at]['body_'.$lang] ?? '');
        $new = $old === '' ? $text : $old."\n".$text;
        if (mb_strlen($new) > self::MAX_TEXT) {
            return 'text_too_long';
        }
        $this->set($at, $lang, $old, $new, ContentChangeType::Added, $reason);

        return null;
    }

    private function replace(int $at, EditPolicy $policy, string $lang, string $text, ?string $reason): ?string
    {
        if ($policy === EditPolicy::AdditionOnly) {
            return 'addition_only';
        }
        if ($policy === EditPolicy::DeletionRestricted && $reason === null) {
            return 'reason_required';
        }
        $old = (string) ($this->blocks[$at]['body_'.$lang] ?? '');
        if ($old === $text) {
            return 'no_change';
        }
        $this->set($at, $lang, $old, $text, ContentChangeType::Modified, $reason);

        return null;
    }

    private function remove(int $at, EditPolicy $policy, ?string $reason): ?string
    {
        $block = $this->blocks[$at];
        if (($block['mandatory'] ?? false) === true) {
            return 'block_mandatory';
        }
        if ($policy === EditPolicy::AdditionOnly) {
            return 'addition_only';
        }
        if ($policy === EditPolicy::DeletionRestricted && $reason === null) {
            return 'reason_required';
        }
        array_splice($this->blocks, $at, 1);
        foreach (['ar', 'en'] as $lang) {
            $old = (string) ($block['body_'.$lang] ?? '');
            if ($old !== '') {
                $this->row((string) $block['key'], $lang, ContentChangeType::Removed, $old, null, $reason, (bool) ($block['review_on_change'] ?? false));
            }
        }

        return null;
    }

    private function set(int $at, string $lang, string $old, string $new, ContentChangeType $type, ?string $reason): void
    {
        $this->blocks[$at]['body_'.$lang] = $new;
        $this->row((string) $this->blocks[$at]['key'], $lang, $type, $old === '' ? null : $old, $new, $reason, (bool) ($this->blocks[$at]['review_on_change'] ?? false));
    }

    private function row(string $key, string $lang, ContentChangeType $type, ?string $old, ?string $new, ?string $reason, bool $review): void
    {
        $this->rows[] = [
            'section_ref' => $key, 'lang' => $lang, 'change_type' => $type,
            'original_text' => $old, 'new_text' => $new, 'reason' => $reason, 'review_flag' => $review,
        ];
        if ($review) {
            $this->reviewKeys[$key] = true;
        }
    }

    private function find(string $key): ?int
    {
        foreach ($this->blocks as $i => $b) {
            if (($b['key'] ?? null) === $key) {
                return $i;
            }
        }

        return null;
    }

    /**
     * The doctor's own block, in the shape of a composed block (docs/dental-consent-api.md §8), with no template source.
     *
     * @return array<string, mixed>
     */
    public static function additionBlock(string $key, string $bodyAr, string $bodyEn): array
    {
        return [
            'key' => $key, 'group' => 'additions', 'procedure_index' => null,
            'section_type' => 'additions', 'condition' => 'always', 'dedupe_key' => null,
            'edit_policy' => EditPolicy::Editable->value, 'mandatory' => false, 'review_on_change' => false,
            'body_ar' => $bodyAr, 'body_en' => $bodyEn,
            'source' => ['template_id' => null, 'version_id' => null, 'section_id' => null],
        ];
    }

    /** Line endings unified and the text trimmed, as template bodies are stored. */
    public static function text(mixed $text): string
    {
        return is_string($text) ? trim(str_replace(["\r\n", "\r"], "\n", $text)) : '';
    }

    private static function reason(mixed $reason): ?string
    {
        $reason = is_string($reason) ? trim($reason) : '';

        return $reason === '' ? null : $reason;
    }
}
