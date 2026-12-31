<?php

namespace Tests\Feature\Admin;

use App\Modules\Cases\Models\DentalCase;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\Sms\SmsGateway;
use App\Modules\Knowledge\Enums\VersionStatus;
use App\Modules\Knowledge\Jobs\IngestSourceVersion;
use App\Modules\Knowledge\Models\KnowledgeSource;
use App\Modules\Knowledge\Models\KnowledgeSourceVersion;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\Mailer\SentMessage;
use Tests\TestCase;

/** Admin API: users and invites (S7.1), knowledge-base lifecycle (S1.5). Synthetic people and public-regulation text. */
class AdminApiTest extends TestCase
{
    /** @var list<array{0: string, 1: string}> */
    private array $sms = [];

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $this->app->instance(SmsGateway::class, new class($this->sms) implements SmsGateway
        {
            /** @param list<array{0: string, 1: string}> $sent */
            public function __construct(private array &$sent) {}

            public function send(string $phoneE164, string $message): void
            {
                $this->sent[] = [$phoneE164, $message];
            }
        });
        $this->admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123']);
        $this->admin->assignRole('super_admin');
        $this->signIn($this->admin);
    }

    private function signIn(User $user): void
    {
        $user->refresh(); // a real request loads the account fresh
        $user->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->actingAs($user, 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    private function lastMailBody(): string
    {
        /** @var list<SentMessage> $messages */
        $messages = app('mailer')->getSymfonyTransport()->messages()->all();

        return (string) end($messages)?->getOriginalMessage()->getTextBody();
    }

    public function test_dentist_invites_sms_duplicates_and_list(): void
    {
        $existing = User::factory()->dentist()->create();
        DentalCase::factory()->for($existing, 'dentist')->count(2)->create();

        // No SMS provider (the log driver): the activation code comes back once, for the admin to send by hand.
        $res = $this->postJson('/api/v1/admin/dentists', ['name' => 'د. سلمى الحربي', 'phone' => '0551112233', 'specialty' => 'تقويم', 'city' => 'جدة'])
            ->assertCreated()->assertJsonPath('data.status', 'invited')->assertJsonPath('data.phone', '+966 55 *** 2233');
        $this->assertMatchesRegularExpression('/^[A-Z2-9]{4}-[A-Z2-9]{4}$/', $res->json('data.invite_code'));
        $this->assertStringContainsString($res->json('data.invite_code'), $res->json('data.invite_message'));
        $this->assertSame([], $this->sms);
        $this->assertDatabaseMissing('invitations', ['token_hash' => null, 'phone_e164' => '+966551112233']);

        // With a provider configured, the SMS carries the code.
        config(['dentlegal.sms.driver' => 'provider']);
        $sent = $this->postJson('/api/v1/admin/dentists', ['name' => 'د. ريم', 'phone' => '0551112244'])->assertCreated()->json('data.invite_code');
        $this->assertSame('+966551112244', $this->sms[0][0]);
        $this->assertStringContainsString($sent, $this->sms[0][1]);
        config(['dentlegal.sms.driver' => 'log']);

        $this->postJson('/api/v1/admin/dentists', ['name' => 'مكرر', 'phone' => '+966551112233'])->assertStatus(409)->assertJsonPath('error.code', 'already_invited');
        $this->postJson('/api/v1/admin/dentists', ['name' => 'رقم خاطئ', 'phone' => '123'])->assertUnprocessable();

        $rows = $this->getJson('/api/v1/admin/dentists')->assertOk()->json('data');
        $this->assertSame(['invited', 'invited', 'active'], array_column($rows, 'status'));
        $this->assertSame(2, $rows[2]['cases']);
        $this->assertDatabaseHas('audit_logs', ['action' => 'invitation.created']);
    }

    public function test_lawyer_invite_link_works_and_a_resend_replaces_it(): void
    {
        $this->postJson('/api/v1/admin/lawyers', ['name' => 'أ. هند القحطاني', 'email' => 'hind@dentlegal.test', 'license_no' => '44/1290', 'firm' => 'مكتب القحطاني'])->assertCreated();
        preg_match('#/invite/([A-Za-z0-9]{48})#', $this->lastMailBody(), $first);
        $id = $this->getJson('/api/v1/admin/lawyers')->assertOk()->assertJsonPath('data.0.status', 'invited')->json('data.0.id');

        $this->postJson("/api/v1/admin/users/{$id}/resend-invite")->assertStatus(429);
        $this->travel(2)->minutes();
        $this->postJson("/api/v1/admin/users/{$id}/resend-invite")->assertOk();
        preg_match('#/invite/([A-Za-z0-9]{48})#', $this->lastMailBody(), $second);
        $this->assertNotSame($first[1], $second[1]);

        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->getJson("/invitations/{$first[1]}")->assertNotFound();
        $this->postJson("/invitations/{$second[1]}/accept", ['password' => 'Correct-horse-42'])->assertCreated();
        $this->assertDatabaseHas('lawyer_profiles', ['license_no' => '44/1290', 'firm_name' => 'مكتب القحطاني']);

        $this->signIn($this->admin);
        $this->getJson('/api/v1/admin/lawyers')->assertOk()->assertJsonPath('data.0.status', 'active')->assertJsonPath('data.0.license_no', '44/1290');
    }

    public function test_deactivation_revokes_tokens_and_blocks_the_dashboard(): void
    {
        $dentist = User::factory()->dentist()->create();
        $dentist->createToken('app', ['dentist']);
        $lawyer = User::factory()->lawyer()->create();

        $this->postJson("/api/v1/admin/users/{$dentist->id}/deactivate")->assertOk()->assertJsonPath('data.status', 'disabled');
        $this->assertDatabaseCount('personal_access_tokens', 0);
        $this->postJson("/api/v1/admin/users/{$this->admin->id}/deactivate")->assertForbidden()->assertJsonPath('error.code', 'cannot_change_self');

        $this->postJson("/api/v1/admin/users/{$lawyer->id}/deactivate")->assertOk();
        $this->signIn($lawyer);
        $this->getJson('/api/v1/lawyer/reviews')->assertForbidden()->assertJsonPath('error.code', 'account_disabled');

        $this->signIn($this->admin);
        $this->postJson("/api/v1/admin/users/{$lawyer->id}/activate")->assertOk()->assertJsonPath('data.status', 'active');
    }

    public function test_upload_ingests_into_review_then_publish_and_archive(): void
    {
        Storage::fake('knowledge');
        $source = KnowledgeSource::query()->create(['code' => 'HPPL', 'title_ar' => 'نظام مزاولة المهن الصحية', 'type' => 'law']);
        Http::fake(['ai-svc.test/v1/kb/ingest' => function () {
            // ai-svc writes the chunks itself; the fake does the same so the version can be published.
            $version = KnowledgeSourceVersion::query()->latest('created_at')->firstOrFail();
            $vector = '['.implode(',', array_fill(0, 1024, round(1 / 32, 6))).']';
            DB::insert("INSERT INTO knowledge_chunks (version_id, source_id, status, chunk_key, ordinal, chunk_type, article_no, display_text, search_text, token_count, embedding)
                VALUES (?, ?, 'review', 'HPPL:1440:A1', 1, 'article', 1, 'المادة 1: نص تجريبي.', 'الماده 1 نص تجريبي', 10, ?::vector)", [$version->id, $version->source_id, $vector]);

            return Http::response(['chunk_count' => 1, 'chunks_by_type' => ['article' => 1], 'extraction_method' => 'text_layer',
                'pages' => [['page_no' => 1, 'method' => 'text_layer_repaired', 'confidence' => 1.0]], 'warnings' => ['missing_articles' => [], 'low_confidence_pages' => []], 'preview' => []]);
        }]);

        $this->postJson("/api/v1/admin/knowledge/sources/{$source->id}/versions", [
            'file' => UploadedFile::fake()->createWithContent('law.pdf', "%PDF-1.7\nsynthetic"), 'edition' => 'الإصدار الثالث 1440هـ', 'extraction_method' => 'auto',
        ])->assertStatus(202);

        $version = KnowledgeSourceVersion::query()->firstOrFail();
        $this->assertSame(VersionStatus::Review, $version->status); // the queue is sync in tests
        Http::assertSent(fn ($r) => str_ends_with($r->url(), '/v1/kb/ingest'));
        $this->getJson("/api/v1/admin/knowledge/versions/{$version->id}")->assertOk()->assertJsonPath('data.version.status', 'review')->assertJsonPath('data.version.extraction_method', 'text_layer');
        $this->getJson("/api/v1/admin/knowledge/versions/{$version->id}/chunks")->assertOk()->assertJsonPath('data.0.label', 'المادة 1');

        $this->postJson("/api/v1/admin/knowledge/versions/{$version->id}/publish")->assertOk()->assertJsonPath('data.status', 'active');
        $this->postJson("/api/v1/admin/knowledge/versions/{$version->id}/reindex")->assertStatus(409);
        $this->postJson("/api/v1/admin/knowledge/versions/{$version->id}/archive")->assertOk()->assertJsonPath('data.status', 'archived');
        $this->assertSame(0, DB::table('knowledge_chunks')->where('status', 'active')->count());

        $this->getJson('/api/v1/admin/knowledge/sources')->assertOk()->assertJsonPath('data.0.versions.0.status', 'archived');
    }

    public function test_batched_transcription_waits_for_the_batch_then_ingests(): void
    {
        Storage::fake('knowledge');
        $source = KnowledgeSource::query()->create(['code' => 'DENT', 'title_ar' => 'لائحة طب الأسنان', 'type' => 'regulation']);
        $calls = [];
        Http::fake(['ai-svc.test/v1/kb/ingest' => function ($r) use (&$calls) {
            $options = json_decode((string) collect($r->data())->firstWhere('name', 'options')['contents'], true);
            $calls[] = $options;

            return match (count($calls)) {
                1 => Http::response(['status' => 'batch_pending', 'batch_id' => 'msgbatch_1', 'pages' => 3]),
                2 => Http::response(['status' => 'batch_pending', 'batch_id' => 'msgbatch_1']),
                default => Http::response(['status' => 'ingested', 'chunk_count' => 0, 'extraction_method' => 'llm_transcription', 'warnings' => [],
                    'transcription' => ['pages' => 3, 'batched_pages' => 3, 'cost_usd' => 0.02],
                    'run' => ['run_type' => 'kb_transcribe', 'cost_usd' => 0.02, 'llm' => array_fill(0, 3, [
                        'model_requested' => 'claude-opus-5-5', 'model_served' => 'claude-opus-5-5', 'effort' => 'low', 'batch' => true,
                        'input_tokens' => 1500, 'output_tokens' => 400, 'cache_read_tokens' => 0, 'cache_write_tokens' => 0, 'cost_usd' => 0.02 / 3,
                    ])]]),
            };
        }]);

        $id = $this->postJson("/api/v1/admin/knowledge/sources/{$source->id}/versions", [
            'file' => UploadedFile::fake()->createWithContent('scan.pdf', "%PDF-1.7\nsynthetic"), 'edition' => '1445', 'extraction_method' => 'llm_transcription',
        ])->assertStatus(202)->json('data.id');

        // The queue is sync in tests, so each delayed check runs at once.
        $this->assertCount(3, $calls);
        $this->assertTrue($calls[0]['batch']);
        $this->assertNull($calls[0]['batch_id']);
        $this->assertSame('msgbatch_1', $calls[1]['batch_id']);
        $this->assertSame('msgbatch_1', $calls[2]['batch_id']);
        $version = KnowledgeSourceVersion::query()->findOrFail($id);
        $this->assertSame(VersionStatus::Review, $version->status);
        $this->assertNull($version->transcription_batch_id);
        $this->assertSame(3, $version->ingest_report['transcription']['batched_pages']);
        // Every billed page is a row in ai_runs, so «تكاليف AI» counts knowledge-base transcription too.
        $rows = DB::table('ai_runs')->where('run_type', 'kb_transcribe')->where('subject_id', $id)->get();
        $this->assertCount(3, $rows);
        $this->assertSame(1200, (int) $rows->sum('output_tokens'));
        $this->assertEqualsWithDelta(0.02, (float) $rows->sum('cost_usd'), 0.0001);
        $this->assertNull(KnowledgeSourceVersion::query()->findOrFail($id)->ingest_report['run'] ?? null);
    }

    public function test_a_batch_that_never_finishes_fails_the_version(): void
    {
        Storage::fake('knowledge');
        Queue::fake();
        $source = KnowledgeSource::query()->create(['code' => 'DENT', 'title_ar' => 'لائحة طب الأسنان', 'type' => 'regulation']);
        $id = $this->postJson("/api/v1/admin/knowledge/sources/{$source->id}/versions", [
            'file' => UploadedFile::fake()->createWithContent('scan.pdf', "%PDF-1.7\nsynthetic"), 'edition' => '1445', 'extraction_method' => 'llm_transcription',
        ])->assertStatus(202)->json('data.id');
        KnowledgeSourceVersion::query()->whereKey($id)->update(['status' => 'processing', 'transcription_batch_id' => 'msgbatch_9', 'transcription_batch_at' => now()->subHours(26)]);
        Http::fake();

        app()->call([new IngestSourceVersion($id), 'handle']);

        Http::assertNothingSent();
        $this->assertSame(VersionStatus::Failed, KnowledgeSourceVersion::query()->findOrFail($id)->status);
    }

    public function test_knowledge_cards_file_is_uploaded_as_a_new_judicial_source(): void
    {
        Storage::fake('knowledge');
        Http::fake(['ai-svc.test/v1/kb/ingest' => function () {
            $version = KnowledgeSourceVersion::query()->latest('created_at')->firstOrFail();
            $vector = '['.implode(',', array_fill(0, 1024, round(1 / 32, 6))).']';
            DB::insert("INSERT INTO knowledge_chunks (version_id, source_id, status, chunk_key, ordinal, chunk_type, display_text, search_text, token_count, embedding)
                VALUES (?, ?, 'review', 'SRC-T:1:TST-0001-p2', 1, 'card', 'نص تجريبي.', 'نص تجريبي', 10, ?::vector)", [$version->id, $version->source_id, $vector]);

            return Http::response(['chunk_count' => 1, 'chunks_by_type' => ['card' => 1], 'extraction_method' => 'cards', 'pages' => [],
                'warnings' => ['cards' => []], 'preview' => [], 'cards' => 1, 'test_questions' => 2]);
        }]);
        $cards = "\u{FEFF}---\nformat: dentlegal-cards/1\nsource_title: مصدر تجريبي\n---\n\n## TST-0001 — عنوان\n";

        $id = $this->postJson('/api/v1/admin/knowledge/sources/new/versions', [
            'file' => UploadedFile::fake()->createWithContent('cards.md', $cards), 'edition' => '2026', 'extraction_method' => 'auto',
            'new_source_title' => 'صيغ التسبيب القضائي', 'new_source_type' => 'judicial_reasoning',
        ])->assertStatus(202)->json('data.id');

        $version = KnowledgeSourceVersion::query()->findOrFail($id);
        $this->assertStringEndsWith('.md', (string) $version->file_key);
        $this->assertSame(VersionStatus::Review, $version->status);
        $this->getJson("/api/v1/admin/knowledge/versions/{$id}")->assertOk()->assertJsonPath('data.source.type', 'judicial_reasoning')
            ->assertJsonPath('data.version.extraction_method', 'cards');
        $this->getJson("/api/v1/admin/knowledge/versions/{$id}/chunks")->assertOk()->assertJsonPath('data.0.label', 'TST-0001');

        // While indexing, the progress ai-svc writes on the row is shown; it is hidden once the version leaves processing.
        $version->update(['status' => VersionStatus::Processing, 'progress' => ['stage' => 'embedding', 'done' => 32, 'total' => 105]]);
        $this->getJson("/api/v1/admin/knowledge/versions/{$id}")->assertJsonPath('data.version.progress.done', 32)->assertJsonPath('data.version.progress.stage', 'embedding');
        $version->update(['status' => VersionStatus::Review]);
        $this->getJson("/api/v1/admin/knowledge/versions/{$id}")->assertJsonPath('data.version.progress', null);
        $this->postJson("/api/v1/admin/knowledge/versions/{$id}/publish")->assertOk()->assertJsonPath('data.status', 'active');

        $this->postJson('/api/v1/admin/knowledge/sources/new/versions', [
            'file' => UploadedFile::fake()->createWithContent('notes.md', "# notes\n"), 'edition' => '2027', 'extraction_method' => 'auto', 'new_source_title' => 'ملاحظات',
        ])->assertStatus(415);
    }

    public function test_unpublished_versions_can_be_deleted_and_published_ones_cannot(): void
    {
        Storage::fake('knowledge');
        Http::fake(['ai-svc.test/v1/kb/ingest' => Http::response(['error' => ['code' => 'no_content', 'message' => 'no text', 'retryable' => false]], 422)]);
        $upload = fn (string $edition, ?string $source = null) => $this->postJson('/api/v1/admin/knowledge/sources/'.($source ?? 'new').'/versions', [
            'file' => UploadedFile::fake()->createWithContent('guide.pdf', "%PDF-1.4\nsynthetic"), 'edition' => $edition, 'extraction_method' => 'auto',
            ...($source ? [] : ['new_source_title' => 'دليل تجريبي']),
        ])->assertStatus(202)->json('data');

        $first = $upload('2026');
        $second = $upload('2027', $first['source_id']);
        $key = (string) KnowledgeSourceVersion::query()->findOrFail($first['id'])->file_key;
        Storage::disk('knowledge')->assertExists($key);

        // One of two failed versions: the version and its file go, the source stays.
        $this->deleteJson("/api/v1/admin/knowledge/versions/{$first['id']}")->assertNoContent();
        $this->assertNull(KnowledgeSourceVersion::query()->find($first['id']));
        Storage::disk('knowledge')->assertMissing($key);
        $this->assertTrue(KnowledgeSource::query()->whereKey($first['source_id'])->exists());

        // The last version: the now-empty source goes with it.
        $this->deleteJson("/api/v1/admin/knowledge/versions/{$second['id']}")->assertNoContent();
        $this->assertFalse(KnowledgeSource::query()->whereKey($first['source_id'])->exists());

        $published = KnowledgeSourceVersion::query()->findOrFail($upload('2028')['id']);
        $published->update(['status' => VersionStatus::Archived, 'published_at' => now()]);
        $this->deleteJson("/api/v1/admin/knowledge/versions/{$published->id}")->assertStatus(409);
        $this->assertDatabaseHas('audit_logs', ['action' => 'knowledge.version_deleted']);
    }

    public function test_new_source_failed_ingestion_and_reindex(): void
    {
        Storage::fake('knowledge');
        $fail = true;
        Http::fake(['ai-svc.test/v1/kb/ingest' => function () use (&$fail) {
            return $fail ? Http::response(['error' => ['code' => 'no_content', 'message' => 'no text', 'retryable' => false]], 422)
                : Http::response(['chunk_count' => 0, 'extraction_method' => 'ocr', 'warnings' => []]);
        }]);

        $this->postJson('/api/v1/admin/knowledge/sources/new/versions', ['file' => UploadedFile::fake()->createWithContent('x.png', 'not a pdf'), 'edition' => '2026', 'extraction_method' => 'auto', 'new_source_title' => 'دليل'])
            ->assertStatus(415);
        $id = $this->postJson('/api/v1/admin/knowledge/sources/new/versions', [
            'file' => UploadedFile::fake()->createWithContent('guide.pdf', "%PDF-1.4\nsynthetic"), 'edition' => '2026', 'extraction_method' => 'ocr',
            'new_source_title' => 'دليل ممارسة طب الأسنان', 'new_source_type' => 'guideline',
        ])->assertStatus(202)->json('data.id');

        $this->getJson("/api/v1/admin/knowledge/versions/{$id}")->assertJsonPath('data.version.status', 'failed')->assertJsonPath('data.source.type', 'guideline')
            ->assertJsonPath('data.version.error', 'no_content: no text');
        $this->assertStringStartsWith('no_content', (string) KnowledgeSourceVersion::query()->findOrFail($id)->error);

        $fail = false;
        $this->postJson("/api/v1/admin/knowledge/versions/{$id}/reindex", ['extraction_method' => 'llm_transcription'])->assertStatus(202);
        $this->assertSame(VersionStatus::Review, KnowledgeSourceVersion::query()->findOrFail($id)->status);
        Http::assertSent(fn ($r) => str_ends_with($r->url(), '/v1/kb/ingest') && str_contains((string) $r->body(), 'llm_transcription'));
    }

    public function test_only_admins(): void
    {
        $this->signIn(User::factory()->lawyer()->create());

        $this->getJson('/api/v1/admin/dentists')->assertForbidden();
        $this->getJson('/api/v1/admin/knowledge/sources')->assertForbidden();
    }
}
