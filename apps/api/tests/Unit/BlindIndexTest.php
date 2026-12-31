<?php

namespace Tests\Unit;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Support\BlindIndex;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;
use RuntimeException;

/** Keyed hashes for patient search (DC-D4). Every name and number here is synthetic. */
class BlindIndexTest extends TestCase
{
    private function index(string $key = 'unit-test-key-0123456789-abcdefghij'): BlindIndex
    {
        return new BlindIndex($key);
    }

    /** @return array<string, array{string, string}> */
    public static function nameVariants(): array
    {
        return [
            'hamza on alef' => ['أحمد', 'احمد'],
            'hamza below alef' => ['إبراهيم', 'ابراهيم'],
            'madda' => ['آمنة', 'امنه'],
            'ta marbuta' => ['فاطمة', 'فاطمه'],
            'alef maqsura' => ['مصطفى', 'مصطفي'],
            'tashkeel' => ['مُحَمَّد', 'محمد'],
            'tatweel' => ['مـــحمد', 'محمد'],
            'presentation forms' => ['ﻣﺤﻤﺪ', 'محمد'],
            'latin case' => ['SARA Test', 'sara test'],
            'whitespace' => ["  سارة \t  التجريبية  ", 'ساره التجريبيه'],
            'punctuation separates words' => ['Al-Test', 'al test'],
        ];
    }

    #[DataProvider('nameVariants')]
    public function test_name_variants_normalise_to_the_same_text(string $typed, string $expected): void
    {
        $this->assertSame($expected, BlindIndex::normaliseName($typed));
        $this->assertSame($this->index()->searchTokens($expected), $this->index()->searchTokens($typed));
    }

    public function test_name_tokens_are_each_word_and_its_prefixes_of_three_letters_or_more(): void
    {
        $index = $this->index();
        $tokens = $index->nameTokens('أحمد سالم');
        // احمد → احم, احمد; سالم → سال, سالم. Two letters are never a token on their own.
        $expected = array_merge($index->searchTokens('احم'), $index->searchTokens('احمد'), $index->searchTokens('سال'), $index->searchTokens('سالم'));
        sort($expected);
        sort($tokens);
        $this->assertSame($expected, $tokens);
        $this->assertNotContains($index->searchTokens('اح')[0], $tokens);

        // A short word is still stored whole, so it can be searched by itself.
        $this->assertContains($index->searchTokens('Li')[0], $index->nameTokens('Li Test'));
    }

    public function test_prefix_tokens_match_search_words(): void
    {
        $index = $this->index();
        $stored = $index->nameTokens('Jonathan Sample');

        foreach (['jon', 'JONA', 'jonathan', 'sam', 'sample'] as $word) {
            $this->assertContains($index->searchTokens($word)[0], $stored, $word);
        }
        foreach (['jonathans', 'nathan', 'ample'] as $word) {
            $this->assertNotContains($index->searchTokens($word)[0], $stored, $word);
        }
    }

    public function test_hashes_are_keyed_hex_and_never_contain_the_text(): void
    {
        $a = $this->index('key-a-0123456789-0123456789-0123456789');
        $b = $this->index('key-b-0123456789-0123456789-0123456789');

        $hash = $a->identifierHash(IdentifierType::NationalId, '1000000017');
        $this->assertMatchesRegularExpression('/^[0-9a-f]{64}$/', $hash);
        $this->assertNotSame($hash, $b->identifierHash(IdentifierType::NationalId, '1000000017'));
        $this->assertNotSame($hash, hash('sha256', '1000000017'));
        $this->assertNotSame($a->searchTokens('test'), $b->searchTokens('test'));
    }

    public function test_identifier_types_and_names_do_not_share_hashes(): void
    {
        $index = $this->index();

        $this->assertNotSame($index->identifierHash(IdentifierType::NationalId, '1000000017'), $index->identifierHash(IdentifierType::MedicalFileNo, '1000000017'));
        $this->assertNotSame($index->identifierHash(IdentifierType::MedicalFileNo, 'ABC'), $index->searchTokens('abc')[0]);
    }

    public function test_identifiers_are_normalised(): void
    {
        $this->assertSame('1023456789', BlindIndex::normaliseIdentifier('١٠٢٣ ٤٥٦-٧٨٩'));
        $this->assertSame('1023456789', BlindIndex::normaliseIdentifier('۱۰۲۳۴۵۶۷۸۹'));
        $this->assertSame('F20931', BlindIndex::normaliseIdentifier(' f-209 31 '));
        $this->assertSame('MRN/77', BlindIndex::normaliseIdentifier("mrn\u{2013}/77"));

        $index = $this->index();
        $this->assertSame(
            $index->identifierHash(IdentifierType::MedicalFileNo, 'F-20931'),
            $index->identifierHash(IdentifierType::MedicalFileNo, 'f 20931'),
        );
    }

    public function test_names_without_letters_have_no_tokens(): void
    {
        $this->assertSame([], $this->index()->nameTokens(' - , '));
        $this->assertSame([], BlindIndex::nameWords('ـ ـ'));
    }

    public function test_a_short_key_is_refused(): void
    {
        $this->expectException(RuntimeException::class);
        new BlindIndex('too-short');
    }

    public function test_a_base64_key_is_decoded(): void
    {
        $raw = str_repeat('k', 32);

        $this->assertSame((new BlindIndex($raw))->searchTokens('test'), (new BlindIndex('base64:'.base64_encode($raw)))->searchTokens('test'));
    }
}
