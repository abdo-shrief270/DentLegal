<?php

declare(strict_types=1);

namespace App\Modules\Ai;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\RequestException;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;

/**
 * HTTP adapter for ai-svc on the private Docker network. Authenticated with a shared service token.
 * Retries connection failures and 5xx with backoff; 4xx are reported immediately as non-retryable.
 * Request and response bodies are never logged (they may hold case text).
 */
final class HttpAiService implements AiService
{
    public function retrieve(string $query, int $topK = 8, array $filters = []): array
    {
        $body = $this->post('/v1/retrieve', ['query' => $query, 'top_k' => $topK, 'filters' => (object) $filters]);

        return array_map(RetrievedChunk::fromArray(...), $body['chunks'] ?? []);
    }

    /**
     * @param  list<string>  $texts
     * @param  list<string>  $allowlist
     * @param  array<string, mixed>|null  $placeholderState
     * @param  array{name: string|null, license_no: string|null}|null  $dentist
     */
    public function mask(array $texts, array $allowlist = [], ?array $placeholderState = null, ?array $dentist = null): MaskedTexts
    {
        $body = $this->post('/v1/mask', ['texts' => $texts, 'allowlist' => $allowlist, 'placeholder_state' => $placeholderState, 'dentist' => $dentist]);
        if (! isset($body['masked']) || count($body['masked']) !== count($texts)) {
            throw new AiServiceException('ai-svc returned an incomplete masking result', 'masking_failed', false);
        }

        return new MaskedTexts($body['masked'], $body['entity_counts'] ?? [], $body['placeholder_state'] ?? []);
    }

    public function consult(string $maskedQuestion, array $history = [], ?float $budgetUsd = null, ?callable $onPartial = null, ?array $case = null): array
    {
        $payload = [
            'question' => $maskedQuestion, 'history' => $history, 'budget_usd' => $budgetUsd,
            'llm' => AiSettings::for($case === null ? 'consult' : 'case_followup'),
            'case' => $case,
            'stream' => $onPartial !== null,
        ];
        $timeout = (int) config('dentlegal.ai_service.consult_timeout');
        if ($onPartial === null) {
            return $this->post('/v1/consult', $payload, $timeout);
        }

        return $this->streamed(fn (PendingRequest $r): Response => $r->withOptions(['stream' => true])->post('/v1/consult', $payload), $onPartial, $timeout);
    }

    public function analyzeCase(array $case, array $documents, ?float $budgetUsd = null): array
    {
        return $this->post('/v1/case/analyze', ['case' => $case, 'documents' => $documents, 'budget_usd' => $budgetUsd, 'llm' => AiSettings::for('case_analysis')], (int) config('dentlegal.ai_service.case_timeout'));
    }

    public function draftCase(array $case, array $documents, array $analysis, array $sourceChunkIds, ?float $budgetUsd = null, string $responseType = 'general'): array
    {
        return $this->post('/v1/case/draft', [
            'case' => $case, 'documents' => $documents, 'analysis' => $analysis, 'source_chunk_ids' => $sourceChunkIds, 'budget_usd' => $budgetUsd,
            'response_type' => $responseType,
            'llm' => AiSettings::for('case_draft'),
        ], (int) config('dentlegal.ai_service.case_timeout'));
    }

    public function extractDocument(string $contents, string $filename, array $options = []): array
    {
        return $this->send(
            fn (PendingRequest $r): Response => $r->attach('file', $contents, $filename)->post('/v1/extract', ['options' => json_encode((object) $options)]),
            (int) config('dentlegal.ai_service.extract_timeout'),
        );
    }

    public function ingestSource(string $contents, array $options): array
    {
        return $this->send(
            fn (PendingRequest $r): Response => $r->attach('file', $contents, 'source.pdf')->post('/v1/kb/ingest', ['options' => json_encode([...$options, 'llm' => AiSettings::for('kb_transcribe')])]),
            (int) config('dentlegal.ai_service.ingest_timeout'),
        );
    }

    public function health(): array
    {
        /** @var array{status: string, models: array<string, bool>, db: bool} $body */
        $body = $this->send(fn (PendingRequest $r): Response => $r->get('/v1/health'));

        return $body;
    }

    public function evalSets(): array
    {
        /** @var array{sets: list<array{name: string, kind: string, verified: bool, items: int, routes: list<string>}>, targets: array<string, array{target: float, higher_is_better: bool}>, tolerance: float} $body */
        $body = $this->send(fn (PendingRequest $r): Response => $r->get('/v1/eval/sets'));

        return $body;
    }

