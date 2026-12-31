<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Records\DocumentHash;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

/** docs/dental-consent-api.md §11 and §9.1: the patient signing session, up to the doctor's finalisation (phase 5). */
class SigningSessionTest extends TestCase
{
    use SigningFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->setUpConsentWorld();
    }

    private function record(string $id): ConsentRecord
    {
        return ConsentRecord::query()->findOrFail($id);
    }

    private function party(string $id): ?ConsentSignatory
    {
        return ConsentSignatory::query()->where('consent_id', $id)->where('role', '!=', 'doctor')->first();
    }

    /** @return list<string> */
    private function events(string $id): array
    {
        return ConsentEvent::query()->where('consent_id', $id)->orderBy('id')->pluck('event')->all();
    }

    private function signatureFile(string $id): ?ConsentFile
    {
        return ConsentFile::query()->where('consent_id', $id)->where('kind', 'signature')->first();
    }

    public function test_the_happy_path_from_present_to_awaiting_the_doctor(): void
    {
        $id = $this->previewedConsent();

        $present = $this->present($id)->assertOk();
        $present->assertJsonPath('data.session.status', 'awaiting_patient_review')
            ->assertJsonPath('data.session.revision_no', 1)
            ->assertJsonPath('data.session.signatory', ['role' => 'patient', 'full_name' => 'مريض تجريبي للإقرار', 'relation' => null, 'id_last4' => null])
            ->assertJsonPath('data.session.review_completed_at', null)
            ->assertJsonPath('data.document.consent_id', $id)
            ->assertJsonPath('data.document.revision_no', 1);
        $hash = $this->hashOf($present);

        $this->reviewComplete($id, $hash)->assertOk()->assertJsonPath('data.status', 'awaiting_signature');
        $this->assertNotNull($this->party($id)?->review_completed_at);

        $png = $this->drawing();
        $this->uploadSignature($id, $png)->assertOk()->assertJsonPath('data.status', 'awaiting_signature');
        $file = $this->signatureFile($id);
        $this->assertNotNull($file);
        $this->assertSame(hash('sha256', $png), $file->sha256);
        Storage::disk('documents')->assertExists($file->storage_key);
        $this->assertNotSame($png, Storage::disk('documents')->get($file->storage_key), 'The signature is stored encrypted.');

        $confirmed = $this->confirm($id, $hash)->assertOk();
        $confirmed->assertJsonPath('data.status', 'awaiting_doctor_finalization');
        $this->assertNotNull($confirmed->json('data.confirmed_at'));
        $party = $this->party($id);
        $this->assertSame(1, $party->confirmed_revision_no);
        $this->assertSame($hash, $party->document_sha256);
        $this->assertSame($file->id, $party->signature_file_id);
        $this->assertSame(ConsentStatus::AwaitingDoctorFinalization, $this->record($id)->status);
        $this->assertNotNull($this->record($id)->patient_ack_at);

        $this->assertSame(['created', 'preview_opened', 'presented', 'review_completed', 'signature_captured', 'consent_confirmed'], $this->events($id));
        $this->assertTrue(app(ConsentEvents::class)->verify($id)->ok);
        foreach (ConsentEvent::query()->where('consent_id', $id)->where('id', '>', 2)->get() as $event) {
            $this->assertSame(1, $event->metadata['revision_no']);
            $this->assertSame('dentist', $event->actor_role);
        }

        // The evidence, with the signature behind a link bound to the viewer.
        $evidence = $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $this->headers())->assertOk()->json('data');
        $this->assertSame(['role' => 'patient', 'full_name' => 'مريض تجريبي للإقرار', 'relation' => null, 'id_last4' => null], $evidence['signatory']);
        $this->assertSame(1, $evidence['revision_no']);
        $this->assertSame($hash, $evidence['document_sha256']);
        $this->assertNotNull($evidence['review_completed_at']);
        $this->assertNotNull($evidence['signature_captured_at']);
        $this->assertNotNull($evidence['confirmed_at']);
        $this->assertStringContainsString('u='.$this->doctor->id, $evidence['signature_url']);
        $image = $this->get($evidence['signature_url'])->assertOk()->assertHeader('Content-Type', 'image/png');
        $this->assertSame($png, $image->getContent());
        $this->assertSame(1, AuditLog::query()->where('action', 'dc.signature.url_issued')->count());
        $this->assertSame(1, AuditLog::query()->where('action', 'dc.signature.viewed')->where('actor_id', $this->doctor->id)->count());
        // A tampered link is refused.
        $this->get(str_replace('u='.$this->doctor->id, 'u='.Str::uuid(), $evidence['signature_url']))->assertForbidden();
    }

    public function test_a_new_drawing_replaces_the_earlier_one_and_the_same_upload_again_changes_nothing(): void
    {
        [$id, , $first] = $this->signedSession();
        $old = $this->signatureFile($id);

        // The answer was lost and the app sends the same image again.
        $this->uploadSignature($id, $first)->assertOk();
        $this->assertSame($old->id, $this->signatureFile($id)->id);
        $this->assertSame(1, ConsentEvent::query()->where('consent_id', $id)->where('event', 'signature_captured')->count());

        $this->uploadSignature($id)->assertOk();
        $new = $this->signatureFile($id);
        $this->assertNotSame($old->id, $new->id);
        $this->assertSame(1, ConsentFile::query()->where('consent_id', $id)->where('kind', 'signature')->count());
        Storage::disk('documents')->assertMissing($old->storage_key);
        Storage::disk('documents')->assertExists($new->storage_key);
        $last = ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->firstOrFail();
        $this->assertSame(['file_id' => $new->id, 'replaced' => true, 'revision_no' => 1], $last->metadata);
        // The first drawing can't come back.
        $this->uploadSignature($id, $first)->assertStatus(422)->assertJsonPath('error.code', 'signature_invalid')->assertJsonPath('error.details.reason', 'reused');
    }

    public function test_every_step_out_of_order_is_refused(): void
    {
        $transition = fn ($response, string $from, string $to) => $response->assertStatus(409)
            ->assertJsonPath('error.code', 'invalid_transition')->assertJsonPath('error.details', ['from' => $from, 'to' => $to]);
        $hash = str_repeat('a', 64);

        // draft
        $id = $this->previewedConsent();
        $transition($this->reviewComplete($id, $hash), 'draft', 'awaiting_signature');
        $transition($this->confirm($id, $hash), 'draft', 'awaiting_doctor_finalization');
        $transition($this->postJson("/api/v1/dc/consents/{$id}/decline", [], $this->headers()), 'draft', 'declined');
        $transition($this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers()), 'draft', 'draft');
        $this->uploadSignature($id)->assertStatus(409)->assertJsonPath('error.code', 'invalid_state')->assertJsonPath('error.details.status', 'draft');

        // awaiting_patient_review
        $hash = $this->hashOf($this->present($id)->assertOk());
        $transition($this->present($id), 'awaiting_patient_review', 'awaiting_patient_review');
        $transition($this->confirm($id, $hash), 'awaiting_patient_review', 'awaiting_doctor_finalization');
        $transition($this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers()), 'awaiting_patient_review', 'draft');
        $this->uploadSignature($id)->assertStatus(409)->assertJsonPath('error.code', 'invalid_state');
        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertStatus(409)->assertJsonPath('error.code', 'consent_not_draft');

        // awaiting_signature, without a signature yet
        $this->reviewComplete($id, $hash)->assertOk();
        $transition($this->reviewComplete($id, $hash), 'awaiting_signature', 'awaiting_signature');
        $transition($this->present($id), 'awaiting_signature', 'awaiting_patient_review');
        $transition($this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers()), 'awaiting_signature', 'draft');
        $this->confirm($id, $hash)->assertStatus(409)->assertJsonPath('error.code', 'signature_required');

        // awaiting_doctor_finalization
        $this->uploadSignature($id)->assertOk();
        $this->confirm($id, $hash)->assertOk();
        $transition($this->confirm($id, $hash), 'awaiting_doctor_finalization', 'awaiting_doctor_finalization');
        $transition($this->postJson("/api/v1/dc/consents/{$id}/decline", [], $this->headers()), 'awaiting_doctor_finalization', 'declined');
        $transition($this->present($id), 'awaiting_doctor_finalization', 'awaiting_patient_review');
        $this->uploadSignature($id)->assertStatus(409)->assertJsonPath('error.code', 'invalid_state');

        // declined is the end
        $other = $this->previewedConsent();
        $otherHash = $this->hashOf($this->present($other)->assertOk());
        $this->postJson("/api/v1/dc/consents/{$other}/decline", ['reason_code' => 'wants_time'], $this->headers())->assertOk()->assertJsonPath('data.status', 'declined');
        $transition($this->present($other), 'declined', 'awaiting_patient_review');
        $transition($this->reviewComplete($other, $otherHash), 'declined', 'awaiting_signature');
        $transition($this->confirm($other, $otherHash), 'declined', 'awaiting_doctor_finalization');
        $transition($this->postJson("/api/v1/dc/consents/{$other}/decline", [], $this->headers()), 'declined', 'declined');
        $transition($this->postJson("/api/v1/dc/consents/{$other}/send-back", [], $this->headers()), 'declined', 'draft');

        $this->assertSame(ConsentStatus::AwaitingDoctorFinalization, $this->record($id)->status);
        $this->assertSame(ConsentStatus::Declined, $this->record($other)->status);
    }

    public function test_present_needs_a_preview_of_the_current_revision(): void
    {
        $id = $this->createConsent()->assertCreated()->json('data.id');
        $this->present($id)->assertStatus(409)->assertJsonPath('error.code', 'preview_required')->assertJsonPath('error.details.revision_no', 1);

        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk();
        // A new revision (customisation, §10) makes the earlier preview stale.
        $current = ConsentCustomization::query()->where('consent_id', $id)->where('is_current', true)->firstOrFail();
        $current->update(['is_current' => false]);
        ConsentCustomization::query()->create([
            'consent_id' => $id, 'revision_no' => 2, 'mode' => 'additional_text', 'author_id' => $this->doctor->id,
            'content' => $current->content, 'is_current' => true,
        ]);
        $this->present($id)->assertStatus(409)->assertJsonPath('error.code', 'preview_required')->assertJsonPath('error.details.revision_no', 2);
        $this->assertSame(ConsentStatus::Draft, $this->record($id)->status);

        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk();
        $this->present($id)->assertOk()->assertJsonPath('data.session.revision_no', 2)->assertJsonPath('data.document.revision_no', 2);
    }

    public function test_who_may_run_the_session_and_read_the_evidence(): void
    {
        $id = $this->previewedConsent();
        $signer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $signer, MembershipRole::Staff);
        $this->grant($this->clinicA, $signer, $this->doctor, [StaffPermission::ConsentsSignSession]);
        $viewer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $viewer, MembershipRole::Staff);
        $this->grant($this->clinicA, $viewer, $this->doctor, [StaffPermission::ConsentsView, StaffPermission::ConsentsPrepare]);
        $asStaff = ['X-Doctor-Id' => $this->doctor->id];

        // Without `consents.sign_session`, no step of the session.
        $this->actAs($viewer);
        $this->present($id, null, $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');

        // With it, the whole session, but no send-back and no evidence.
        $this->actAs($signer);
        $hash = $this->hashOf($this->present($id, null, $asStaff)->assertOk());
        $this->reviewComplete($id, $hash, 1, $asStaff)->assertOk();
        $this->uploadSignature($id, null, 1, $asStaff)->assertOk();
        $this->confirm($id, $hash, true, 1, $asStaff)->assertOk();
        $this->assertSame('clinic_staff', ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->value('actor_role'));
        $this->assertSame($signer->id, ConsentFile::query()->where('consent_id', $id)->where('kind', 'signature')->value('created_by'));
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'doctor_required');

        // `consents.view` reads the evidence.
        $this->actAs($viewer);
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $asStaff + $this->headers())->assertOk()->assertJsonPath('data.revision_no', 1);
        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'doctor_required');

        // Another doctor of the same clinic, and the same doctor in another clinic, don't see the record.
        $otherDoctor = User::factory()->dentist()->create();
        $this->member($this->clinicA, $otherDoctor, MembershipRole::Doctor);
        $this->actAs($otherDoctor);
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $this->headers())->assertNotFound();
        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers())->assertNotFound();
        $this->confirm($id, $hash)->assertNotFound();
        $this->actAs($this->doctor);
        $otherClinic = $this->clinic($this->doctor);
        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers($otherClinic))->assertNotFound();
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $this->headers($otherClinic))->assertNotFound();
        // An employee of another clinic, even with the grant there.
        $outsider = User::factory()->clinicStaff()->create();
        $this->member($otherClinic, $outsider, MembershipRole::Staff);
        $this->grant($otherClinic, $outsider, $this->doctor, [StaffPermission::ConsentsSignSession, StaffPermission::ConsentsView]);
        $this->actAs($outsider);
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $asStaff + $this->headers($otherClinic))->assertNotFound();
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $asStaff + $this->headers())->assertForbidden();

        // The doctor sends it back.
        $this->actAs($this->doctor);
        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers())->assertOk()->assertJsonPath('data.status', 'draft');
    }

    public function test_a_blank_small_or_bad_image_is_refused(): void
    {
        $id = $this->previewedConsent();
        $this->reviewComplete($id, $this->hashOf($this->present($id)->assertOk()))->assertOk();
        $reason = fn (?string $png, string $expected) => $this->uploadSignature($id, $png)->assertStatus(422)
            ->assertJsonPath('error.code', 'signature_invalid')->assertJsonPath('error.details.reason', $expected);

        $reason($this->blankDrawing(), 'blank');
        $reason($this->dotDrawing(), 'too_small');
        $reason($this->drawing(1000, 400), 'bad_image');         // too narrow
        $reason($this->drawing(4200, 1000), 'bad_image');        // too wide
        $reason($this->image(1600, 500, 'jpeg'), 'bad_image');   // not a PNG
        $reason($this->image(1600, 500), 'bad_image');           // not on white
        $reason('not an image at all', 'bad_image');
        $reason(substr($this->drawing(), 0, 200), 'bad_image');  // cut off
        $this->post("/api/v1/dc/consents/{$id}/signature", ['revision_no' => 1], $this->headers() + ['Accept' => 'application/json'])
            ->assertStatus(422)->assertJsonPath('error.details.codes.image', ['required']);

        $this->assertNull($this->signatureFile($id));
        $this->assertSame(0, DB::table('consent_signature_hashes')->count());
        $this->assertNotContains('signature_captured', $this->events($id));
    }

    public function test_a_signature_used_anywhere_before_is_refused_even_after_it_was_deleted(): void
    {
        [$first, , $png] = $this->signedSession();
        $this->postJson("/api/v1/dc/consents/{$first}/decline", [], $this->headers())->assertOk();
        $this->assertNull($this->signatureFile($first));

        $second = $this->previewedConsent();
        $this->reviewComplete($second, $this->hashOf($this->present($second)->assertOk()))->assertOk();
        $this->uploadSignature($second, $png)->assertStatus(422)->assertJsonPath('error.details.reason', 'reused');
        $this->assertNull($this->signatureFile($second));
        $this->uploadSignature($second)->assertOk();
    }

    public function test_the_patient_must_tick_the_box(): void
    {
        [$id, $hash] = $this->signedSession();
        $code = fn ($response, string $expected) => $response->assertStatus(422)->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonPath('error.details.codes.agreed', [$expected]);

        $code($this->confirm($id, $hash, false), 'accepted');
        $code($this->postJson("/api/v1/dc/consents/{$id}/confirm", ['revision_no' => 1, 'document_sha256' => $hash], $this->headers()), 'required');
        $code($this->confirm($id, $hash, null), 'required');
        foreach (['true', 1, '1', 'yes', 'on'] as $notTrue) {
            $code($this->confirm($id, $hash, $notTrue), 'accepted');
        }
        $this->assertSame(ConsentStatus::AwaitingSignature, $this->record($id)->status);
        $this->assertNull($this->party($id)->confirmed_at);
        $this->confirm($id, $hash, true)->assertOk();
    }

    public function test_a_stale_revision_is_a_conflict(): void
    {
        $id = $this->previewedConsent();
        $hash = $this->hashOf($this->present($id)->assertOk());
        $conflict = fn ($response) => $response->assertStatus(409)->assertJsonPath('error.code', 'revision_conflict')
            ->assertJsonPath('error.details.current_revision_no', 1);

        $conflict($this->reviewComplete($id, $hash, 2));
        $this->reviewComplete($id, $hash)->assertOk();
        $conflict($this->uploadSignature($id, null, 3));
        $this->uploadSignature($id)->assertOk();
        $conflict($this->confirm($id, $hash, true, 2));
        $this->assertSame(ConsentStatus::AwaitingSignature, $this->record($id)->status);
    }

    public function test_a_document_that_changed_is_refused(): void
    {
        $id = $this->previewedConsent();
        $hash = $this->hashOf($this->present($id)->assertOk());
        $changed = fn ($response) => $response->assertStatus(409)->assertJsonPath('error.code', 'document_changed');

        $changed($this->reviewComplete($id, hash('sha256', 'another document')));
        $this->postJson("/api/v1/dc/consents/{$id}/review-complete", ['revision_no' => 1, 'document_sha256' => 'abc'], $this->headers())
            ->assertStatus(422)->assertJsonPath('error.details.codes.document_sha256', ['invalid_format']);
        // Upper case is the same hash.
        $this->reviewComplete($id, strtoupper($hash))->assertOk();
        $this->uploadSignature($id)->assertOk();

        // What the patient saw is no longer what the server would put in the record.
        Patient::query()->whereKey($this->patientId)->firstOrFail()->update(['full_name' => 'اسم آخر تجريبي']);
        $changed($this->confirm($id, $hash));
        $this->assertSame(ConsentStatus::AwaitingSignature, $this->record($id)->status);
    }

    public function test_the_canonical_document_hash(): void
    {
        $id = $this->previewedConsent();
        $present = $this->present($id)->assertOk();
        $document = json_decode((string) $present->getContent(), false)->data->document;

        // Keys sorted at every depth, no whitespace, unescaped UTF-8 and slashes, blocks in order, no logo URL.
        $canonical = DocumentHash::canonical($document);
        $this->assertStringStartsWith('{"blocks":[{"body_ar":', $canonical);
        $this->assertStringContainsString('"placeholders":{"tooth":"36"}', $canonical);
        $this->assertStringContainsString('مريض تجريبي للإقرار', $canonical);
        $this->assertSame(hash('sha256', $canonical), $this->hashOf($present));
        // The same document as a PHP array (how the server builds it) hashes the same.
        $this->assertSame(DocumentHash::of($present->json('data.document')), DocumentHash::of($document));
        // Key order doesn't matter; the logo link doesn't count; anything else does.
        $shuffled = (object) array_reverse(get_object_vars($document), true);
        $this->assertSame(DocumentHash::of($document), DocumentHash::of($shuffled));
        $withLogo = json_decode(json_encode($document));
        $withLogo->header->clinic->logo = (object) ['url' => 'https://example.test/a', 'height_mm' => 18];
        $otherLink = json_decode(json_encode($withLogo));
        $otherLink->header->clinic->logo->url = 'https://example.test/b';
        $this->assertSame(DocumentHash::of($withLogo), DocumentHash::of($otherLink));
        $this->assertStringContainsString('"logo":{"height_mm":18}', DocumentHash::canonical($withLogo));
        $edited = json_decode(json_encode($document));
        $edited->blocks[0]->body_ar .= '.';
        $this->assertNotSame(DocumentHash::of($document), DocumentHash::of($edited));
        $reordered = json_decode(json_encode($document));
        $reordered->blocks = array_reverse($reordered->blocks);
        $this->assertNotSame(DocumentHash::of($document), DocumentHash::of($reordered));
        $this->assertSame('{"a":"x/y\n","b":{},"c":[]}', DocumentHash::canonical((object) ['c' => [], 'b' => new \stdClass, 'a' => "x/y\n"]));
    }

    public function test_decline_deletes_the_temporary_signature(): void
    {
        [$id] = $this->signedSession();
        $file = $this->signatureFile($id);

        $this->postJson("/api/v1/dc/consents/{$id}/decline", ['reason_code' => 'maybe_later'], $this->headers())
            ->assertStatus(422)->assertJsonPath('error.details.codes.reason_code', ['in']);
        $this->postJson("/api/v1/dc/consents/{$id}/decline", ['reason_code' => 'not_ready'], $this->headers())->assertOk()
            ->assertJsonPath('data.status', 'declined')->assertJsonPath('data.signature_captured_at', null);

        $this->assertDatabaseMissing('consent_files', ['id' => $file->id]);
        Storage::disk('documents')->assertMissing($file->storage_key);
        $party = $this->party($id);
        $this->assertNull($party->signature_file_id);
        $this->assertSame('not_ready', $party->decline_reason);
        $this->assertNotNull($this->record($id)->declined_at);
        $last = ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->firstOrFail();
        $this->assertSame(['declined', ['reason_code' => 'not_ready', 'revision_no' => 1]], [$last->event, $last->metadata]);
        $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $this->headers())->assertOk()->assertJsonPath('data.signature_url', null);

        // Declining while still reading, without a reason.
        $reading = $this->previewedConsent();
        $this->present($reading)->assertOk();
        $this->postJson("/api/v1/dc/consents/{$reading}/decline", [], $this->headers())->assertOk()->assertJsonPath('data.status', 'declined');
        $this->assertNull($this->party($reading)->decline_reason);
    }

    public function test_send_back_discards_the_signature_and_the_session_starts_afresh(): void
    {
        [$id, $hash, $png] = $this->signedSession();
        $this->confirm($id, $hash)->assertOk();
        $file = $this->signatureFile($id);

        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers())->assertOk()
            ->assertJsonPath('data.status', 'draft')->assertJsonPath('data.signatory', null)->assertJsonPath('data.confirmed_at', null);
        $this->assertDatabaseMissing('consent_files', ['id' => $file->id]);
        Storage::disk('documents')->assertMissing($file->storage_key);
        $this->assertNull($this->party($id));
        $this->assertNull($this->record($id)->patient_ack_at);
        $this->assertSame('sent_back', ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->value('event'));

        // Back in draft the doctor can preview again; a new session needs a fresh drawing.
        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk();
        $hash = $this->hashOf($this->present($id)->assertOk());
        $this->reviewComplete($id, $hash)->assertOk();
        $this->uploadSignature($id, $png)->assertStatus(422)->assertJsonPath('error.details.reason', 'reused');
        $this->uploadSignature($id)->assertOk();
        $this->confirm($id, $hash)->assertOk();
        $this->assertTrue(app(ConsentEvents::class)->verify($id)->ok);
    }

    public function test_a_minors_record_is_signed_by_the_guardian_only(): void
    {
        $id = $this->previewedConsent(['is_minor' => true]);

        $this->present($id)->assertStatus(422)->assertJsonPath('error.details.codes', ['signatory.role' => ['guardian_required']]);
        $this->present($id, ['role' => 'guardian'])->assertStatus(422)->assertJsonPath('error.details.codes', [
            'signatory.full_name' => ['required'], 'signatory.relation' => ['required'], 'signatory.id_number' => ['required'],
        ]);
        $this->present($id, ['role' => 'guardian', 'full_name' => '- . -', 'relation' => 'الأب', 'id_number' => '3000000001'])
            ->assertStatus(422)->assertJsonPath('error.details.codes', ['signatory.full_name' => ['invalid'], 'signatory.id_number' => ['invalid_format']]);
        $this->present($id, ['role' => 'doctor'])->assertStatus(422)->assertJsonPath('error.details.codes', ['signatory.role' => ['in']]);
        $this->present($id, ['role' => 'representative', 'full_name' => 'ممثل نظامي تجريبي', 'relation' => 'وكيل', 'id_number' => '2000000019'])
            ->assertStatus(422)->assertJsonPath('error.details.codes', ['signatory.role' => ['guardian_required']]);
        $this->assertSame(ConsentStatus::Draft, $this->record($id)->status);

        $this->present($id, ['role' => 'guardian', 'full_name' => 'وليّ أمر تجريبي', 'relation' => 'الأب', 'id_number' => '١٠٠٠٠٠٠٠٤٢'])->assertOk()
            ->assertJsonPath('data.session.signatory', ['role' => 'guardian', 'full_name' => 'وليّ أمر تجريبي', 'relation' => 'الأب', 'id_last4' => '0042']);
        $raw = DB::table('consent_signatories')->where('consent_id', $id)->first();
        $this->assertStringNotContainsString('وليّ أمر', (string) $raw->full_name);
        $this->assertStringNotContainsString('1000000042', (string) $raw->id_number);
        $this->assertSame('1000000042', $this->party($id)->id_number);

        // The patient's own details come from the patient record, never typed here.
        $adult = $this->previewedConsent();
        $this->present($adult, ['role' => 'patient', 'full_name' => 'اسم مكتوب'])->assertStatus(422)
            ->assertJsonPath('error.details.codes', ['signatory.full_name' => ['prohibited']]);
        $this->present($adult, ['role' => 'representative', 'full_name' => 'ممثل نظامي تجريبي', 'relation' => 'وكيل', 'id_number' => '2000000019'])->assertOk()
            ->assertJsonPath('data.session.signatory.role', 'representative');
    }

    public function test_nothing_readable_reaches_the_log_events_or_audit(): void
    {
        $logPath = sys_get_temp_dir().'/dc-signing-'.bin2hex(random_bytes(6)).'.log';
        config(['logging.default' => 'dc_signing_test', 'logging.channels.dc_signing_test' => ['driver' => 'single', 'path' => $logPath, 'level' => 'debug']]);
        try {
            $guardian = ['role' => 'guardian', 'full_name' => 'وليّ أمر سري', 'relation' => 'الأم', 'id_number' => '1000000042'];
            $id = $this->previewedConsent(['is_minor' => true]);
            $this->present($id, [...$guardian, 'id_number' => '99'])->assertStatus(422)->assertDontSee('99"', false);
            $hash = $this->hashOf($this->present($id, $guardian)->assertOk());
            $this->reviewComplete($id, $hash)->assertOk();
            $this->uploadSignature($id, $this->blankDrawing())->assertStatus(422);
            $this->uploadSignature($id)->assertOk();
            $this->confirm($id, $hash, false)->assertStatus(422);
            $this->confirm($id, $hash)->assertOk();
            $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $this->headers())->assertOk();

            $log = is_file($logPath) ? (string) file_get_contents($logPath) : '';
            $events = ConsentEvent::query()->where('consent_id', $id)->get(['event', 'metadata'])->toJson(JSON_UNESCAPED_UNICODE);
            $audit = AuditLog::query()->get()->toJson(JSON_UNESCAPED_UNICODE);
            foreach (['The log' => $log, 'The events' => $events, 'The audit log' => $audit] as $where => $text) {
                foreach (['وليّ أمر سري', 'الأم', '1000000042', 'مريض تجريبي للإقرار', '1000000017', $hash] as $secret) {
                    $this->assertStringNotContainsString($secret, $text, "{$where} holds something readable.");
                }
            }
            foreach (ConsentEvent::query()->where('consent_id', $id)->get() as $event) {
                foreach ($event->metadata as $value) {
                    $this->assertTrue(is_int($value) || is_bool($value) || $value === null || preg_match('/^[a-z0-9_\-]+$/', (string) $value) === 1, "{$event->event}: {$value}");
                }
            }
        } finally {
            @unlink($logPath);
        }
    }
}
