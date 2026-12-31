<?php

declare(strict_types=1);

namespace App\Modules\Consent\Customization;

/**
 * Word-level diff of two texts (docs/dental-consent-api.md §10), for Arabic and English alike.
 *
 * The text is cut into tokens that are either a run of whitespace or a run of anything else, so a word keeps its
 * punctuation and diacritics (Arabic "السن،" is one token) and nothing depends on the script. The longest common
 * subsequence of the two token lists, counted in words (whitespace weighs nothing), decides what is equal; the rest is deleted from `old` or inserted from `new`.
 * Adjacent tokens with the same op are merged, and in a changed stretch the deletion comes before the insertion.
 *
 * Invariants (tested): the `equal` + `delete` texts in order rebuild `old`; the `equal` + `insert` texts rebuild `new`.
 *
 * The common prefix and suffix are cut first, so a typical edit (a sentence appended, a word changed) leaves a small
 * middle. The middle is solved with the classic dynamic programme, keeping two rows of lengths and one byte of
 * direction per cell. Above MAX_CELLS cells (two unrelated 4,000-character texts are well below it) the middle is
 * reported as one deletion and one insertion, which is still correct, only coarser.
 */
final class WordDiff
{
    public const MAX_CELLS = 4_000_000;

    /** @return list<array{op: 'equal'|'insert'|'delete', text: string}> */
    public static function diff(string $old, string $new): array
    {
        $a = self::tokens($old);
        $b = self::tokens($new);

        $prefix = 0;
        $max = min(count($a), count($b));
        while ($prefix < $max && $a[$prefix] === $b[$prefix]) {
            $prefix++;
        }
        $suffix = 0;
        while ($suffix < $max - $prefix && $a[count($a) - 1 - $suffix] === $b[count($b) - 1 - $suffix]) {
            $suffix++;
        }

        $ops = [];
        foreach (array_slice($a, 0, $prefix) as $t) {
            $ops[] = ['equal', $t];
        }
        $midA = array_slice($a, $prefix, count($a) - $prefix - $suffix);
        $midB = array_slice($b, $prefix, count($b) - $prefix - $suffix);
        foreach (self::middle($midA, $midB) as $op) {
            $ops[] = $op;
        }
        foreach (array_slice($a, count($a) - $suffix) as $t) {
            $ops[] = ['equal', $t];
        }

        return self::absorbSpaces(self::merge($ops));
    }

    /** @return list<string> Whitespace runs and runs of anything else, in order; they concatenate back to the text. */
    public static function tokens(string $text): array
    {
        if ($text === '') {
            return [];
        }
        preg_match_all('/\s+|\S+/u', $text, $m);

        return $m[0];
    }

    /**
     * @param  list<string>  $a
     * @param  list<string>  $b
     * @return list<array{0: string, 1: string}>
     */
    private static function middle(array $a, array $b): array
    {
        $n = count($a);
        $m = count($b);
        if ($n === 0 || $m === 0 || $n * $m > self::MAX_CELLS) {
            return [
                ...array_map(fn (string $t): array => ['delete', $t], $a),
                ...array_map(fn (string $t): array => ['insert', $t], $b),
            ];
        }

        // lcs[i][j] = the most words a[i..] and b[j..] can share in order (a shared space counts 0, so spaces never
        // outweigh a word), computed from the end with two rows. dir holds, per cell, how
        // the walk from (0, 0) continues: 'e' both equal, 'd' delete a[i], 'i' insert b[j]. Deleting first on a tie.
        $dir = str_repeat('d', $n * $m);
        $weight = array_map(fn (string $t): int => trim($t) === '' ? 0 : 1, $a);
        $next = array_fill(0, $m + 1, 0);
        for ($i = $n - 1; $i >= 0; $i--) {
            $row = array_fill(0, $m + 1, 0);
            for ($j = $m - 1; $j >= 0; $j--) {
                $skip = max($next[$j], $row[$j + 1]);
                if ($a[$i] === $b[$j] && $skip <= $next[$j + 1] + $weight[$i]) {
                    $row[$j] = $next[$j + 1] + $weight[$i];
                    $dir[$i * $m + $j] = 'e';
                } elseif ($next[$j] >= $row[$j + 1]) {
                    $row[$j] = $next[$j];
                } else {
                    $row[$j] = $row[$j + 1];
                    $dir[$i * $m + $j] = 'i';
                }
            }
            $next = $row;
        }

        $ops = [];
        $i = 0;
        $j = 0;
        while ($i < $n && $j < $m) {
            $d = $dir[$i * $m + $j];
            if ($d === 'e') {
                $ops[] = ['equal', $a[$i++]];
                $j++;
            } elseif ($d === 'd') {
                $ops[] = ['delete', $a[$i++]];
            } else {
                $ops[] = ['insert', $b[$j++]];
            }
        }
        while ($i < $n) {
            $ops[] = ['delete', $a[$i++]];
        }
        while ($j < $m) {
            $ops[] = ['insert', $b[$j++]];
        }

        return $ops;
    }