    public function runEval(array $payload, callable $onProgress): array
    {
        return $this->streamed(
            fn (PendingRequest $r): Response => $r->withOptions(['stream' => true])->post('/v1/eval/run', $payload),
            function (string $text) use ($onProgress): void {
                $p = json_decode($text, true);
                if (is_array($p)) {
                    $onProgress((int) ($p['done'] ?? 0), (int) ($p['total'] ?? 0), (float) ($p['cost_usd'] ?? 0));
                }
            },
            (int) config('dentlegal.ai_service.eval_timeout'),
        );
    }

    public function compareEvals(array $before, array $after): array
    {
        return $this->post('/v1/eval/compare', ['before' => $before, 'after' => $after]);
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    private function post(string $path, array $payload, ?int $timeout = null): array
    {
        return $this->send(fn (PendingRequest $r): Response => $r->post($path, $payload), $timeout);
    }

    /**
     * ai-svc answers NDJSON once Claude starts writing (`partial` lines, then `result` or `error`); before that, and
     * for refusals at the retrieval gate, a plain JSON body as without streaming.
     *
     * @param  callable(PendingRequest): Response  $call
     * @param  callable(string): void  $onPartial
     * @return array<string, mixed>
     */
    private function streamed(callable $call, callable $onPartial, int $timeout): array
    {
        $response = $this->response($call, $timeout);
        if (! str_starts_with((string) $response->header('Content-Type'), 'application/x-ndjson')) {
            return (array) $response->json();
        }

        $body = $response->toPsrResponse()->getBody();
        $buffer = '';
        while (true) {
            $eof = $body->eof();
            $buffer .= $eof ? '' : $body->read(8192);
            while (($pos = strpos($buffer, "\n")) !== false || ($eof && $buffer !== '')) {
                $line = $pos === false ? $buffer : substr($buffer, 0, $pos);
                $buffer = $pos === false ? '' : substr($buffer, $pos + 1);
                $event = json_decode($line, true);
                if (! is_array($event)) {
                    continue;
                }
                match ($event['type'] ?? null) {
                    'partial' => $onPartial((string) ($event['text'] ?? '')),
                    'result' => null,
                    'error' => throw new AiServiceException(
                        'ai-svc stream ended with '.($event['error']['code'] ?? 'an error'),
                        (string) ($event['error']['code'] ?? 'ai_unavailable'),
                        (bool) ($event['error']['retryable'] ?? false),
                        run: is_array($event['error']['run'] ?? null) ? $event['error']['run'] : [],
                    ),
                    default => null,
                };
                if (($event['type'] ?? null) === 'result') {
                    return (array) ($event['data'] ?? []);
                }
            }
            if ($eof) {
                throw new AiServiceException('ai-svc stream ended without a result', 'ai_unavailable', true);
            }
        }
    }

    /**
     * @param  callable(PendingRequest): Response  $call
     * @return array<string, mixed>
     */
    private function send(callable $call, ?int $timeout = null): array
    {
        return (array) $this->response($call, $timeout)->json();
    }

    /** The successful response; failures become AiServiceException. @param  callable(PendingRequest): Response  $call */
    private function response(callable $call, ?int $timeout = null): Response
    {
        $cfg = config('dentlegal.ai_service');
        $request = Http::baseUrl((string) $cfg['url'])
            ->withHeaders(['X-Service-Token' => (string) $cfg['token']])
            ->acceptJson()
            ->connectTimeout($cfg['connect_timeout'])
            ->timeout($timeout ?? $cfg['timeout'])
            ->retry(
                $cfg['retries'] + 1,
                fn (int $attempt): int => 200 * 2 ** ($attempt - 1),
                // A request that reached ai-svc and timed out waiting for the answer is not sent again: ai-svc keeps working
                // on it after we hang up, so a retry would run the same slow search twice at once on the same CPU.
                fn (\Throwable $e): bool => ($e instanceof ConnectionException && ! self::timedOutWaiting($e))
                    || ($e instanceof RequestException && $e->response->serverError()),
                throw: false,
            );

        try {
            $response = $call($request);
        } catch (ConnectionException $e) {
            if (self::timedOutWaiting($e)) {
                throw new AiServiceException('ai-svc did not answer in time', 'ai_timeout', false, $e);
            }
            throw new AiServiceException('ai-svc unreachable', previous: $e);
        }

        if ($response->failed()) {
            $code = (string) ($response->json('error.code') ?? 'ai_unavailable');
            $run = $response->json('error.run');
            throw new AiServiceException("ai-svc answered {$response->status()} ({$code})", $code, $response->serverError(), run: is_array($run) ? $run : [],
                detail: (string) ($response->json('error.message') ?? ''));
        }

        return $response;
    }

    /** cURL's read timeout ("Operation timed out after …"), as opposed to failing to connect or resolve. */
    private static function timedOutWaiting(ConnectionException $e): bool
    {
        return str_contains($e->getMessage(), 'Operation timed out');
    }
}
