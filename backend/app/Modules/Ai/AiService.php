<?php

declare(strict_types=1);

namespace App\Modules\Ai;

/**
 * Port to ai-svc, the Python service that does OCR, PII masking, embeddings, hybrid retrieval, Claude calls
 * and citation verification (PROJECT1_PLAN.md §2.3 D1, §4.5). Laravel never calls Anthropic directly.
 */
interface AiService
{
    /**
     * Hybrid retrieval (dense + full text + trigram, fused with RRF, reranked) over active chunks.
     *
     * @param  array{source_codes?: list<string>, article_no?: int}  $filters
     * @return list<RetrievedChunk>
     */
    public function retrieve(string $query, int $topK = 8, array $filters = []): array;

    /**
     * Full PII masking (patterns + label heuristics + Arabic NER). Fails closed: throws instead of returning unmasked text.
     *
     * @param  list<string>  $texts
     * @param  list<string>  $allowlist  authority names and facility to keep
     * @param  array<string, mixed>|null  $placeholderState  from the previous call for the same case
     * @param  array{name: string|null, license_no: string|null}|null  $dentist  replaced by {{DENTIST_NAME}} / {{DENTIST_LICENSE}}
     */
    public function mask(array $texts, array $allowlist = [], ?array $placeholderState = null, ?array $dentist = null): MaskedTexts;

    /**
     * Consultant answer for a masked question, with the last answered turns as context.
     *
     * @param  list<array{question: string, answer: string}>  $history
     * @param  (callable(string): void)|null  $onPartial  receives the answer text written so far while Claude writes it
     * @param  array{facts: string, analysis_summary: string, source_chunk_ids: list<int>}|null  $case  a follow-up on an analysed case
     * @return array<string, mixed> {status, answer, sources, run}
     */
    public function consult(string $maskedQuestion, array $history = [], ?float $budgetUsd = null, ?callable $onPartial = null, ?array $case = null): array;

    /**
     * Case analysis from a masked bundle. Long-running: call from a queued job.
     *
     * @param  array<string, mixed>  $case  masked case fields (facts already masked)
     * @param  list<array<string, mixed>>  $documents  masked documents with pages
     * @return array<string, mixed> {status, analysis, sources, source_chunk_ids, run}
     */
    public function analyzeCase(array $case, array $documents, ?float $budgetUsd = null): array;

    /**
     * Formal draft from the same bundle plus the analysis (its `raw` form) and the analysis's source chunk ids.
     *
     * @param  array<string, mixed>  $case
     * @param  list<array<string, mixed>>  $documents
     * @param  array<string, mixed>  $analysis
     * @param  list<int>  $sourceChunkIds
     * @return array<string, mixed> {status, draft, sources, run}
     */
    public function draftCase(array $case, array $documents, array $analysis, array $sourceChunkIds, ?float $budgetUsd = null, string $responseType = 'general'): array;

    /**
     * A case document (PDF, JPEG, PNG) → masked text per page (raw text never leaves ai-svc), OCR confidence,
     * low-quality flags and the case's updated placeholder state.
     *
     * @param  array{allowlist?: list<string>, dentist?: array{name: string|null, license_no: string|null}|null, placeholder_state?: array<string, mixed>|null}  $options
     * @return array<string, mixed> {mime, page_count, pages[{page_no, text, method, confidence, low_quality}], ocr_confidence, low_quality, entity_counts, placeholder_state}
     */
    public function extractDocument(string $contents, string $filename, array $options = []): array;

    /**
     * A public regulatory source (PDF) → chunks written with status `review` for that version. Long-running.
     *
     * @param  array{version_id: string, source_code: string, source_title: string, version_label: string, mode?: string}  $options
     * @return array<string, mixed> {chunk_count, chunks_by_type, extraction_method, pages, warnings, preview, transcription}
     */
    public function ingestSource(string $contents, array $options): array;

    /** @return array{status: string, models: array<string, bool>, db: bool} */
    public function health(): array;

    /**
     * The eval datasets ai-svc ships (synthetic), the routes each fits and the §5.14 metric targets.
     *
     * @return array{sets: list<array{name: string, kind: string, verified: bool, items: int, routes: list<string>}>, targets: array<string, array{target: float, higher_is_better: bool}>, tolerance: float}
     */
    public function evalSets(): array;

    /**
     * One eval run (a set, or inline consultant `items`, through one route). Long-running: call from a queued job.
     * Runs that call Claude carry `max_cost_usd`, which the run never passes.
     *
     * @param  array<string, mixed>  $payload  {set|items, route, llm?, limit?, max_cost_usd?}
     * @param  callable(int, int, float): void  $onProgress  items done, items in the run, USD spent so far
     * @return array<string, mixed> {summary, verified, model, effort, items, notes, report}
     */
    public function runEval(array $payload, callable $onProgress): array;

    /**
     * Two runs' summaries → each metric side by side with its target, the regressions of B against A, the cost ratio.
     *
     * @param  array<string, mixed>  $before
     * @param  array<string, mixed>  $after
     * @return array<string, mixed> {rows, regressions, b_is_worse, cost_ratio}
     */
    public function compareEvals(array $before, array $after): array;
}
