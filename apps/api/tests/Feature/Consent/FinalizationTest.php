<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Entitlement\EntitlementResult;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Finalization\ConsentFileStore;
use App\Modules\Consent\Finalization\FinalSnapshot;
use App\Modules\Consent\Finalization\VerificationCode;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSnapshot;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Records\DocumentHash;
use App\Modules\Documents\DocumentVault;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

/** docs/dental-consent-api.md §12.1: finalisation, the frozen document, the stored files and their verification. */
class FinalizationTest extends TestCase
{
    use FinalizationFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->setUpConsentWorld();
        $this->fakeDocgen();
    }

    private function record(string $id): ConsentRecord
    {
        return ConsentRecord::query()->findOrFail($id);
    }

    private function vaultRead(ConsentFile $file): string
    {
        return app(DocumentVault::class)->read($file->id, $file->storage_key, $file->wrapped_key);
    }

    public function test_finalising_signs_the_record_stores_the_evidence_and_then_deletes_the_signature(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $signature = $this->signatureOf($id);
        $this->assertNotNull($signature);

        $response = $this->finalize($id, $hash)->assertOk()
            ->assertJsonPath('data.status', 'signed')
            ->assertJsonPath('data.finalized_by', ['id' => $this->doctor->id, 'name' => 'د. طبيب تجريبي'])
            ->assertJsonPath('data.clinic.timezone', 'Asia/Riyadh')
            ->assertJsonPath('data.withdrawn_at', null)
            ->assertJsonPath('data.superseded_by_id', null)
            ->assertJsonPath('data.children', []);
        $this->assertMatchesRegularExpression(VerificationCode::PATTERN, (string) $response->json('data.verification_code'));
        $this->assertNotNull($response->json('data.signed_at'));

        $record = $this->record($id);
        $this->assertSame($this->doctor->id, $record->finalized_by);
        $pdf = ConsentFile::query()->findOrFail($record->pdf_file_id);
        $this->assertSame(ConsentFileKind::FinalPdf, $pdf->kind);
        $this->assertSame($record->pdf_sha256, $pdf->sha256);
        $this->assertSame($response->json('data.pdf_sha256'), $pdf->sha256);
        $this->assertStringStartsWith('%PDF-1.7', $this->vaultRead($pdf));
        $this->assertSame($pdf->sha256, hash('sha256', $this->vaultRead($pdf)));
        $this->assertNotSame($this->vaultRead($pdf), Storage::disk('documents')->get($pdf->storage_key), 'The PDF is stored encrypted.');

        // Snapshot and JSON export.
        $snapshot = ConsentSnapshot::query()->findOrFail($id);
        $this->assertSame($hash, $snapshot->content['document_sha256']);
        $this->assertSame($record->verification_code, $snapshot->content['verification_code']);
        $this->assertSame(['id' => $this->doctor->id, 'name' => 'د. طبيب تجريبي', 'licence_no' => 'TEST-LIC-0001'], $snapshot->doctor);
        $this->assertSame('Asia/Riyadh', $snapshot->clinic['timezone']);
        $this->assertCount(3, $snapshot->template_versions, 'Two procedure templates and the LA module.');
        $this->assertSame($hash, DocumentHash::of(FinalSnapshot::storedDocument($snapshot->content)));
        $raw = (string) DB::table('consent_snapshots')->where('consent_id', $id)->value('content');
        foreach (['مريض تجريبي للإقرار', '1000000017', 'F-7781'] as $value) {
            $this->assertStringNotContainsString($value, $raw, 'Patient values in the snapshot are encrypted.');
        }
        $json = ConsentFile::query()->findOrFail($snapshot->json_file_id);
        $this->assertSame(ConsentFileKind::JsonExport, $json->kind);
        $export = json_decode($this->vaultRead($json), true);
        $this->assertSame($hash, $export['document_sha256']);
        $this->assertSame($pdf->sha256, $export['files']['final_pdf']['sha256']);
        $this->assertSame($record->verification_code, $export['consent']['verification_code']);

        // The PDF was rendered from this document, with the signature embedded and the archival variant asked for.
        $png = null;
        Http::assertSent(function (HttpRequest $r) use (&$png): bool {
            $png = $r['html'];

            return $r->url() === 'http://docgen.test/pdf/render' && $r['pdf_variant'] === 'pdf/a-3b' && $r['base_url'] === null;
        });
        $this->assertStringContainsString('data:image/png;base64,', (string) $png);
        $this->assertStringContainsString('مريض تجريبي للإقرار', (string) $png);
        $this->assertStringContainsString((string) $record->verification_code, (string) $png);

        // Events, then the temporary signature is gone: row, blob and link.
        $this->assertSame(['created', 'preview_opened', 'presented', 'review_completed', 'signature_captured', 'consent_confirmed',
            'finalised', 'pdf_generated', 'signature_image_deleted'], $this->eventsOf($id));
        $this->assertNull($this->signatureOf($id));
        Storage::disk('documents')->assertMissing($signature->storage_key);
        $this->assertNull($this->partyOf($id)?->signature_file_id);
        $this->assertNotNull($this->partyOf($id)?->signature_sha256, 'The hash stays.');
        $generated = ConsentEvent::query()->where('consent_id', $id)->where('event', 'pdf_generated')->firstOrFail();
        $this->assertSame($pdf->sha256, $generated->metadata['sha256']);
        $this->assertTrue(app(ConsentEvents::class)->verify($id)->ok);
        $this->assertSame(['final_pdf', 'json_export'], $this->fileKinds($id));
    }

    public function test_the_logo_is_copied_into_the_evidence_as_it_was(): void
    {
        $logo = $this->image(800, 240);
        $this->post("/api/v1/dc/clinics/{$this->clinicA->id}/branding/logo", ['file' => UploadedFile::fake()->createWithContent('logo.png', $logo), 'activate' => 1], ['Accept' => 'application/json'])->assertCreated();
        $id = $this->finalizedConsent();

        $snapshot = ConsentSnapshot::query()->findOrFail($id);
        $copy = ConsentFile::query()->findOrFail($snapshot->logo_file_id);
        $this->assertSame(ConsentFileKind::LogoSnapshot, $copy->kind);
        $this->assertSame($id, $copy->consent_id);
        $original = ConsentFile::query()->where('kind', 'logo')->firstOrFail();
        $this->assertSame($original->sha256, $copy->sha256);
        $this->assertNotSame($original->id, $copy->id);

        // The signed document links the copy, not the clinic's current logo.
        $url = $this->getJson("/api/v1/dc/consents/{$id}/document", $this->headers())->assertOk()->json('data.header.clinic.logo.url');
        $this->assertStringContainsString("/consent-files/{$copy->id}/file", (string) $url);
    }

    public function test_every_precondition_is_checked_and_nothing_changes_on_failure(): void
    {
        // Not awaiting the doctor.
        $draft = $this->previewedConsent();
        $this->finalize($draft, str_repeat('a', 64))->assertStatus(409)->assertJsonPath('error.code', 'invalid_transition')
            ->assertJsonPath('error.details', ['from' => 'draft', 'to' => 'signed']);

        [$id, $hash] = $this->confirmedConsent();
        $this->finalize($id, $hash, 2)->assertStatus(409)->assertJsonPath('error.code', 'revision_conflict')->assertJsonPath('error.details.current_revision_no', 1);
        $this->finalize($id, str_repeat('b', 64))->assertStatus(409)->assertJsonPath('error.code', 'document_changed');
        $this->finalize($id, 'not-a-hash')->assertStatus(422)->assertJsonPath('error.details.codes.document_sha256', ['invalid_format']);

        // The patient's details changed after the confirmation: the document the patient saw no longer exists.
        $patient = Patient::query()->findOrFail($this->patientId);
        $patient->forceFill(['full_name' => 'اسم آخر تجريبي'])->save();
        $this->finalize($id, $hash)->assertStatus(409)->assertJsonPath('error.code', 'document_changed');
        $patient->forceFill(['full_name' => 'مريض تجريبي للإقرار'])->save();

        // No stored signature any more.
        $party = $this->partyOf($id);
        $file = $this->signatureOf($id);
        DB::table('consent_signatories')->where('id', $party->id)->update(['signature_file_id' => null]);
        $this->finalize($id, $hash)->assertStatus(409)->assertJsonPath('error.code', 'signature_required');
        DB::table('consent_signatories')->where('id', $party->id)->update(['signature_file_id' => $file->id]);

        // The confirmed revision was never previewed (a revision 2 made current without a preview).
        DB::table('consent_customizations')->where('consent_id', $id)->update(['is_current' => false]);
        DB::table('consent_customizations')->insert([
            'id' => (string) Str::uuid7(), 'consent_id' => $id, 'revision_no' => 2, 'mode' => 'saved_version', 'author_id' => $this->doctor->id,
            'content' => DB::table('consent_customizations')->where('consent_id', $id)->where('revision_no', 1)->value('content'),
            'is_current' => true, 'created_at' => now(),
        ]);
        DB::table('consent_signatories')->where('id', $party->id)->update(['confirmed_revision_no' => 2]);
        $this->finalize($id, $hash, 2)->assertStatus(409)->assertJsonPath('error.code', 'preview_required');

        $this->assertSame('awaiting_doctor_finalization', $this->record($id)->status->value);
        $this->assertNotNull($this->signatureOf($id));
        $this->assertSame(0, $this->renders, 'docgen is not called before every check passed.');
        $this->assertNotContains('finalised', $this->eventsOf($id));
    }

    public function test_entitlement_is_required(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $this->app->instance(ConsentEntitlement::class, new class implements ConsentEntitlement
        {
            public function allows(User $doctor): EntitlementResult
            {
                return EntitlementResult::deny('subscription_inactive');
            }
        });
        $this->finalize($id, $hash)->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->assertSame('awaiting_doctor_finalization', $this->record($id)->status->value);
        // Reading stays available.
        $this->getJson("/api/v1/dc/consents/{$id}/document", $this->headers())->assertOk();
    }

    public function test_a_planned_ga_record_must_be_signed_first(): void
    {
        $this->templateWith(TemplateKind::Ga, [[SectionType::Risks, SectionCondition::Always, null, 'ga risk']]);
        [$id, $hash] = $this->confirmedConsent(['ga_planned' => true]);
        $gaId = (string) $this->record($id)->children()->where('kind', 'ga')->value('id');

        $this->finalize($id, $hash)->assertStatus(409)->assertJsonPath('error.code', 'ga_not_signed')->assertJsonPath('error.details.ga_consent_id', $gaId);
        $this->assertSame('awaiting_doctor_finalization', $this->record($id)->status->value);

        $gaHash = $this->signExisting($gaId);
        $this->finalize($gaId, $gaHash)->assertOk()->assertJsonPath('data.status', 'signed')->assertJsonPath('data.parent_id', $id);
        $this->finalize($id, $hash)->assertOk()->assertJsonPath('data.status', 'signed')
            ->assertJsonPath('data.children', [['id' => $gaId, 'number' => $this->record($gaId)->number, 'kind' => 'ga', 'status' => 'signed']]);
    }

    public function test_an_idempotency_key_makes_a_repeat_return_the_signed_record(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $first = $this->finalize($id, $hash, 1, ['Idempotency-Key' => 'finalize-test-key-1'])->assertOk();
        $again = $this->finalize($id, $hash, 1, ['Idempotency-Key' => 'finalize-test-key-1'])->assertOk();
        $this->assertSame($first->json('data.verification_code'), $again->json('data.verification_code'));
        $this->assertSame(1, $this->renders);
        $this->assertSame(1, collect($this->eventsOf($id))->filter(fn ($e) => $e === 'finalised')->count());

        // Another key, or none: the record is already signed.
        $this->finalize($id, $hash, 1, ['Idempotency-Key' => 'another-key'])->assertStatus(409)->assertJsonPath('error.code', 'invalid_transition');
        $this->finalize($id, $hash)->assertStatus(409)->assertJsonPath('error.code', 'invalid_transition');
        $this->assertSame(1, $this->renders);
    }

    public function test_a_docgen_failure_keeps_the_status_and_the_signature_and_can_be_retried(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $signature = $this->signatureOf($id);

        $this->docgenAnswer = fn () => Http::response(['error' => ['code' => 'render_failed']], 500);
        $this->finalize($id, $hash)->assertStatus(502)->assertJsonPath('error.code', 'pdf_failed');
        $this->docgenAnswer = fn () => throw new ConnectionException('down');
        $this->finalize($id, $hash)->assertStatus(502)->assertJsonPath('error.code', 'pdf_failed');
        $this->docgenAnswer = fn () => Http::response('<html>not a pdf</html>', 200);
        $this->finalize($id, $hash)->assertStatus(502)->assertJsonPath('error.code', 'pdf_failed');

        $record = $this->record($id);
        $this->assertSame('awaiting_doctor_finalization', $record->status->value);
        $this->assertNull($record->signed_at);
        $this->assertNull($record->pdf_file_id);
        $this->assertSame($signature->id, $this->signatureOf($id)?->id);
        Storage::disk('documents')->assertExists($signature->storage_key);
        $this->assertSame(['signature'], $this->fileKinds($id));
        $this->assertNull(ConsentSnapshot::query()->find($id));

        $this->docgenAnswer = null;
        $this->finalize($id, $hash)->assertOk()->assertJsonPath('data.status', 'signed');
    }

    public function test_a_pdf_that_does_not_read_back_identically_fails_and_leaves_orphans_for_the_prune(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $this->app->instance(ConsentFileStore::class, new class(app(DocumentVault::class)) extends ConsentFileStore
        {
            public function read(ConsentFile $file): string
            {
                $bytes = parent::read($file);

                return $file->kind === ConsentFileKind::FinalPdf ? $bytes.' altered' : $bytes;
            }
        });

        $this->finalize($id, $hash)->assertStatus(500)->assertJsonPath('error.code', 'finalize_failed');
        $this->assertSame('awaiting_doctor_finalization', $this->record($id)->status->value);
        $this->assertNotNull($this->signatureOf($id));
        $orphan = ConsentFile::query()->where('consent_id', $id)->where('kind', 'final_pdf')->firstOrFail();
        Storage::disk('documents')->assertExists($orphan->storage_key);

        // A recent file is left alone (a finalisation may still be running); an old one goes, row and blob.
        $this->artisan('dc:files:prune-orphans')->assertSuccessful();
        $this->assertNotNull(ConsentFile::query()->find($orphan->id));
        $this->travel(2)->hours();
        $this->artisan('dc:files:prune-orphans')->assertSuccessful();
        $this->assertNull(ConsentFile::query()->find($orphan->id));
        Storage::disk('documents')->assertMissing($orphan->storage_key);
        $this->assertNotNull($this->signatureOf($id), 'The prune never touches a record that is not signed.');

        // The retry succeeds; the prune leaves referenced files alone, and the database refuses to delete them.
        $this->app->forgetInstance(ConsentFileStore::class);
        $this->finalize($id, $hash)->assertOk();
        $this->travel(2)->hours();
        $this->artisan('dc:files:prune-orphans')->assertSuccessful();
        $this->assertSame(['final_pdf', 'json_export'], $this->fileKinds($id));
        $pdfId = $this->record($id)->pdf_file_id;
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('id', $pdfId)->delete(), 'insert-only');
        $jsonId = ConsentSnapshot::query()->findOrFail($id)->json_file_id;
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('id', $jsonId)->delete(), 'insert-only');
    }

    public function test_the_signature_is_deleted_only_after_the_second_transaction_commits(): void
    {
        // A withdrawal whose parent is no longer signed: Transaction 2 fails on the parent and rolls back entirely.
        $parentId = $this->finalizedConsent();
        $withdrawal = $this->linkedRecord($parentId, ['kind' => 'withdrawal', 'parent_id' => $parentId]);
        $hash = $this->signExisting($withdrawal);
        DB::table('consent_records')->where('id', $parentId)->update(['status' => 'withdrawn', 'withdrawn_at' => now()]);

        $this->finalize($withdrawal, $hash)->assertStatus(409)->assertJsonPath('error.code', 'invalid_transition');
        $this->assertSame('awaiting_doctor_finalization', $this->record($withdrawal)->status->value);
        $this->assertNotNull($this->signatureOf($withdrawal));
        $this->assertNull(ConsentSnapshot::query()->find($withdrawal));
        $this->assertNotContains('finalised', $this->eventsOf($withdrawal));
        $this->assertNotContains('signature_image_deleted', $this->eventsOf($withdrawal));
    }

    public function test_finalising_a_withdrawal_withdraws_its_parent(): void
    {
        $parentId = $this->finalizedConsent();
        $withdrawal = $this->linkedRecord($parentId, ['kind' => 'withdrawal', 'parent_id' => $parentId]);
        $hash = $this->signExisting($withdrawal);

        $this->finalize($withdrawal, $hash)->assertOk()->assertJsonPath('data.status', 'signed')->assertJsonPath('data.kind', 'withdrawal');

        $parent = $this->record($parentId);
        $this->assertSame('withdrawn', $parent->status->value);
        $this->assertNotNull($parent->withdrawn_at);
        $this->assertSame('withdrawn', collect($this->eventsOf($parentId))->last());
        $event = ConsentEvent::query()->where('consent_id', $parentId)->where('event', 'withdrawn')->firstOrFail();
        $this->assertSame($withdrawal, $event->metadata['by_consent_id']);
        $this->assertTrue(app(ConsentEvents::class)->verify($parentId)->ok);
        $this->getJson("/api/v1/dc/consents/{$parentId}", $this->headers())->assertOk()
            ->assertJsonPath('data.status', 'withdrawn')
            ->assertJsonPath('data.children.0.id', $withdrawal)
            ->assertJsonPath('data.children.0.kind', 'withdrawal');
        // A withdrawn record is still signed evidence.
        $this->getJson("/api/v1/dc/consents/{$parentId}/verification", $this->headers())->assertOk()->assertJsonPath('data.matches', true);
    }

    public function test_finalising_a_correction_supersedes_the_record_it_corrects_and_an_addendum_changes_nothing(): void
    {
        $parentId = $this->finalizedConsent();
        $addendum = $this->linkedRecord($parentId, ['kind' => 'addendum', 'parent_id' => $parentId]);
        $this->finalize($addendum, $this->signExisting($addendum))->assertOk();
        $this->assertSame('signed', $this->record($parentId)->status->value);

        $correction = $this->createConsent()->assertCreated()->json('data.id');
        DB::table('consent_records')->where('id', $correction)->update(['supersedes_id' => $parentId]);
        $this->finalize($correction, $this->signExisting($correction))->assertOk();

        $parent = $this->record($parentId);
        $this->assertSame('superseded', $parent->status->value);
        $this->assertNotNull($parent->superseded_at);
        $this->assertSame('superseded', collect($this->eventsOf($parentId))->last());
        $this->getJson("/api/v1/dc/consents/{$parentId}", $this->headers())->assertOk()
            ->assertJsonPath('data.status', 'superseded')
            ->assertJsonPath('data.superseded_by_id', $correction)
            ->assertJsonPath('data.superseded_at', $parent->superseded_at->toIso8601ZuluString());
        $this->getJson("/api/v1/dc/consents/{$correction}", $this->headers())->assertOk()
            ->assertJsonPath('data.supersedes_id', $parentId)->assertJsonPath('data.superseded_by_id', null);
    }

    public function test_the_document_before_and_after_signing(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $before = count($this->eventsOf($id));
        $this->getJson("/api/v1/dc/consents/{$id}/document", $this->headers())->assertOk()
            ->assertJsonPath('data.consent_id', $id)->assertJsonPath('data.revision_no', 1)->assertJsonPath('data.signed', null);
        $this->assertCount($before, $this->eventsOf($id), 'Reading before signing records nothing, not even a preview.');

        $this->finalize($id, $hash)->assertOk();
        $record = $this->record($id);
        // The patient's record changes later: the signed document does not.
        Patient::query()->findOrFail($this->patientId)->forceFill(['full_name' => 'اسم لاحق تجريبي'])->save();

        $doc = $this->getJson("/api/v1/dc/consents/{$id}/document", $this->headers())->assertOk()
            ->assertJsonPath('data.header.patient.full_name', 'مريض تجريبي للإقرار')
            ->assertJsonPath('data.signed.verification_code', $record->verification_code)
            ->assertJsonPath('data.signed.pdf_sha256', $record->pdf_sha256)
            ->assertJsonPath('data.signed.signed_at', $record->signed_at->toIso8601ZuluString());
        $body = json_decode((string) $doc->getContent(), false)->data;
        unset($body->signed);
        $this->assertSame($hash, DocumentHash::of($body), 'The signed document is the one the patient confirmed.');
        $this->assertSame('document_retrieved', collect($this->eventsOf($id))->last());
    }

    public function test_files_are_issued_as_links_bound_to_the_caller_and_audited(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $this->getJson("/api/v1/dc/consents/{$id}/files", $this->headers())->assertOk()->assertJsonPath('data', []);

        // A kept examination sheet linked to the record shows before and after signing.
        $sheetId = (string) Str::uuid7();
        $stored = app(DocumentVault::class)->store($sheetId, 'synthetic-jpeg-bytes', 'consent');
        DB::table('consent_files')->insert(['id' => $sheetId, 'consent_id' => null, 'clinic_id' => $this->clinicA->id, 'kind' => 'exam_sheet',
            'patient_id' => $this->patientId, 'mime' => 'image/jpeg', 'size_bytes' => 20, 'sha256' => hash('sha256', 'synthetic-jpeg-bytes'),
            'created_by' => $this->doctor->id, 'created_at' => now(), ...$stored]);
        DB::table('consent_records')->where('id', $id)->update(['exam_sheet_file_id' => $sheetId]);
        $this->getJson("/api/v1/dc/consents/{$id}/files", $this->headers())->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.kind', 'exam_sheet');

        $this->finalize($id, $hash)->assertOk();
        $eventsBefore = count($this->eventsOf($id));
        $files = $this->getJson("/api/v1/dc/consents/{$id}/files", $this->headers())->assertOk()->json('data');
        $this->assertSame(['final_pdf', 'json_export', 'exam_sheet'], array_column($files, 'kind'));
        $this->assertSame(['pdf_downloaded', 'document_retrieved', 'document_retrieved'], array_slice($this->eventsOf($id), $eventsBefore));
        $this->assertSame(4, AuditLog::query()->where('action', 'dc.consent_file.link_issued')->where('actor_id', $this->doctor->id)->count());

        $pdf = $files[0];
        $this->assertSame($this->record($id)->pdf_sha256, $pdf['sha256']);
        $download = $this->get($pdf['url'])->assertOk()->assertHeader('Content-Type', 'application/pdf');
        $this->assertSame($pdf['sha256'], hash('sha256', (string) $download->getContent()));
        $this->assertStringContainsString('attachment', (string) $download->headers->get('Content-Disposition'));
        $this->assertSame(1, AuditLog::query()->where('action', 'dc.consent_file.viewed')->count());
        $this->assertStringContainsString('u='.$this->doctor->id, $pdf['url']);
        // The link is signed: a changed viewer or file id is refused.
        $this->get(str_replace('u='.$this->doctor->id, 'u='.Str::uuid7(), $pdf['url']))->assertForbidden();
        $this->get($files[2]['url'])->assertOk()->assertHeader('Content-Type', 'image/jpeg');
        $this->travel(6)->minutes();
        $this->get($pdf['url'])->assertForbidden();
    }

    public function test_verification_matches_and_detects_a_changed_file(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $this->getJson("/api/v1/dc/consents/{$id}/verification", $this->headers())->assertStatus(409)->assertJsonPath('error.code', 'consent_not_signed');

        $this->finalize($id, $hash)->assertOk();
        $record = $this->record($id);
        $this->getJson("/api/v1/dc/consents/{$id}/verification", $this->headers())->assertOk()->assertJson(['data' => [
            'number' => $record->number, 'verification_code' => $record->verification_code, 'signed_at' => $record->signed_at->toIso8601ZuluString(),
            'stored_sha256' => $record->pdf_sha256, 'computed_sha256' => $record->pdf_sha256, 'matches' => true, 'chain_ok' => true,
        ]]);

        // Different bytes that still decrypt (a file store that lies) are caught by the hash ...
        $this->app->instance(ConsentFileStore::class, new class(app(DocumentVault::class)) extends ConsentFileStore
        {
            public function read(ConsentFile $file): string
            {
                return "%PDF-1.7\n% another document";
            }
        });
        $this->getJson("/api/v1/dc/consents/{$id}/verification", $this->headers())->assertOk()
            ->assertJsonPath('data.matches', false)->assertJsonPath('data.computed_sha256', hash('sha256', "%PDF-1.7\n% another document"));
        $this->app->forgetInstance(ConsentFileStore::class);

        // ... and a blob changed on the disk no longer decrypts at all.
        Storage::disk('documents')->put(ConsentFile::query()->findOrFail($record->pdf_file_id)->storage_key, random_bytes(200));
        $this->getJson("/api/v1/dc/consents/{$id}/verification", $this->headers())->assertOk()
            ->assertJsonPath('data.matches', false)->assertJsonPath('data.computed_sha256', null)->assertJsonPath('data.chain_ok', true);
    }

    public function test_cancel_session_returns_to_draft_and_discards_the_signature(): void
    {
        [$id] = $this->signedSession();
        $signature = $this->signatureOf($id);

        $this->postJson("/api/v1/dc/consents/{$id}/cancel-session", [], $this->headers())->assertOk()
            ->assertJsonPath('data.status', 'draft')->assertJsonPath('data.signatory', null);
        $this->assertSame('draft', $this->record($id)->status->value);
        $this->assertNull($this->partyOf($id));
        $this->assertNull($this->signatureOf($id));
        Storage::disk('documents')->assertMissing($signature->storage_key);
        $cancelled = ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->firstOrFail();
        $this->assertSame('session_cancelled', $cancelled->event);
        $this->assertSame(['from_status' => 'awaiting_signature', 'revision_no' => 1, 'signature_deleted' => true], collect($cancelled->metadata)->sortKeys()->all());

        // From draft again, and the session can start afresh; from review too.
        $this->postJson("/api/v1/dc/consents/{$id}/cancel-session", [], $this->headers())->assertStatus(409)->assertJsonPath('error.code', 'invalid_transition');
        $this->present($id)->assertOk();
        $this->postJson("/api/v1/dc/consents/{$id}/cancel-session", [], $this->headers())->assertOk()->assertJsonPath('data.status', 'draft');

        // Once the patient confirmed, only send-back (the doctor) leaves.
        [$confirmed] = $this->confirmedConsent();
        $this->postJson("/api/v1/dc/consents/{$confirmed}/cancel-session", [], $this->headers())->assertStatus(409)
            ->assertJsonPath('error.details', ['from' => 'awaiting_doctor_finalization', 'to' => 'draft']);
        // And send-back still needs awaiting_doctor_finalization.
        [$signing] = $this->signedSession();
        $this->postJson("/api/v1/dc/consents/{$signing}/send-back", [], $this->headers())->assertStatus(409)->assertJsonPath('error.code', 'invalid_transition');
    }

    public function test_who_may_finalise_read_download_verify_and_cancel(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $asStaff = ['X-Doctor-Id' => $this->doctor->id];
        $everything = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $everything, MembershipRole::Staff);
        $this->grant($this->clinicA, $everything, $this->doctor, StaffPermission::cases());
        $ungranted = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $ungranted, MembershipRole::Staff);
        $this->grant($this->clinicA, $ungranted, $this->doctor, [StaffPermission::PatientsManage]);

        // An employee never finalises, whatever the grant.
        $this->actAs($everything);
        $this->finalize($id, $hash, 1, $asStaff)->assertForbidden()->assertJsonPath('error.code', 'doctor_required');
        $this->actAs($ungranted);
        $this->finalize($id, $hash, 1, $asStaff)->assertForbidden()->assertJsonPath('error.code', 'doctor_required');
        foreach (['document', 'files', 'verification'] as $route) {
            $this->getJson("/api/v1/dc/consents/{$id}/{$route}", $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        }
        $this->postJson("/api/v1/dc/consents/{$id}/cancel-session", [], $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'grant_required');

        // Another doctor of the same clinic, and the same doctor in another clinic, don't see it.
        $other = User::factory()->dentist()->create();
        $this->member($this->clinicA, $other, MembershipRole::Doctor);
        $this->actAs($other);
        $this->finalize($id, $hash)->assertNotFound();
        foreach (['document', 'files', 'verification'] as $route) {
            $this->getJson("/api/v1/dc/consents/{$id}/{$route}", $this->headers())->assertNotFound();
        }
        $this->postJson("/api/v1/dc/consents/{$id}/cancel-session", [], $this->headers())->assertNotFound();
        $this->actAs($this->doctor);
        $otherClinic = $this->clinic($this->doctor);
        $this->finalize($id, $hash, 1, $this->headers($otherClinic))->assertNotFound();
        $this->getJson("/api/v1/dc/consents/{$id}/document", $this->headers($otherClinic))->assertNotFound();
        $this->assertSame(0, $this->renders);

        // The doctor finalises; a granted employee reads, downloads and verifies.
        $this->finalize($id, $hash)->assertOk();
        $this->actAs($everything);
        $this->getJson("/api/v1/dc/consents/{$id}/document", $asStaff + $this->headers())->assertOk();
        $this->getJson("/api/v1/dc/consents/{$id}/files", $asStaff + $this->headers())->assertOk()->assertJsonCount(2, 'data');
        $this->getJson("/api/v1/dc/consents/{$id}/verification", $asStaff + $this->headers())->assertOk()->assertJsonPath('data.matches', true);
        $this->assertSame('clinic_staff', ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->value('actor_role'));
        // `consents.view` alone doesn't download.
        $viewer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $viewer, MembershipRole::Staff);
        $this->grant($this->clinicA, $viewer, $this->doctor, [StaffPermission::ConsentsView]);
        $this->actAs($viewer);
        $this->getJson("/api/v1/dc/consents/{$id}/document", $asStaff + $this->headers())->assertOk();
        $this->getJson("/api/v1/dc/consents/{$id}/files", $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'grant_required');
    }

    public function test_verify_password_checks_the_callers_password_and_is_rate_limited(): void
    {
        $this->doctor->forceFill(['password' => 'Synthetic-Pass-123'])->save();
        $this->postJson('/api/v1/dc/me/verify-password', ['password' => 'Synthetic-Pass-123'])->assertNoContent();
        $this->postJson('/api/v1/dc/me/verify-password', [])->assertStatus(422)->assertJsonPath('error.code', 'validation_failed');
        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/dc/me/verify-password', ['password' => 'wrong-'.$i])->assertStatus(422)->assertJsonPath('error.code', 'password_incorrect');
        }
        $this->postJson('/api/v1/dc/me/verify-password', ['password' => 'Synthetic-Pass-123'])->assertStatus(429)->assertJsonPath('error.code', 'rate_limited');
        $this->travel(61)->seconds();
        $this->postJson('/api/v1/dc/me/verify-password', ['password' => 'Synthetic-Pass-123'])->assertNoContent();

        // An employee checks their own password, with no clinic or doctor header; nothing is issued.
        $staff = User::factory()->clinicStaff()->create(['password' => 'Staff-Synthetic-456']);
        $this->member($this->clinicA, $staff, MembershipRole::Staff);
        $this->actAs($staff);
        $tokens = DB::table('personal_access_tokens')->count();
        $this->postJson('/api/v1/dc/me/verify-password', ['password' => 'Staff-Synthetic-456'])->assertNoContent();
        $this->postJson('/api/v1/dc/me/verify-password', ['password' => 'Synthetic-Pass-123'])->assertStatus(422)->assertJsonPath('error.code', 'password_incorrect');
        $this->assertSame($tokens, DB::table('personal_access_tokens')->count());
    }

    public function test_the_list_shows_signed_at(): void
    {
        $id = $this->finalizedConsent();
        $this->getJson('/api/v1/dc/consents', $this->headers())->assertOk()
            ->assertJsonPath('data.0.id', $id)->assertJsonPath('data.0.signed_at', $this->record($id)->signed_at->toIso8601ZuluString());
    }
}
