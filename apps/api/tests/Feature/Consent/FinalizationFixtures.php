<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Records\ConsentEvents;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;

/** Drives synthetic consents up to and through finalisation (docs/dental-consent-api.md §12.1) with a faked docgen. */
trait FinalizationFixtures
{
    use SigningFixtures;

    protected int $renders = 0;

    /** Replaces docgen's answer while set (a failure, a timeout); null is the synthetic PDF. */
    protected ?\Closure $docgenAnswer = null;

    /** docgen answers every render with a different synthetic PDF. */
    protected function fakeDocgen(): void
    {
        $this->renders = 0;
        Http::fake(['docgen.test/pdf/render' => function (HttpRequest $request) {
            if ($this->docgenAnswer !== null) {
                return ($this->docgenAnswer)($request);
            }
            $this->renders++;

            return Http::response("%PDF-1.7\n% synthetic consent pdf ".$this->renders.' '.Str::random(8), 200, ['Content-Type' => 'application/pdf']);
        }]);
    }

    /** Presented, read, signed and confirmed: awaiting the doctor. Returns [id, document_sha256]. */
    protected function confirmedConsent(array $overrides = [], ?array $signatory = null): array
    {
        [$id, $hash] = $this->signedSession($overrides, $signatory);
        $this->confirm($id, $hash)->assertOk()->assertJsonPath('data.status', 'awaiting_doctor_finalization');

        return [$id, $hash];
    }

    protected function finalize(string $id, string $hash, int $revision = 1, array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/consents/{$id}/finalize", ['revision_no' => $revision, 'document_sha256' => $hash], $headers + $this->headers());
    }

    /** A consent finalised through the API; returns its id. */
    protected function finalizedConsent(array $overrides = []): string
    {
        [$id, $hash] = $this->confirmedConsent($overrides);
        $this->finalize($id, $hash)->assertOk()->assertJsonPath('data.status', 'signed');

        return $id;
    }

    /**
     * A record hanging off `$parentId` (a withdrawal, or a correction through `supersedes_id`), made directly in the
     * database the way the §12.3 routes will: draft, revision 1 copied from the parent's current revision.
     *
     * @param  array<string, mixed>  $attributes
     */
    protected function linkedRecord(string $parentId, array $attributes): string
    {
        $parent = ConsentRecord::query()->findOrFail($parentId);
        $child = ConsentRecord::query()->create([
            'number' => $parent->number.'-L'.Str::lower(Str::random(3)), 'episode_id' => $parent->episode_id, 'kind' => 'treatment',
            'doctor_id' => $parent->doctor_id, 'clinic_id' => $parent->clinic_id, 'patient_id' => $parent->patient_id,
            'language_layout' => $parent->language_layout, 'identity_source' => 'manual', 'created_by' => $parent->doctor_id,
            'identity_confirmed_by' => $parent->doctor_id, 'identity_confirmed_at' => now(),
            ...$attributes,
        ]);
        $content = ConsentCustomization::query()->where('consent_id', $parentId)->where('is_current', true)->value('content');
        DB::table('consent_customizations')->insert([
            'id' => (string) Str::uuid7(), 'consent_id' => $child->id, 'revision_no' => 1, 'mode' => 'saved_version',
            'author_id' => $parent->doctor_id, 'content' => is_string($content) ? $content : json_encode($content), 'is_current' => true, 'created_at' => now(),
        ]);
        app(ConsentEvents::class)->record($child, ConsentEventType::Created, $this->doctor, 'dentist');

        return $child->id;
    }

    /** Previews, presents, signs and confirms an existing draft record; returns its document_sha256. */
    protected function signExisting(string $id): string
    {
        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk();
        $hash = $this->hashOf($this->present($id)->assertOk());
        $this->reviewComplete($id, $hash)->assertOk();
        $this->uploadSignature($id)->assertOk();
        $this->confirm($id, $hash)->assertOk();

        return $hash;
    }

    /** @return list<string> */
    protected function eventsOf(string $id): array
    {
        return ConsentEvent::query()->where('consent_id', $id)->orderBy('id')->pluck('event')->all();
    }

    protected function signatureOf(string $id): ?ConsentFile
    {
        return ConsentFile::query()->where('consent_id', $id)->where('kind', ConsentFileKind::Signature->value)->first();
    }

    protected function partyOf(string $id): ?ConsentSignatory
    {
        return ConsentSignatory::query()->where('consent_id', $id)->where('role', '!=', 'doctor')->first();
    }

    /** @return list<string> */
    protected function fileKinds(string $id): array
    {
        return ConsentFile::query()->where('consent_id', $id)->orderBy('kind')->pluck('kind')->map(fn ($k) => $k instanceof ConsentFileKind ? $k->value : (string) $k)->all();
    }
}
