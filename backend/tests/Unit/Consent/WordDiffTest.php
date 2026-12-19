<?php

namespace Tests\Unit\Consent;

use App\Modules\Consent\Customization\WordDiff;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

/** docs/dental-consent-api.md §10: the server's word-level diff, Arabic and English alike. Synthetic text. */
class WordDiffTest extends TestCase
{
    /** @param list<array{op: string, text: string}> $ops */
    private static function side(array $ops, string $skip): string
    {
        return implode('', array_map(fn (array $o): string => $o['op'] === $skip ? '' : $o['text'], $ops));
    }

    /** @param list<array{op: string, text: string}> $ops */
    private function assertRebuilds(string $old, string $new, array $ops): void
    {
        $this->assertSame($old, self::side($ops, 'insert'), 'equal + delete must rebuild the old text');
        $this->assertSame($new, self::side($ops, 'delete'), 'equal + insert must rebuild the new text');
        foreach ($ops as $i => $o) {
            $this->assertNotSame('', $o['text']);
            if ($i > 0) {
                $this->assertFalse($ops[$i - 1]['op'] === $o['op'], 'neighbours never share an op');
            }
        }
    }

    public function test_identical_texts_are_one_equal_run(): void
    {
        $this->assertSame([['op' => 'equal', 'text' => 'قد يحدث ألم بسيط.']], WordDiff::diff('قد يحدث ألم بسيط.', 'قد يحدث ألم بسيط.'));
        $this->assertSame([], WordDiff::diff('', ''));
    }

    public function test_an_arabic_word_replaced_in_the_middle(): void
    {
        $old = 'قد يحدث ألم بسيط بعد العلاج.';
        $new = 'قد يحدث تورم بسيط بعد العلاج.';

        $ops = WordDiff::diff($old, $new);

        $this->assertSame([
            ['op' => 'equal', 'text' => 'قد يحدث '],
            ['op' => 'delete', 'text' => 'ألم'],
            ['op' => 'insert', 'text' => 'تورم'],
            ['op' => 'equal', 'text' => ' بسيط بعد العلاج.'],
        ], $ops);
        $this->assertRebuilds($old, $new, $ops);
    }

    public function test_an_arabic_sentence_appended_on_a_new_line(): void
    {
        $old = 'يُنصح بتجنب الأكل لمدة ساعتين.';
        $new = "يُنصح بتجنب الأكل لمدة ساعتين.\nراجع العيادة عند الحاجة.";

        $ops = WordDiff::diff($old, $new);

        $this->assertSame([
            ['op' => 'equal', 'text' => $old],
            ['op' => 'insert', 'text' => "\nراجع العيادة عند الحاجة."],
        ], $ops);
    }

    public function test_arabic_diacritics_and_punctuation_belong_to_their_word(): void
    {
        $ops = WordDiff::diff('السنُّ، ثم اللثة', 'السنّ، ثم اللثة');

        $this->assertSame([
            ['op' => 'delete', 'text' => 'السنُّ،'],
            ['op' => 'insert', 'text' => 'السنّ،'],
            ['op' => 'equal', 'text' => ' ثم اللثة'],
        ], $ops);
    }

    public function test_english_words_deleted_and_inserted(): void
    {
        $old = 'You may feel mild pain after the procedure.';
        $new = 'You may feel pain and swelling after the procedure.';

        $ops = WordDiff::diff($old, $new);

        $this->assertSame([
            ['op' => 'equal', 'text' => 'You may feel '],
            ['op' => 'delete', 'text' => 'mild '],
            ['op' => 'equal', 'text' => 'pain'],
            ['op' => 'insert', 'text' => ' and swelling'],
            ['op' => 'equal', 'text' => ' after the procedure.'],
        ], $ops);
        $this->assertRebuilds($old, $new, $ops);
    }

    public function test_a_whole_replacement_reads_as_one_change(): void
    {
        $ops = WordDiff::diff('one two', 'uno dos');

        $this->assertSame([['op' => 'delete', 'text' => 'one two'], ['op' => 'insert', 'text' => 'uno dos']], $ops);
    }

