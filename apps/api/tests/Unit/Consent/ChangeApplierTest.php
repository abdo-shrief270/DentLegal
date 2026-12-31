<?php

namespace Tests\Unit\Consent;

use App\Modules\Consent\Customization\ChangeApplier;
use App\Modules\Consent\Enums\ContentChangeType;
use App\Modules\Consent\Enums\CustomizationMode;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

/** docs/dental-consent-api.md §10: every Change op against every edit policy, enforced by the server. Synthetic text. */
class ChangeApplierTest extends TestCase
{
    /** @return array<string, mixed> */
    private static function block(string $key, string $policy, bool $mandatory = false, bool $review = false): array
    {
        return [
            'key' => $key, 'group' => 'procedure', 'procedure_index' => 1, 'section_type' => 'risks', 'condition' => 'always',
            'dedupe_key' => null, 'edit_policy' => $policy, 'mandatory' => $mandatory, 'review_on_change' => $review,
            'body_ar' => "نص {$key}", 'body_en' => "Text {$key}",
            'source' => ['template_id' => 't', 'version_id' => 'v', 'section_id' => "s-{$key}"],
        ];
    }

    /** @return list<array<string, mixed>> */
    private static function blocks(): array
    {
        return [
            self::block('p1.s1', 'locked', true),
            self::block('p1.s2', 'editable'),
            self::block('p1.s3', 'editable', true),
            self::block('p1.s4', 'addition_only'),
            self::block('p1.s5', 'deletion_restricted'),
            self::block('p1.s6', 'editable', false, true),
        ];
    }

    /** @return array<string, mixed> */
    private static function op(string $op, string $key, ?string $reason = null): array
    {
        return match ($op) {
            'add_block' => ['op' => 'add_block', 'after_key' => $key, 'body_ar' => 'إضافة الطبيب', 'body_en' => 'Doctor addition', 'reason' => $reason],
            'append' => ['op' => 'append', 'key' => $key, 'lang' => 'ar', 'text' => 'جملة مضافة', 'reason' => $reason],
            'replace' => ['op' => 'replace', 'key' => $key, 'lang' => 'en', 'text' => 'New wording', 'reason' => $reason],
            default => ['op' => 'remove_block', 'key' => $key, 'reason' => $reason],
        };
    }

    /**
     * Op × policy × reason → the error code, or null when the change applies (mode `advanced`).
     *
     * @return iterable<string, array{0: string, 1: string, 2: ?string, 3: ?string}>
     */
    public static function matrix(): iterable
    {
        $cases = [
            // locked (mandatory)
            ['add_block', 'p1.s1', null, null], ['append', 'p1.s1', null, 'block_locked'],
            ['replace', 'p1.s1', 'سبب', 'block_locked'], ['remove_block', 'p1.s1', 'سبب', 'block_locked'],
            // editable
            ['add_block', 'p1.s2', null, null], ['append', 'p1.s2', null, null],
            ['replace', 'p1.s2', null, null], ['remove_block', 'p1.s2', null, null],
            // editable and mandatory
            ['append', 'p1.s3', null, null], ['replace', 'p1.s3', null, null], ['remove_block', 'p1.s3', 'سبب', 'block_mandatory'],
            // addition_only
            ['add_block', 'p1.s4', null, null], ['append', 'p1.s4', null, null],
            ['replace', 'p1.s4', 'سبب', 'addition_only'], ['remove_block', 'p1.s4', 'سبب', 'addition_only'],
            // deletion_restricted
            ['add_block', 'p1.s5', null, null], ['append', 'p1.s5', null, null],
            ['replace', 'p1.s5', null, 'reason_required'], ['replace', 'p1.s5', '   ', 'reason_required'], ['replace', 'p1.s5', 'تصحيح', null],
            ['remove_block', 'p1.s5', null, 'reason_required'], ['remove_block', 'p1.s5', 'غير مناسب', null],
            // unknown keys
            ['add_block', 'p9.s9', null, 'block_not_found'], ['append', 'p9.s9', null, 'block_not_found'],
            ['replace', 'p9.s9', null, 'block_not_found'], ['remove_block', 'p9.s9', null, 'block_not_found'],
        ];
        foreach ($cases as [$op, $key, $reason, $code]) {
            yield "{$op} {$key} ".($reason === null ? 'no reason' : 'reason').' → '.($code ?? 'ok') => [$op, $key, $reason, $code];
        }
    }

    #[DataProvider('matrix')]
    public function test_every_op_against_every_policy(string $op, string $key, ?string $reason, ?string $code): void
    {
        $result = ChangeApplier::apply(self::blocks(), [self::op($op, $key, $reason)], CustomizationMode::Advanced, 1);

        if ($code === null) {
            $this->assertFalse($result->failed(), json_encode($result->errors, JSON_UNESCAPED_UNICODE) ?: '');
            $this->assertNotSame([], $result->rows);
        } else {
            $this->assertSame([['index' => 0, 'code' => $code, 'message' => ChangeApplier::message($code)]], $result->errors);
            $this->assertSame([], $result->rows);
        }
    }

