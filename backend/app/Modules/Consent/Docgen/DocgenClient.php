<?php

declare(strict_types=1);

namespace App\Modules\Consent\Docgen;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;

/**
 * HTTP client for docgen on the private network (docs/dental-consent-api.md §7): OCR of the examination sheet and
 * HTML-to-PDF rendering. Authenticated with `X-Docgen-Token`. It does not retry by itself; the caller decides (the
 * OCR job retries with backoff). Request and response bodies are never logged or put in exception messages.
 */
class DocgenClient
{
    /** `POST /ocr/fields`: the five fields read from a sheet image (JPEG, PNG or WebP bytes). */
    public function ocrFields(string $image, string $filename = 'sheet.jpg'): OcrFields
    {
        $response = $this->send(
            fn (PendingRequest $r): Response => $r->attach('image', $image, $filename)->post('/ocr/fields'),
            (int) config('dentlegal.docgen.ocr_timeout'),
            unreadableOnClientError: true,
        );
        $body = $response->json();
        if (! is_array($body) || ! is_array($body['fields'] ?? null)) {
            throw new DocgenException('docgen returned an OCR result without fields', DocgenException::UNAVAILABLE, false);
        }

        return OcrFields::fromArray($body);
    }

    /**
     * `POST /pdf/render`: self-contained HTML (fonts and images inline) to PDF bytes. `$variant` asks for an archival
     * variant docgen supports (`pdf/a-3b`); null is a plain PDF.
     */
    public function renderPdf(string $html, ?string $variant = null): string
    {
        $body = ['html' => $html, 'base_url' => null] + ($variant === null ? [] : ['pdf_variant' => $variant]);
        $response = $this->send(
            fn (PendingRequest $r): Response => $r->accept('application/pdf')->post('/pdf/render', $body),
            (int) config('dentlegal.docgen.pdf_timeout'),
        );
        $pdf = $response->body();
        if (! str_starts_with($pdf, '%PDF-')) {
            throw new DocgenException('docgen returned something other than a PDF', DocgenException::UNAVAILABLE, false);
        }

        return $pdf;
    }

    /**
     * `GET /health`. A caller that only shows a status (the portal's settings page) passes a short `$timeout`, which
     * also caps the connect timeout.
     *
     * @return array<string, mixed>
     */
    public function health(?int $timeout = null): array
    {
        return (array) $this->send(fn (PendingRequest $r): Response => $r->get('/health'), $timeout)->json();
    }

    /** @param callable(PendingRequest): Response $call */
    private function send(callable $call, ?int $timeout = null, bool $unreadableOnClientError = false): Response
    {
        $cfg = (array) config('dentlegal.docgen');
        $request = Http::baseUrl((string) $cfg['url'])
            ->withHeaders(['X-Docgen-Token' => (string) $cfg['token']])
            ->acceptJson()
            ->connectTimeout(min((int) $cfg['connect_timeout'], $timeout ?? PHP_INT_MAX))
            ->timeout($timeout ?? (int) $cfg['timeout']);

        try {
            $response = $call($request);
        } catch (ConnectionException $e) {
            // Unreachable, or no answer in time: both may pass, so both may be retried.
            throw new DocgenException('docgen unreachable or timed out', DocgenException::UNAVAILABLE, true, $e);
        }

        if ($response->successful()) {
            return $response;
        }
        $status = $response->status();
        // docgen answers 4xx (400, 413, 415, 422) when it cannot use the image itself; a token or route problem is ours.
        if ($unreadableOnClientError && $response->clientError() && ! in_array($status, [401, 403, 404, 405, 429], true)) {
            throw new DocgenException("docgen refused the image ({$status})", DocgenException::UNREADABLE_IMAGE, false);
        }

        throw new DocgenException("docgen answered {$status}", DocgenException::UNAVAILABLE, $response->serverError() || $status === 429);
    }
}