    public function test_from_and_to_empty(): void
    {
        $this->assertSame([['op' => 'insert', 'text' => 'نص جديد']], WordDiff::diff('', 'نص جديد'));
        $this->assertSame([['op' => 'delete', 'text' => 'Old text']], WordDiff::diff('Old text', ''));
    }

    public function test_mixed_arabic_and_english_in_one_text(): void
    {
        $old = "سيتم علاج السن 36 (lower left molar).\n- راحة تامة";
        $new = "سيتم علاج السن 37 (lower left molar).\n- راحة تامة\n- **مهم:** لا تمضغ على الجهة المعالجة";

        $ops = WordDiff::diff($old, $new);

        $this->assertRebuilds($old, $new, $ops);
        $this->assertSame(['equal', 'delete', 'insert', 'equal', 'insert'], array_column($ops, 'op'));
        $this->assertSame('36', $ops[1]['text']);
        $this->assertSame('37', $ops[2]['text']);
    }

    public function test_the_common_subsequence_is_the_longest(): void
    {
        // Greedy matching on "a" first would keep 1 word; the LCS keeps "b c d".
        $ops = WordDiff::diff('a b c d', 'b c d a');

        $this->assertSame('b c d', trim(implode('', array_map(fn (array $o): string => $o['op'] === 'equal' ? $o['text'] : '', $ops))));
        $this->assertRebuilds('a b c d', 'b c d a', $ops);
    }

    /** @return iterable<string, array{0: int}> */
    public static function seeds(): iterable
    {
        foreach ([1, 2, 3, 4, 5, 6, 7, 8] as $seed) {
            yield "seed {$seed}" => [$seed];
        }
    }

    #[DataProvider('seeds')]
    public function test_random_edits_always_rebuild_both_texts_with_a_maximal_common_part(int $seed): void
    {
        mt_srand($seed);
        $words = ['قد', 'يحدث', 'ألم', 'تورم', 'السن', 'العلاج', 'pain', 'tooth', 'the', 'and', '**مهم**', '-', '،', 'نزيف'];
        $make = function (int $n) use ($words): string {
            $out = '';
            for ($i = 0; $i < $n; $i++) {
                $out .= $words[mt_rand(0, count($words) - 1)].(mt_rand(0, 6) === 0 ? "\n" : ' ');
            }

            return rtrim($out);
        };
        for ($round = 0; $round < 25; $round++) {
            $old = $make(mt_rand(0, 30));
            $new = $make(mt_rand(0, 30));
            $ops = WordDiff::diff($old, $new);
            $this->assertRebuilds($old, $new, $ops);

            $equalWords = 0;
            foreach ($ops as $o) {
                if ($o['op'] === 'equal') {
                    $equalWords += count(array_filter(WordDiff::tokens($o['text']), fn (string $t): bool => trim($t) !== ''));
                }
            }
            $this->assertGreaterThanOrEqual(self::lcsWords($old, $new), $equalWords, "round {$round}");
        }
    }

    private static function lcsWords(string $a, string $b): int
    {
        $x = preg_split('/\s+/u', $a, -1, PREG_SPLIT_NO_EMPTY) ?: [];
        $y = preg_split('/\s+/u', $b, -1, PREG_SPLIT_NO_EMPTY) ?: [];
        $prev = array_fill(0, count($y) + 1, 0);
        foreach ($x as $i => $xi) {
            $row = [0];
            foreach ($y as $j => $yj) {
                $row[$j + 1] = $xi === $yj ? $prev[$j] + 1 : max($prev[$j + 1], $row[$j]);
            }
            $prev = $row;
        }

        return $prev[count($y)];
    }

    public function test_long_texts_stay_fast_and_correct(): void
    {
        $old = trim(str_repeat('قد يحدث ألم بسيط بعد العلاج ويزول خلال أيام. ', 80));
        $new = str_replace('ألم', 'تورم', $old);
        $this->assertLessThanOrEqual(4000, mb_strlen($old));

        $started = microtime(true);
        $ops = WordDiff::diff($old, $new);

        $this->assertRebuilds($old, $new, $ops);
        $this->assertCount(80, array_filter($ops, fn (array $o): bool => $o['op'] === 'insert'));
        $this->assertLessThan(3.0, microtime(true) - $started);
    }
}
