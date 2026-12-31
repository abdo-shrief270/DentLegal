<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\ConsentContentChange;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

/** docs/dental-consent-api.md §10: customising a draft consent's text through revisions. */
class CustomizationApiTest extends TestCase
{
    use CustomizationFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpCustomizationWorld();
    }

    private function url(string $suffix = ''): string
    {
        return "/api/v1/dc/consents/{$this->consentId}/customizations{$suffix}";
    }

    /** @return list<string> */
    private function events(): array
    {
        return ConsentEvent::query()->where('consent_id', $this->consentId)->orderBy('id')->pluck('event')->all();
    }

    public function test_a_customisation_stores_the_next_revision_its_changes_and_an_event(): void
    {
        $library = $this->librarySnapshot();

        $response = $this->customise([
            ['op' => 'append', 'key' => 'p1.s3', 'lang' => 'ar', 'text' => 'ويخفف الألم.', 'reason' => null],
            ['op' => 'replace', 'key' => 'p1.s1', 'lang' => 'en', 'text' => 'Tooth 36 will be treated over two visits.', 'reason' => 'تعديل الخطة'],
            ['op' => 'add_block', 'after_key' => 'p1.s4', 'body_ar' => '**ملاحظة:** يلزم صورة أشعة بعد العلاج.', 'body_en' => null],
            ['op' => 'remove_block', 'key' => 'p1.s4', 'reason' => 'لا ينطبق على هذه الحالة'],
        ])->assertCreated();

        $response->assertJsonPath('data.revision_no', 2)->assertJsonPath('data.warnings', [])
            ->assertJsonPath('data.document.revision_no', 2)->assertJsonPath('data.document.consent_id', $this->consentId);
        $blocks = $response->json('data.document.blocks');
        $this->assertSame(['p1.s1', 'p1.s2', 'p1.s3', 'x1', 'p1.s5'], array_column($blocks, 'key'));
        $this->assertSame('Tooth 36 will be treated over two visits.', $blocks[0]['body_en']);
        $this->assertSame('سيتم علاج السن 36 بعناية.', $blocks[0]['body_ar']);
        $this->assertSame("يحافظ العلاج على السن.\nويخفف الألم.", $blocks[2]['body_ar']);
        $this->assertSame(['key' => 'x1', 'group' => 'additions', 'procedure_index' => null, 'section_type' => 'additions', 'condition' => 'always',
            'dedupe_key' => null, 'edit_policy' => 'editable', 'mandatory' => false, 'review_on_change' => false,
            'body_ar' => '**ملاحظة:** يلزم صورة أشعة بعد العلاج.', 'body_en' => '',
            'source' => ['template_id' => null, 'version_id' => null, 'section_id' => null]], $blocks[3]);

        $revisions = ConsentCustomization::query()->where('consent_id', $this->consentId)->orderBy('revision_no')->get();
        $this->assertSame([[1, false, 'saved_version'], [2, true, 'advanced']], $revisions->map(fn ($r): array => [$r->revision_no, $r->is_current, $r->mode->value])->all());
        $this->assertSame($this->doctor->id, $revisions[1]->author_id);

        $rows = ConsentContentChange::query()->where('customization_id', $revisions[1]->id)->get();
        $this->assertEqualsCanonicalizing(
            ['p1.s3/ar/added', 'p1.s1/en/modified', 'x1/ar/added', 'p1.s4/ar/removed', 'p1.s4/en/removed'],
            $rows->map(fn ($r): string => "{$r->section_ref}/{$r->lang->value}/{$r->change_type->value}")->all(),
        );
        $replaced = $rows->firstWhere('section_ref', 'p1.s1');
        $this->assertSame(['Tooth 36 will be treated with care.', 'Tooth 36 will be treated over two visits.', 'تعديل الخطة', false],
            [$replaced->original_text, $replaced->new_text, $replaced->reason, $replaced->review_flag]);

        $event = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'customised')->sole();
        $this->assertSame(['base_revision_no' => 1, 'changes_count' => 5, 'mode' => 'advanced', 'review_flagged' => false, 'revision_no' => 2], collect($event->metadata)->sortKeys()->all());
        $this->assertTrue(app(ConsentEvents::class)->verify($this->consentId)->ok);

        $this->getJson("/api/v1/dc/consents/{$this->consentId}", $this->headers())->assertJsonPath('data.current_revision_no', 2);
        $this->getJson($this->url(), $this->headers())->assertOk()->assertJsonPath('data.1', [
            'revision_no' => 2, 'mode' => 'advanced', 'author' => ['id' => $this->doctor->id, 'name' => 'د. طبيب تجريبي'],
            'created_at' => $revisions[1]->created_at->toIso8601ZuluString(), 'is_current' => true, 'changes_count' => 5,
        ])->assertJsonPath('data.0.changes_count', 0)->assertJsonPath('data.0.is_current', false);

        // The library is never written to.
        $this->assertSame($library, $this->librarySnapshot());
    }

    public function test_review_on_change_blocks_are_flagged_and_listed_without_blocking(): void
    {
        $this->customise([['op' => 'append', 'key' => 'p1.s5', 'lang' => 'en', 'text' => 'Rinse gently.']])
            ->assertCreated()
            ->assertJsonPath('data.warnings.0.key', 'p1.s5')->assertJsonPath('data.warnings.0.code', 'review_on_change');

        $this->assertTrue(ConsentContentChange::query()->where('section_ref', 'p1.s5')->sole()->review_flag);
        $event = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'customised')->sole();
        $this->assertTrue($event->metadata['review_flagged']);
    }

    public function test_policy_violations_are_refused_per_change_and_nothing_is_stored(): void
    {
        $this->customise([
            ['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'نص مقبول.'],
            ['op' => 'append', 'key' => 'p1.s2', 'lang' => 'ar', 'text' => 'محاولة على قسم مقفل.'],
            ['op' => 'remove_block', 'key' => 'p1.s5', 'reason' => 'سبب'],
            ['op' => 'replace', 'key' => 'p1.s3', 'lang' => 'en', 'text' => 'Other benefits.', 'reason' => 'سبب'],
            ['op' => 'remove_block', 'key' => 'p1.s4'],
            ['op' => 'remove_block', 'key' => 'p1.s9'],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'block_locked')
            ->assertJsonPath('error.details.changes', [
                ['index' => 1, 'code' => 'block_locked', 'message' => 'هذا القسم مقفل ولا يمكن تعديله.'],
                ['index' => 2, 'code' => 'block_mandatory', 'message' => 'هذا القسم إلزامي ولا يمكن حذفه.'],
                ['index' => 3, 'code' => 'addition_only', 'message' => 'هذا القسم يقبل الإضافة في آخره فقط.'],
                ['index' => 4, 'code' => 'reason_required', 'message' => 'اكتب سبب الحذف أو الاستبدال في هذا القسم.'],
                ['index' => 5, 'code' => 'block_not_found', 'message' => 'هذا القسم غير موجود في النسخة الحالية من الإقرار.'],
            ]);

        $this->assertSame(1, ConsentCustomization::query()->where('consent_id', $this->consentId)->count());
        $this->assertSame(0, ConsentContentChange::query()->count());
        $this->assertSame(['created'], $this->events());
    }

    public function test_each_policy_through_the_api(): void
    {
        // [change, expected code or null]; each against the current revision.
        $cases = [
            [['op' => 'replace', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'نص جديد للوصف.'], null],
            [['op' => 'remove_block', 'key' => 'p1.s1'], null],
            [['op' => 'replace', 'key' => 'p1.s2', 'lang' => 'ar', 'text' => 'تغيير'], 'block_locked'],
            [['op' => 'remove_block', 'key' => 'p1.s2', 'reason' => 'سبب'], 'block_locked'],
            [['op' => 'append', 'key' => 'p1.s3', 'lang' => 'en', 'text' => 'It also helps chewing.'], null],
            [['op' => 'remove_block', 'key' => 'p1.s3', 'reason' => 'سبب'], 'block_mandatory'],
            [['op' => 'append', 'key' => 'p1.s4', 'lang' => 'ar', 'text' => 'أو ترك السن دون علاج.'], null],
            [['op' => 'replace', 'key' => 'p1.s4', 'lang' => 'ar', 'text' => 'لا بديل.'], 'reason_required'],
            [['op' => 'replace', 'key' => 'p1.s4', 'lang' => 'ar', 'text' => 'لا بديل.', 'reason' => 'حالة خاصة'], null],
            [['op' => 'remove_block', 'key' => 'p1.s4', 'reason' => 'لا ينطبق'], null],
            [['op' => 'replace', 'key' => 'p1.s5', 'lang' => 'en', 'text' => 'Avoid hot food.'], null],
            [['op' => 'add_block', 'after_key' => 'p1.s2', 'body_ar' => 'إضافة بعد قسم مقفل.'], null],
        ];
        $base = 1;
        foreach ($cases as $i => [$change, $code]) {
            $response = $this->customise([$change], $base);
            if ($code === null) {
                $response->assertCreated();
                $base = (int) $response->json('data.revision_no');
            } else {
                $response->assertStatus(422)->assertJsonPath('error.code', $code)->assertJsonPath('error.details.changes.0.index', 0);
            }
            $this->assertSame($base, ConsentCustomization::query()->where('consent_id', $this->consentId)->where('is_current', true)->sole()->revision_no, "case {$i}");
        }
        $this->assertSame(9, $base);
    }

    public function test_additional_text_mode_refuses_rewriting_template_text(): void
    {
        $this->customise([['op' => 'replace', 'key' => 'p1.s1', 'lang' => 'en', 'text' => 'Something else.']], mode: 'additional_text')
            ->assertStatus(422)->assertJsonPath('error.code', 'advanced_mode_required');
        $this->customise([
            ['op' => 'append', 'key' => 'p1.s1', 'lang' => 'en', 'text' => 'Two visits are planned.'],
            ['op' => 'add_block', 'after_key' => 'p1.s5', 'body_ar' => 'ملاحظة سريرية.', 'body_en' => 'Clinical note.'],
        ], mode: 'additional_text')->assertCreated()->assertJsonPath('data.document.blocks.5.key', 'x1');
    }

    public function test_the_doctors_text_stays_in_the_safe_subset(): void
    {
        $codes = fn (array $change): array => $this->customise([$change])->assertStatus(422)->assertJsonPath('error.code', 'validation_failed')->json('error.details.codes');

        $this->assertSame(['changes.0.text' => ['html_not_allowed']], $codes(['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'نص <b>غامق</b>']));
        $this->assertSame(['changes.0.text' => ['unclosed_bold']], $codes(['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'نص **غامق']));
        $this->assertSame(['changes.0.body_en' => ['placeholder_not_allowed']], $codes(['op' => 'add_block', 'after_key' => 'p1.s1', 'body_en' => 'Tooth {{tooth}}']));
        $this->assertSame(['changes.0.text' => ['required']], $codes(['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => '   ']));
        $this->assertSame(['changes.0.body_ar' => ['required']], $codes(['op' => 'add_block', 'after_key' => 'p1.s1', 'body_ar' => '', 'body_en' => null]));
        $this->assertSame(['changes.0.text' => ['max']], $codes(['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => str_repeat('أ', 4001)]));
        $this->assertArrayHasKey('changes.0.lang', $codes(['op' => 'append', 'key' => 'p1.s1', 'lang' => 'fr', 'text' => 'x']));
        $this->assertArrayHasKey('changes', $codes([]) + $this->customise([])->json('error.details.codes'));

        // No percentage check on the doctor's own text; bullets and bold are fine.
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => "- نسبة النجاح عالية (90%)\n- **مهم**"]])->assertCreated();
    }

    public function test_a_stale_base_revision_is_a_conflict(): void
    {
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أولًا.']])->assertCreated();

        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'ثانيًا.']], base: 1)
            ->assertStatus(409)->assertJsonPath('error.code', 'revision_conflict')->assertJsonPath('error.details.current_revision_no', 2);
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'ثالثًا.']], base: 7)
            ->assertStatus(409)->assertJsonPath('error.code', 'revision_conflict');
        $this->postJson($this->url('/reset'), ['base_revision_no' => 1], $this->headers())->assertStatus(409)->assertJsonPath('error.code', 'revision_conflict');

        $this->assertSame(2, ConsentCustomization::query()->where('consent_id', $this->consentId)->count());
        $this->assertSame(['created', 'customised'], $this->events());
    }

    public function test_exactly_one_revision_is_current_even_if_two_writers_race(): void
    {
        // Two writers from the same base: the second waits on the row lock, then sees the new current revision.
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أ.']])->assertCreated();
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'en', 'text' => 'B.']])->assertStatus(409);
        $this->assertSame(1, ConsentCustomization::query()->where('consent_id', $this->consentId)->where('is_current', true)->count());

        // The database refuses a second current revision even if the application forgot the lock.
        $this->expectException(QueryException::class);
        DB::transaction(fn () => ConsentCustomization::query()->create([
            'consent_id' => $this->consentId, 'revision_no' => 9, 'mode' => 'advanced', 'author_id' => $this->doctor->id, 'content' => [], 'is_current' => true,
        ]));
    }

    public function test_the_write_takes_a_row_lock_on_the_consent(): void
    {
        $locks = [];
        DB::listen(function ($query) use (&$locks): void {
            if (str_contains($query->sql, 'for update')) {
                $locks[] = $query->sql;
            }
        });

        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أ.']])->assertCreated();

        $this->assertNotEmpty(array_filter($locks, fn (string $sql): bool => str_contains($sql, 'from "consent_records"')));
        $this->assertNotEmpty(array_filter($locks, fn (string $sql): bool => str_contains($sql, 'from "consent_customizations"')));
    }

    public function test_only_a_draft_can_be_customised_or_reset(): void
    {
        DB::table('consent_records')->where('id', $this->consentId)->update(['status' => 'awaiting_patient_review']);

        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أ.']])
            ->assertStatus(409)->assertJsonPath('error.code', 'consent_not_draft')->assertJsonPath('error.details.status', 'awaiting_patient_review');
        $this->postJson($this->url('/reset'), [], $this->headers())->assertStatus(409)->assertJsonPath('error.code', 'consent_not_draft');

        // Reading stays possible.
        $this->getJson($this->url(), $this->headers())->assertOk();
        $this->getJson($this->url('/diff'), $this->headers())->assertOk();
        $this->assertSame(1, ConsentCustomization::query()->where('consent_id', $this->consentId)->count());
    }

    public function test_the_preview_renders_the_current_revision_and_records_its_number(): void
    {
        $this->postJson("/api/v1/dc/consents/{$this->consentId}/preview", [], $this->headers())->assertOk()->assertJsonPath('data.revision_no', 1);
        $this->customise([['op' => 'add_block', 'after_key' => 'p1.s1', 'body_ar' => 'إضافة.', 'body_en' => 'Addition.']])->assertCreated();

        $preview = $this->postJson("/api/v1/dc/consents/{$this->consentId}/preview", [], $this->headers())->assertOk();

        $preview->assertJsonPath('data.revision_no', 2)->assertJsonPath('data.blocks.1.key', 'x1')->assertJsonPath('data.blocks.1.body_en', 'Addition.');
        $previews = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'preview_opened')->orderBy('id')->get();
        $this->assertSame([1, 2], $previews->map(fn ($e): int => $e->metadata['revision_no'])->all());
        // The customisation's own document is not a preview.
        $this->assertSame(['created', 'preview_opened', 'customised', 'preview_opened'], $this->events());
    }

    public function test_reset_creates_a_new_revision_equal_to_revision_1(): void
    {
        $library = $this->librarySnapshot();
        $this->customise([['op' => 'remove_block', 'key' => 'p1.s1'], ['op' => 'add_block', 'after_key' => 'p1.s2', 'body_ar' => 'إضافة.']])->assertCreated();

        $response = $this->postJson($this->url('/reset'), ['base_revision_no' => 2], $this->headers())->assertCreated();

        $response->assertJsonPath('data.revision_no', 3)->assertJsonPath('data.warnings', []);
        $revisions = ConsentCustomization::query()->where('consent_id', $this->consentId)->orderBy('revision_no')->get();
        $this->assertCount(3, $revisions);
        $this->assertSame($revisions[0]->content, $revisions[2]->content);
        $this->assertNotSame($revisions[0]->content, $revisions[1]->content);
        $this->assertSame([false, false, true], $revisions->pluck('is_current')->all());
        $this->assertSame('saved_version', $revisions[2]->mode->value);
        $this->assertSame(['p1.s1', 'p1.s2', 'p1.s3', 'p1.s4', 'p1.s5'], array_column($response->json('data.document.blocks'), 'key'));
        $this->assertSame(['created', 'customised', 'customization_reset'], $this->events());
        $event = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'customization_reset')->sole();
        $this->assertSame(['base_revision_no' => 2, 'revision_no' => 3], collect($event->metadata)->sortKeys()->all());
        $this->getJson($this->url('/diff'), $this->headers())->assertOk()->assertJsonPath('data.blocks', []);

        // A later addition after a reset gets a new key, never x1 again.
        $this->customise([['op' => 'add_block', 'after_key' => 'p1.s2', 'body_ar' => 'إضافة أخرى.']], base: 3)->assertCreated()
            ->assertJsonPath('data.document.blocks.2.key', 'x2');
        $this->assertSame($library, $this->librarySnapshot());
    }

    public function test_the_diff_per_block_and_language(): void
    {
        $this->customise([
            ['op' => 'append', 'key' => 'p1.s3', 'lang' => 'ar', 'text' => 'ويخفف الألم.'],
            ['op' => 'replace', 'key' => 'p1.s1', 'lang' => 'en', 'text' => 'Tooth 36 will be treated over two visits.'],
            ['op' => 'add_block', 'after_key' => 'p1.s3', 'body_ar' => 'ملاحظة.', 'body_en' => 'Note.'],
            ['op' => 'remove_block', 'key' => 'p1.s4', 'reason' => 'لا ينطبق'],
        ])->assertCreated();
        $this->customise([['op' => 'replace', 'key' => 'p1.s5', 'lang' => 'ar', 'text' => 'تجنب الأكل الساخن لمدة ساعتين.']], base: 2)->assertCreated();

        $diff = $this->getJson($this->url('/diff'), $this->headers())->assertOk()->json('data');

        $this->assertSame([
            ['key' => 'p1.s1', 'lang' => 'en', 'status' => 'modified', 'ops' => [
                ['op' => 'equal', 'text' => 'Tooth 36 will be treated '],
                ['op' => 'delete', 'text' => 'with care.'],
                ['op' => 'insert', 'text' => 'over two visits.'],
            ]],
            ['key' => 'p1.s3', 'lang' => 'ar', 'status' => 'modified', 'ops' => [
                ['op' => 'equal', 'text' => 'يحافظ العلاج على السن.'],
                ['op' => 'insert', 'text' => "\nويخفف الألم."],
            ]],
            // A removed block stays where it was: right after the block it followed.
            ['key' => 'p1.s4', 'lang' => 'ar', 'status' => 'removed', 'ops' => [['op' => 'delete', 'text' => 'البديل هو الخلع.']]],
            ['key' => 'p1.s4', 'lang' => 'en', 'status' => 'removed', 'ops' => [['op' => 'delete', 'text' => 'The alternative is extraction.']]],
            ['key' => 'x1', 'lang' => 'ar', 'status' => 'added', 'ops' => [['op' => 'insert', 'text' => 'ملاحظة.']]],
            ['key' => 'x1', 'lang' => 'en', 'status' => 'added', 'ops' => [['op' => 'insert', 'text' => 'Note.']]],
            ['key' => 'p1.s5', 'lang' => 'ar', 'status' => 'modified', 'ops' => [
                ['op' => 'equal', 'text' => 'تجنب الأكل '],
                ['op' => 'insert', 'text' => 'الساخن '],
                ['op' => 'equal', 'text' => 'لمدة ساعتين.'],
            ]],
        ], $diff['blocks']);
        $this->assertSame([2, 2, 2, 2, 2, 2, 3], array_column($diff['changes'], 'revision_no'));
        $this->assertSame(['id' => $this->doctor->id, 'name' => 'د. طبيب تجريبي'], $diff['changes'][0]['author']);
        $this->assertSame(['p1.s5', 'ar', 'modified', 'تجنب الأكل لمدة ساعتين.', 'تجنب الأكل الساخن لمدة ساعتين.', true],
            [$diff['changes'][6]['key'], $diff['changes'][6]['lang'], $diff['changes'][6]['type'], $diff['changes'][6]['original_text'], $diff['changes'][6]['new_text'], $diff['changes'][6]['review_flag']]);

        // Between two chosen revisions, and backwards.
        $between = $this->getJson($this->url('/diff?from=2&to=3'), $this->headers())->assertOk()->json('data');
        $this->assertSame([['p1.s5', 'ar']], array_map(fn (array $b): array => [$b['key'], $b['lang']], $between['blocks']));
        $this->assertCount(1, $between['changes']);
        $back = $this->getJson($this->url('/diff?from=3&to=1'), $this->headers())->assertOk()->json('data');
        $this->assertSame('added', collect($back['blocks'])->firstWhere('key', 'p1.s4')['status']);
        $this->assertSame('removed', collect($back['blocks'])->firstWhere('key', 'x1')['status']);

        $this->getJson($this->url('/diff?from=9'), $this->headers())->assertStatus(422)->assertJsonPath('error.details.codes.from', ['not_found']);
        $this->getJson($this->url('/diff?to=0'), $this->headers())->assertStatus(422);
    }

    public function test_another_doctor_or_clinic_gets_404_on_every_route(): void
    {
        $colleague = User::factory()->dentist()->create();
        $this->member($this->clinicA, $colleague, MembershipRole::Doctor);
        $this->actAs($colleague);
        $this->assertSame([404, 404, 404, 404, 404], $this->reach($this->headers()));

        $other = $this->clinic($this->doctor);
        $this->actAs($this->doctor);
        $this->assertSame([404, 404, 404, 404, 404], $this->reach($this->headers($other)));

        $this->assertSame(1, ConsentCustomization::query()->where('consent_id', $this->consentId)->count());
        $this->assertSame(['created'], $this->events());
    }

    public function test_employees_need_consents_prepare(): void
    {
        foreach ([null, [StaffPermission::ConsentsView], [StaffPermission::PatientsManage, StaffPermission::ConsentsSignSession]] as $permissions) {
            $staff = User::factory()->clinicStaff()->create();
            $this->member($this->clinicA, $staff, MembershipRole::Staff);
            if ($permissions !== null) {
                $this->grant($this->clinicA, $staff, $this->doctor, $permissions);
            }
            $this->actAs($staff);
            $this->assertSame([403, 403, 403, 403, 403], $this->reach($this->headers(forDoctor: $this->doctor)));
        }

        $staff = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $staff, MembershipRole::Staff);
        $this->grant($this->clinicA, $staff, $this->doctor, [StaffPermission::ConsentsPrepare]);
        $this->actAs($staff);
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أ.']], headers: $this->headers(forDoctor: $this->doctor))->assertCreated();
        $this->getJson($this->url(), $this->headers(forDoctor: $this->doctor))->assertOk()->assertJsonPath('data.1.author.id', $staff->id);
        $event = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'customised')->sole();
        $this->assertSame(['clinic_staff', $staff->id], [$event->actor_role, $event->actor_id]);
    }

    /**
     * Status of list, customise, diff, reset and submit for the caller.
     *
     * @param  array<string, string>  $headers
     * @return list<int>
     */
    private function reach(array $headers): array
    {
        return [
            $this->getJson($this->url(), $headers)->status(),
            $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أ.']], headers: $headers)->status(),
            $this->getJson($this->url('/diff'), $headers)->status(),
            $this->postJson($this->url('/reset'), [], $headers)->status(),
            $this->postJson($this->url('/submit-for-review'), ['block_keys' => ['p1.s1']], $headers)->status(),
        ];
    }
}
