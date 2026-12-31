<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Records\DocumentHash;
use Illuminate\Http\UploadedFile;
use Illuminate\Testing\TestResponse;

/** Drives a consent through the signing session (docs/dental-consent-api.md §11) with synthetic drawings. */
trait SigningFixtures
{
    use ConsentRecordFixtures;

    private int $drawingSeed = 0;

    /** A created and previewed treatment consent; returns its id. */
    protected function previewedConsent(array $overrides = []): string
    {
        $id = $this->createConsent($overrides)->assertCreated()->json('data.id');
        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk();

        return $id;
    }

    /** @param array<string, mixed>|null $signatory */
    protected function present(string $id, ?array $signatory = null, array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/consents/{$id}/present", ['signatory' => $signatory ?? ['role' => 'patient']], $headers + $this->headers());
    }

    /** The document_sha256 the app computes from the document it was given. */
    protected function hashOf(TestResponse $present): string
    {
        return DocumentHash::of(json_decode((string) $present->getContent(), false)->data->document);
    }

    protected function reviewComplete(string $id, string $hash, int $revision = 1, array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/consents/{$id}/review-complete", ['revision_no' => $revision, 'document_sha256' => $hash], $headers + $this->headers());
    }

    protected function uploadSignature(string $id, ?string $png = null, int $revision = 1, array $headers = []): TestResponse
    {
        $file = UploadedFile::fake()->createWithContent('signature.png', $png ?? $this->drawing());

        return $this->post("/api/v1/dc/consents/{$id}/signature", ['image' => $file, 'revision_no' => $revision], $headers + $this->headers() + ['Accept' => 'application/json']);
    }

    protected function confirm(string $id, string $hash, mixed $agreed = true, int $revision = 1, array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/consents/{$id}/confirm", ['revision_no' => $revision, 'document_sha256' => $hash, 'agreed' => $agreed], $headers + $this->headers());
    }

    /** Presented, read and signed: the record is awaiting_signature with a signature; returns [id, hash, png]. */
    protected function signedSession(array $overrides = [], ?array $signatory = null): array
    {
        $id = $this->previewedConsent($overrides);
        $hash = $this->hashOf($this->present($id, $signatory)->assertOk());
        $this->reviewComplete($id, $hash)->assertOk();
        $png = $this->drawing();
        $this->uploadSignature($id, $png)->assertOk();

        return [$id, $hash, $png];
    }

    /** A synthetic signature: dark strokes on white across most of a 1,600 × 500 box, different on every call. */
    protected function drawing(int $width = 1600, int $height = 500): string
    {
        $seed = ++$this->drawingSeed;
        $image = imagecreatetruecolor($width, $height);
        imagefill($image, 0, 0, (int) imagecolorallocate($image, 255, 255, 255));
        $ink = (int) imagecolorallocate($image, 10, 10, 30);
        imagesetthickness($image, 6);
        $x = (int) ($width * 0.1);
        $y = (int) ($height * 0.5);
        for ($i = 0; $i < 14; $i++) {
            $nx = $x + (int) ($width * 0.055);
            $ny = (int) ($height * (($i + $seed) % 2 === 0 ? 0.2 : 0.8)) + ($seed % 17);
            imageline($image, $x, $y, $nx, $ny, $ink);
            [$x, $y] = [$nx, $ny];
        }
        imagearc($image, (int) ($width * 0.3), (int) ($height * 0.5), 200, 160, 0, 360, $ink);

        return $this->png($image);
    }

    protected function blankDrawing(): string
    {
        $image = imagecreatetruecolor(1600, 500);
        imagefill($image, 0, 0, (int) imagecolorallocate($image, 255, 255, 255));

        return $this->png($image);
    }

    /** A dot in one corner: ink, but nowhere near a signature. */
    protected function dotDrawing(): string
    {
        $image = imagecreatetruecolor(1600, 500);
        imagefill($image, 0, 0, (int) imagecolorallocate($image, 255, 255, 255));
        imagefilledrectangle($image, 100, 100, 160, 160, (int) imagecolorallocate($image, 0, 0, 0));

        return $this->png($image);
    }

    private function png(\GdImage $image): string
    {
        ob_start();
        imagepng($image);

        return (string) ob_get_clean();
    }
}