    /**
     * Joins neighbours with the same op, and within each changed stretch (between two equal runs) puts every
     * deletion before every insertion, so a reader sees "old → new" once per stretch.
     *
     * @param  list<array{0: string, 1: string}>  $ops
     * @return list<array{op: 'equal'|'insert'|'delete', text: string}>
     */
    private static function merge(array $ops): array
    {
        /** @var list<array{op: 'equal'|'insert'|'delete', text: string}> $out */
        $out = [];
        $deleted = '';
        $inserted = '';
        foreach ($ops as [$op, $text]) {
            if ($op === 'delete') {
                $deleted .= $text;
            } elseif ($op === 'insert') {
                $inserted .= $text;
            } else {
                self::flush($out, $deleted, $inserted);
                $deleted = '';
                $inserted = '';
                self::appendEqual($out, $text);
            }
        }
        self::flush($out, $deleted, $inserted);

        return $out;
    }

    /**
     * Writes one changed stretch: its deletion, then its insertion. A space both sides start or end with is not a
     * change: it moves out to the equal text around it.
     *
     * @param  list<array{op: 'equal'|'insert'|'delete', text: string}>  $out
     */
    private static function flush(array &$out, string $deleted, string $inserted): void
    {
        $trail = '';
        if ($deleted !== '' && $inserted !== '') {
            foreach (['lead' => '/^\s+/u', 'trail' => '/\s+$/u'] as $side => $pattern) {
                $d = preg_match($pattern, $deleted, $m1) === 1 ? $m1[0] : '';
                $i = preg_match($pattern, $inserted, $m2) === 1 ? $m2[0] : '';
                if ($d === '' || $d !== $i || $d === $deleted || $i === $inserted) {
                    continue;
                }
                $len = strlen($d);
                if ($side === 'lead') {
                    $deleted = substr($deleted, $len);
                    $inserted = substr($inserted, $len);
                    self::appendEqual($out, $d);
                } else {
                    $deleted = substr($deleted, 0, -$len);
                    $inserted = substr($inserted, 0, -$len);
                    $trail = $d;
                }
            }
        }
        if ($deleted !== '') {
            $out[] = ['op' => 'delete', 'text' => $deleted];
        }
        if ($inserted !== '') {
            $out[] = ['op' => 'insert', 'text' => $inserted];
        }
        if ($trail !== '') {
            $out[] = ['op' => 'equal', 'text' => $trail];
        }
    }

    /** @param list<array{op: 'equal'|'insert'|'delete', text: string}> $out */
    private static function appendEqual(array &$out, string $text): void
    {
        $last = array_key_last($out);
        if ($last !== null && $out[$last]['op'] === 'equal') {
            $out[$last]['text'] .= $text;
        } else {
            $out[] = ['op' => 'equal', 'text' => $text];
        }
    }

    /**
     * A lone space kept "equal" between two changed stretches only splits one change into two; it is folded into
     * them, so "one two" → "uno dos" reads as one replacement.
     *
     * @param  list<array{op: 'equal'|'insert'|'delete', text: string}>  $merged
     * @return list<array{op: 'equal'|'insert'|'delete', text: string}>
     */
    private static function absorbSpaces(array $merged): array
    {
        $raw = [];
        $last = count($merged) - 1;
        foreach ($merged as $k => $o) {
            $between = $k > 0 && $k < $last && $merged[$k - 1]['op'] !== 'equal' && $merged[$k + 1]['op'] !== 'equal';
            if ($o['op'] === 'equal' && $between && preg_match('/^\s+$/u', $o['text']) === 1) {
                $raw[] = ['delete', $o['text']];
                $raw[] = ['insert', $o['text']];
            } else {
                $raw[] = [$o['op'], $o['text']];
            }
        }

        return self::merge($raw);
    }
}
