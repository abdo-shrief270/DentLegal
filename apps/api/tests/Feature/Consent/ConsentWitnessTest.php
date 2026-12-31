<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Finalization\ConsentFileStore;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSnapshot;
use App\Modules\Consent\Models\ConsentWitness;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** docs/dental-consent-api.md §11.1: optional witnesses between the confirmation and the finalisation. Synthetic. */
class ConsentWitnessTest extends TestCase
{
    use FinalizationFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->setUpConsentWorld();
        $this->fakeDocgen();
    }

    private function addWitness(string $id, ?string $name = 'شاهد تجريبي أول', ?string $png = null, array $headers = []): TestResponse
    {
        $body = array_filter([
            'full_name' => $name,
            'image' => UploadedFile::fake()->createWithContent('signature.png', $png ?? $this->drawing()),
        ], fn (mixed $v): bool => $v !== null);

        return $this->post("/api/v1/dc/consents/{$id}/witnesses", $body, $headers + $this->headers() + ['Accept' => 'application/json']);
    }

    private function removeWitness(string $id, string $witnessId, array $headers = []): TestResponse
    {
        return $this->deleteJson("/api/v1/dc/consents/{$id}/witnesses/{$witnessId}", [], $headers + $this->headers());
    }

    /** @return list<ConsentFile> */
    private function signatureFiles(string $id): array
    {
        return ConsentFile::query()->where('consent_id', $id)->where('kind', 'signature')->orderBy('created_at')->get()->all();
    }

    public function test_up_to_two_witnesses_are_added_listed_and_removed_while_the_doctor_reviews(): void
    {
        [$id, $hash] = $this->confirmedConsent();

        $first = $this->addWitness($id, '  شاهد   تجريبي أول ')->assertCreated()->assertJsonPath('data.full_name', 'شاهد تجريبي أول')->json('data');
        $this->assertSame(['id', 'full_name', 'signed_at'], array_keys($first));
        $png = $this->drawing();
        $second = $this->addWitness($id, 'شاهد تجريبي ثانٍ', $png)->assertCreated()->json('data');
        // The same drawing sent again (the answer was lost) is the same witness, nothing new.
        $this->addWitness($id, 'شاهد تجريبي ثانٍ', $png)->assertOk()->assertJsonPath('data.id', $second['id']);
        $this->addWitness($id, 'شاهد ثالث')->assertStatus(409)->assertJsonPath('error.code', 'witness_limit')->assertJsonPath('error.details.max', 2);
        $this->assertCount(3, $this->signatureFiles($id), 'The signatory and two witnesses.');

        // The evidence shows each with a 5-minute link to the drawing; the record shows the names and times.
        $evidence = $this->getJson("/api/v1/dc/consents/{$id}/signing-evidence", $this->headers())->assertOk()->json('data.witnesses');
        $this->assertSame([$first['id'], $second['id']], array_column($evidence, 'id'));
        $this->assertSame(['شاهد تجريبي أول', 'شاهد تجريبي ثانٍ'], array_column($evidence, 'full_name'));
        $this->assertSame($png, (string) $this->get($evidence[1]['signature_url'])->assertOk()->getContent());
        $this->assertSame(3, AuditLog::query()->where('action', 'dc.signature.url_issued')->count());
        $this->getJson("/api/v1/dc/consents/{$id}", $this->headers())->assertOk()->assertJsonPath('data.witnesses', [$first, $second]);

        // Removed with its drawing; the slot is free again; the order is the order of adding.
        $file = ConsentWitness::query()->findOrFail($first['id'])->signature_file_id;
        $storageKey = ConsentFile::query()->findOrFail($file)->storage_key;
        $this->removeWitness($id, $first['id'])->assertNoContent();
        $this->assertDatabaseMissing('consent_files', ['id' => $file]);
        Storage::disk('documents')->assertMissing($storageKey);
        $this->removeWitness($id, $first['id'])->assertNotFound();
        $third = $this->addWitness($id, 'شاهد تجريبي ثالث')->assertCreated()->json('data');
        $this->getJson("/api/v1/dc/consents/{$id}", $this->headers())->assertJsonPath('data.witnesses.*.id', [$second['id'], $third['id']]);

        $events = ConsentEvent::query()->where('consent_id', $id)->where('event', 'like', 'witness_%')->orderBy('id')->get();
        $this->assertSame(['witness_added', 'witness_added', 'witness_removed', 'witness_added'], $events->pluck('event')->all());
        $this->assertEqualsCanonicalizing(['revision_no' => 1, 'witness_id' => $first['id'], 'file_id' => $file], $events[2]->metadata);
        $this->assertSame(2, $events[1]->metadata['witnesses']);
        $this->assertTrue(app(ConsentEvents::class)->verify($id)->ok);

        // Witnesses are outside the document: the confirmed hash still finalises.
        $this->finalize($id, $hash)->assertOk()->assertJsonPath('data.status', 'signed');
    }

    public function test_the_name_and_the_drawing_are_checked_like_the_signatorys(): void
    {
        [$id, $hash, $signatoryPng] = $this->signedSession();
        $this->confirm($id, $hash)->assertOk();

        $this->addWitness($id, null)->assertStatus(422)->assertJsonPath('error.code', 'validation_failed')->assertJsonPath('error.details.codes.full_name.0', 'required');
        $this->addWitness($id, '- . ـ')->assertStatus(422)->assertJsonPath('error.details.codes.full_name.0', 'invalid');
        $this->addWitness($id, str_repeat('ا', 161))->assertStatus(422)->assertJsonPath('error.details.codes.full_name.0', 'max');
        $this->post("/api/v1/dc/consents/{$id}/witnesses", ['full_name' => 'شاهد'], $this->headers() + ['Accept' => 'application/json'])
            ->assertStatus(422)->assertJsonPath('error.details.codes.image.0', 'required');
        $this->addWitness($id, 'شاهد', $this->blankDrawing())->assertStatus(422)->assertJsonPath('error.code', 'signature_invalid')->assertJsonPath('error.details.reason', 'blank');
        $this->addWitness($id, 'شاهد', $this->dotDrawing())->assertStatus(422)->assertJsonPath('error.details.reason', 'too_small');
        $this->addWitness($id, 'شاهد', 'not a png')->assertStatus(422)->assertJsonPath('error.details.reason', 'bad_image');
        // The signatory's drawing (or any earlier one) is never a witness's.
        $this->addWitness($id, 'شاهد', $signatoryPng)->assertStatus(422)->assertJsonPath('error.details.reason', 'reused');
        $this->assertSame(0, ConsentWitness::query()->where('consent_id', $id)->count());
    }

    public function test_witnesses_only_between_the_confirmation_and_the_finalisation(): void
    {
        [$id, $hash] = $this->signedSession();
        $this->addWitness($id)->assertStatus(409)->assertJsonPath('error.code', 'invalid_state')->assertJsonPath('error.details.status', 'awaiting_signature');
        $this->confirm($id, $hash)->assertOk();
        $witness = $this->addWitness($id)->assertCreated()->json('data.id');
        $this->finalize($id, $hash)->assertOk();

        $this->addWitness($id)->assertStatus(409)->assertJsonPath('error.code', 'invalid_state')->assertJsonPath('error.details.status', 'signed');
        $this->removeWitness($id, $witness)->assertStatus(409)->assertJsonPath('error.code', 'invalid_state');
        $this->assertSame(1, ConsentWitness::query()->where('consent_id', $id)->count());
        // The database refuses it too.
        $this->expectException(QueryException::class);
        DB::table('consent_witnesses')->where('id', $witness)->delete();
    }

    public function test_send_back_and_a_new_session_discard_the_witnesses(): void
    {
        [$id] = $this->confirmedConsent();
        $this->addWitness($id)->assertCreated();
        $this->assertCount(2, $this->signatureFiles($id));

        $this->postJson("/api/v1/dc/consents/{$id}/send-back", [], $this->headers())->assertOk();
        $this->assertSame(0, ConsentWitness::query()->where('consent_id', $id)->count());
        $this->assertSame([], $this->signatureFiles($id));
        $this->getJson("/api/v1/dc/consents/{$id}", $this->headers())->assertJsonPath('data.witnesses', []);
    }

    public function test_who_may_add_and_remove_witnesses(): void
    {
        [$id] = $this->confirmedConsent();
        $signer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $signer, MembershipRole::Staff);
        $this->grant($this->clinicA, $signer, $this->doctor, [StaffPermission::ConsentsSignSession]);
        $viewer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $viewer, MembershipRole::Staff);
        $this->grant($this->clinicA, $viewer, $this->doctor, [StaffPermission::ConsentsView, StaffPermission::ConsentsPrepare]);
        $asStaff = ['X-Doctor-Id' => $this->doctor->id];

        // `consents.sign_session` runs the session, witnesses included.
        $this->actAs($signer);
        $witness = $this->addWitness($id, 'شاهد تجريبي', null, $asStaff)->assertCreated()->json('data.id');
        $this->assertSame('clinic_staff', ConsentEvent::query()->where('consent_id', $id)->orderByDesc('id')->value('actor_role'));
        $this->assertSame($signer->id, ConsentWitness::query()->findOrFail($witness)->created_by);

        // Without it, neither adding nor removing.
        $this->actAs($viewer);
        $this->addWitness($id, 'شاهد', null, $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->removeWitness($id, $witness, $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');

        // Another doctor of the clinic doesn't see the record.
        $otherDoctor = User::factory()->dentist()->create();
        $this->member($this->clinicA, $otherDoctor, MembershipRole::Doctor);
        $this->actAs($otherDoctor);
        $this->addWitness($id)->assertNotFound();
        $this->removeWitness($id, $witness)->assertNotFound();

        $this->actAs($signer);
        $this->removeWitness($id, $witness, $asStaff)->assertNoContent();
    }

    public function test_finalisation_freezes_the_witnesses_into_the_snapshot_the_pdf_and_the_export(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $pngs = [$this->drawing(), $this->drawing()];
        $this->addWitness($id, 'شاهد تجريبي أول', $pngs[0])->assertCreated();
        $this->addWitness($id, 'شاهد تجريبي ثانٍ', $pngs[1])->assertCreated();
        $witnessFiles = ConsentWitness::ofConsent($id)->pluck('signature_file_id')->all();

        $html = null;
        $this->docgenAnswer = function (HttpRequest $request) use (&$html) {
            $html = $request['html'];

            return Http::response("%PDF-1.7\n% synthetic", 200, ['Content-Type' => 'application/pdf']);
        };
        $this->finalize($id, $hash)->assertOk()->assertJsonPath('data.status', 'signed')
            ->assertJsonPath('data.witnesses.*.full_name', ['شاهد تجريبي أول', 'شاهد تجريبي ثانٍ']);

        // The PDF: the witnesses table after the signatures, each drawing embedded, in order.
        $this->assertIsString($html);
        $this->assertStringContainsString('Signatures, Confirmation &amp; Witnesses &nbsp;|&nbsp; التواقيع والاعتماد والشهود', $html);
        $this->assertLessThan(strpos($html, 'id="witnesses"'), strpos($html, 'id="doctor-ack"'));
        $this->assertLessThan(strpos($html, base64_encode($pngs[1])), strpos($html, base64_encode($pngs[0])));
        $this->assertLessThan(strpos($html, 'شاهد تجريبي ثانٍ'), strpos($html, 'شاهد تجريبي أول'));

        // The snapshot: hashes and times in order, the names encrypted.
        $content = ConsentSnapshot::query()->findOrFail($id)->content;
        $this->assertCount(2, $content['witnesses']);
        $this->assertSame([hash('sha256', $pngs[0]), hash('sha256', $pngs[1])], array_column($content['witnesses'], 'signature_sha256'));
        $this->assertSame('شاهد تجريبي أول', Crypt::decryptString($content['witnesses'][0]['full_name_encrypted']));
        $this->assertEqualsCanonicalizing(['signature_sha256', 'signed_at', 'full_name_encrypted'], array_keys($content['witnesses'][0]));
        $raw = (string) DB::table('consent_snapshots')->where('consent_id', $id)->value('content');
        $this->assertStringNotContainsString('شاهد تجريبي', $raw);

        // The export lists them; the temporary drawings are gone, their hashes kept.
        $record = ConsentRecord::query()->findOrFail($id);
        $jsonFileId = ConsentSnapshot::query()->findOrFail($id)->json_file_id;
        $export = json_decode(app(ConsentFileStore::class)->read(ConsentFile::query()->findOrFail($jsonFileId)), true);
        $this->assertSame(['شاهد تجريبي أول', 'شاهد تجريبي ثانٍ'], array_column($export['witnesses'], 'full_name'));
        $this->assertArrayNotHasKey('signature_file_id', $export['witnesses'][0]);
        foreach ($witnessFiles as $fileId) {
            $this->assertDatabaseMissing('consent_files', ['id' => $fileId]);
        }
        $this->assertSame([null, null], ConsentWitness::ofConsent($id)->pluck('signature_file_id')->all());
        $this->assertSame(3, ConsentEvent::query()->where('consent_id', $id)->where('event', 'signature_image_deleted')->count());
        $this->assertSame(2, DB::table('consent_signature_hashes')->whereIn('sha256', array_map(fn ($p) => hash('sha256', $p), $pngs))->count());
        $this->assertTrue(app(ConsentEvents::class)->verify($record->id)->ok);
    }

    public function test_without_witnesses_the_snapshot_has_an_empty_list_and_the_pdf_is_unchanged(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $html = null;
        $this->docgenAnswer = function (HttpRequest $request) use (&$html) {
            $html = $request['html'];

            return Http::response("%PDF-1.7\n% synthetic", 200, ['Content-Type' => 'application/pdf']);
        };
        $this->finalize($id, $hash)->assertOk()->assertJsonPath('data.witnesses', []);
        $this->assertStringContainsString('Signatures &amp; Confirmation &nbsp;|&nbsp; التواقيع والاعتماد</td>', $html);
        $this->assertStringNotContainsString('id="witnesses"', $html);
        $this->assertSame([], ConsentSnapshot::query()->findOrFail($id)->content['witnesses']);
    }

    public function test_a_witness_added_while_the_pdf_was_being_made_fails_the_finalisation(): void
    {
        [$id, $hash] = $this->confirmedConsent();
        $this->docgenAnswer = function () use ($id) {
            // Another device adds a witness while docgen renders.
            ConsentWitness::query()->forceCreate([
                'consent_id' => $id, 'full_name' => 'شاهد متأخر', 'signature_file_id' => null, 'signature_sha256' => str_repeat('c', 64),
                'signed_at' => now(), 'created_by' => $this->doctor->id,
            ]);

            return Http::response("%PDF-1.7\n% synthetic", 200, ['Content-Type' => 'application/pdf']);
        };
        $this->finalize($id, $hash)->assertStatus(409)->assertJsonPath('error.code', 'witnesses_changed');
        $this->assertSame('awaiting_doctor_finalization', ConsentRecord::query()->findOrFail($id)->status->value);
    }
}
