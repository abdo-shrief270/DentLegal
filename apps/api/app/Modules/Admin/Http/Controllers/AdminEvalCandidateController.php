<?php

declare(strict_types=1);

namespace App\Modules\Admin\Http\Controllers;

use App\Modules\Admin\Models\EvalCandidate;
use App\Modules\Audit\AuditLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

/**
 * «أسئلة التقييم»: synthetic eval questions written from poorly rated answers, exported as YAML items for
 * tests/eval/datasets (run with `python -m app.eval run --set feedback_v1 --route consult`).
 */
final class AdminEvalCandidateController
{
    public function index(): JsonResponse
    {
        return response()->json(['data' => EvalCandidate::query()->orderByDesc('created_at')->limit(500)->get()->map(self::row(...))]);
    }

    public function store(Request $request, AuditLogger $audit): JsonResponse
    {
        $data = $request->validate([
            'rating_id' => ['nullable', 'uuid', 'exists:ratings,id'],
            'topic' => ['nullable', 'string', 'max:60'],
            'question' => ['required', 'string', 'min:10', 'max:600'],
            'answerable' => ['required', 'boolean'],
            'gold' => ['array', 'max:5'],
            'gold.*.source' => ['required', 'string', 'max:20', 'regex:/^[A-Z][A-Z0-9_]*$/'],
            'gold.*.article' => ['nullable', 'integer', 'min:1', 'max:999'],
            'gold.*.paragraph' => ['nullable', 'string', 'max:20'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);
        $gold = array_map(fn (array $g): array => array_filter(
            ['source' => $g['source'], 'article' => $g['article'] ?? null, 'paragraph' => $g['paragraph'] ?? null], fn ($v) => $v !== null && $v !== '',
        ), $data['gold'] ?? []);
        $candidate = EvalCandidate::query()->create([...$data, 'topic' => $data['topic'] ?? '', 'gold' => $gold, 'created_by' => $request->user()?->getAuthIdentifier()]);
        $audit->record('eval.candidate_added', $request->user(), $candidate);

        return response()->json(['data' => self::row($candidate)], 201);
    }

    public function destroy(string $id): Response
    {
        EvalCandidate::query()->whereKey($id)->delete();

        return response()->noContent();
    }

    /** YAML in the tests/eval/datasets format (kind consult, verified false until the lawyer checks the gold). */
    public function export(): Response
    {
        $lines = [
            '# Consultant eval items written by admins from poorly rated answers. Synthetic questions only.',
            '# Gold is the admin\'s reading until the lawyer verifies it (S8.2).',
            'kind: consult',
            'verified: false',
            'items:',
        ];
        foreach (EvalCandidate::query()->orderBy('created_at')->get()->values() as $i => $c) {
            $gold = implode(', ', array_map(fn (array $g): string => '{'.implode(', ', array_map(
                fn (string $k, mixed $v): string => $k.': '.(is_int($v) ? $v : self::quote((string) $v)), array_keys($g), $g,
            )).'}', $c->gold));
            array_push($lines,
                sprintf('  - id: f%02d', $i + 1),
                '    topic: '.self::quote($c->topic === '' ? 'feedback' : $c->topic),
                '    question: '.self::quote($c->question),
                '    answerable: '.($c->answerable ? 'true' : 'false'),
                "    gold: [{$gold}]",
            );
        }

        return response(implode("\n", $lines)."\n", 200, [
            'Content-Type' => 'application/yaml; charset=utf-8',
            'Content-Disposition' => 'attachment; filename="feedback_v1.yaml"',
        ]);
    }

    /** @return array<string, mixed> */
    private static function row(EvalCandidate $c): array
    {
        return ['id' => $c->id, 'rating_id' => $c->rating_id, 'topic' => $c->topic, 'question' => $c->question, 'answerable' => $c->answerable,
            'gold' => $c->gold, 'notes' => $c->notes, 'created_at' => $c->created_at->toIso8601ZuluString()];
    }

    private static function quote(string $v): string
    {
        return json_encode($v, JSON_UNESCAPED_UNICODE) ?: '""'; // a JSON string is a valid YAML scalar
    }
}