    public function test_the_applied_ops_change_the_text_as_specified(): void
    {
        $result = ChangeApplier::apply(self::blocks(), [
            self::op('append', 'p1.s4'),
            self::op('replace', 'p1.s2'),
            self::op('remove_block', 'p1.s5', 'غير مناسب'),
            self::op('add_block', 'p1.s2'),
        ], CustomizationMode::Advanced, 3);

        $this->assertFalse($result->failed());
        $byKey = array_column($result->blocks, null, 'key');
        $this->assertSame("نص p1.s4\nجملة مضافة", $byKey['p1.s4']['body_ar']);
        $this->assertSame('Text p1.s4', $byKey['p1.s4']['body_en']);
        $this->assertSame('New wording', $byKey['p1.s2']['body_en']);
        $this->assertSame('نص p1.s2', $byKey['p1.s2']['body_ar']);
        $this->assertArrayNotHasKey('p1.s5', $byKey);
        $this->assertSame(['p1.s1', 'p1.s2', 'x3', 'p1.s3', 'p1.s4', 'p1.s6'], array_column($result->blocks, 'key'));
        $this->assertSame(ChangeApplier::additionBlock('x3', 'إضافة الطبيب', 'Doctor addition'), $byKey['x3']);

        $this->assertSame([
            ['p1.s4', 'ar', ContentChangeType::Added, 'نص p1.s4', "نص p1.s4\nجملة مضافة", null],
            ['p1.s2', 'en', ContentChangeType::Modified, 'Text p1.s2', 'New wording', null],
            ['p1.s5', 'ar', ContentChangeType::Removed, 'نص p1.s5', null, 'غير مناسب'],
            ['p1.s5', 'en', ContentChangeType::Removed, 'Text p1.s5', null, 'غير مناسب'],
            ['x3', 'ar', ContentChangeType::Added, null, 'إضافة الطبيب', null],
            ['x3', 'en', ContentChangeType::Added, null, 'Doctor addition', null],
        ], array_map(fn (array $r): array => [$r['section_ref'], $r['lang'], $r['change_type'], $r['original_text'], $r['new_text'], $r['reason']], $result->rows));
    }

    public function test_changes_apply_in_order_so_a_new_block_can_be_edited_in_the_same_request(): void
    {
        $result = ChangeApplier::apply(self::blocks(), [
            self::op('add_block', 'p1.s6'),
            ['op' => 'append', 'key' => 'x1', 'lang' => 'en', 'text' => 'More'],
            self::op('add_block', 'x1'),
            ['op' => 'remove_block', 'key' => 'x2'],
        ], CustomizationMode::AdditionalText, 1);

        $this->assertFalse($result->failed());
        $this->assertSame(['p1.s1', 'p1.s2', 'p1.s3', 'p1.s4', 'p1.s5', 'p1.s6', 'x1'], array_column($result->blocks, 'key'));
        $this->assertSame("Doctor addition\nMore", $result->blocks[6]['body_en']);
    }

    public function test_one_failing_change_applies_nothing_and_every_failure_is_listed(): void
    {
        $result = ChangeApplier::apply(self::blocks(), [
            self::op('append', 'p1.s2'),
            self::op('append', 'p1.s1'),
            self::op('replace', 'p1.s4'),
            self::op('remove_block', 'p1.s3'),
        ], CustomizationMode::Advanced, 1);

        $this->assertTrue($result->failed());
        $this->assertSame([[1, 'block_locked'], [2, 'addition_only'], [3, 'block_mandatory']], array_map(fn (array $e): array => [$e['index'], $e['code']], $result->errors));
    }

    public function test_additional_text_mode_only_adds_to_template_blocks(): void
    {
        $mode = CustomizationMode::AdditionalText;
        $codes = fn (array $change): array => array_column(ChangeApplier::apply(self::blocks(), [$change], $mode, 1)->errors, 'code');

        $this->assertSame([], $codes(self::op('append', 'p1.s2')));
        $this->assertSame([], $codes(self::op('add_block', 'p1.s2')));
        $this->assertSame(['advanced_mode_required'], $codes(self::op('replace', 'p1.s2')));
        $this->assertSame(['advanced_mode_required'], $codes(self::op('remove_block', 'p1.s2')));
        // A locked block says so first, whatever the mode.
        $this->assertSame(['block_locked'], $codes(self::op('replace', 'p1.s1')));

        // The doctor's own block stays editable in this mode.
        $withAddition = [...self::blocks(), ChangeApplier::additionBlock('x4', 'نص', 'Text')];
        $result = ChangeApplier::apply($withAddition, [self::op('replace', 'x4'), self::op('remove_block', 'x4')], $mode, 5);
        $this->assertFalse($result->failed());
    }

    public function test_review_on_change_blocks_are_flagged_not_refused(): void
    {
        $result = ChangeApplier::apply(self::blocks(), [self::op('append', 'p1.s6'), self::op('append', 'p1.s2')], CustomizationMode::Advanced, 1);

        $this->assertFalse($result->failed());
        $this->assertSame(['p1.s6'], $result->reviewKeys);
        $this->assertSame([true, false], array_column($result->rows, 'review_flag'));
    }

    public function test_the_block_text_limit_and_changes_that_change_nothing(): void
    {
        $long = str_repeat('أ', 3995);
        $result = ChangeApplier::apply(self::blocks(), [['op' => 'append', 'key' => 'p1.s2', 'lang' => 'ar', 'text' => $long]], CustomizationMode::Advanced, 1);
        $this->assertSame(['text_too_long'], array_column($result->errors, 'code'));

        $result = ChangeApplier::apply(self::blocks(), [['op' => 'replace', 'key' => 'p1.s2', 'lang' => 'en', 'text' => 'Text p1.s2']], CustomizationMode::Advanced, 1);
        $this->assertSame(['no_change'], array_column($result->errors, 'code'));
    }
}
