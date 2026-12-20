<?php

declare(strict_types=1);

namespace App\Modules\Pipeline\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Cases\Actions\TransitionCase;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Identity\Enums\ConsentType;
use App\Modules\Identity\Models\User;
use App\Modules\Pipeline\Models\Draft;
use App\Modules\Pipeline\Models\DraftVersion;
use App\Modules\Pipeline\Support\DraftGaps;
use App\Modules\Pipeline\Support\DraftRenderer;
use App\Support\Api\ApiException;
use App\Support\Masking\PatternMasker;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

final class DraftController
{
    /** The current draft (AI or approved), with placeholders filled for display. */
    public function show(DentalCase $case): JsonResponse
    {
        Gate::authorize('view', $case);
        /** @var Draft $draft */
        $draft = Draft::query()->where('case_id', $case->id)->firstOrFail();
        // The dentist sees the AI draft (with the gaps they filled) until a lawyer approves; lawyer work in progress
        // is not shown (§4.2).
        $version = $draft->status === 'approved'
            ? DraftVersion::query()->find($draft->approved_version_id)
            : DraftVersion::query()->where('draft_id', $draft->id)->whereIn('author_type', ['ai', 'dentist'])->orderByDesc('version_no')->first();
        abort_if($version === null, 404);
        $content = DraftRenderer::render($version->content_json, $case);

        return response()->json(['data' => [
            'draft_id' => $draft->id,
            'status' => $draft->status,
            'response_type' => $draft->response_type,
            'version' => [
                'id' => $version->id,
                'no' => $version->version_no,
                'author' => $version->author_type,
                'created_at' => $version->created_at->toIso8601ZuluString(),
                ...$content,
            ],
            'gaps' => DraftGaps::find($content),
            'can_fill_gaps' => self::canFillGaps($case, $draft),
            'approval' => $draft->approved_at ? ['approved_at' => $draft->approved_at->toIso8601ZuluString(), 'approved_by' => $draft->reviewer?->name] : null,
        ]]);
    }

    /**
     * «أكمل البيانات الناقصة»: the dentist fills the draft's «(…)» gaps before sending it for review. Each fill is a
     * new immutable `dentist` version the lawyer then starts from.
     */
    public function fillGaps(Request $request, DentalCase $case, PatternMasker $masker, AuditLogger $audit): JsonResponse
    {
        Gate::authorize('update', $case);
        $data = $request->validate([
            'fills' => ['required', 'array', 'min:1', 'max:100'],
            'fills.*.field' => ['required', 'string', 'max:60'],
            'fills.*.index' => ['required', 'integer', 'min:0'],
            'fills.*.value' => ['present', 'nullable', 'string', 'max:'.DraftGaps::MAX_VALUE],
        ]);
        /** @var User $user */
        $user = $request->user();
        $fills = array_map(fn (array $f): array => ['field' => (string) $f['field'], 'index' => (int) $f['index'], 'value' => (string) ($f['value'] ?? '')], $data['fills']);

        DB::transaction(function () use ($case, $user, $fills, $masker, $audit): void {
            $draft = Draft::query()->where('case_id', $case->id)->lockForUpdate()->firstOrFail();
            if (! self::canFillGaps($case->refresh(), $draft)) {
                throw ApiException::invalidState('تُكمَل البيانات الناقصة قبل إرسال المسودة للمراجعة فقط.');
            }
            /** @var DraftVersion $current */
            $current = DraftVersion::query()->findOrFail($draft->current_version_id);
            $content = DraftGaps::fill($current->content_json, $fills, $masker);
            if ($content === $current->content_json) {
                return;
            }
            $version = DraftVersion::query()->create([
                'draft_id' => $draft->id, 'version_no' => $current->version_no + 1, 'author_type' => 'dentist', 'author_id' => $user->id,
                'content_json' => $content, 'change_note' => 'أكمل الطبيب البيانات الناقصة',
            ]);
            $draft->update(['current_version_id' => $version->id]);
            $audit->record('draft.gaps_filled', $user, $draft, ['case_id' => $case->id, 'gaps' => count($fills)]);
        });

        return $this->show($case);
    }

    private static function canFillGaps(DentalCase $case, Draft $draft): bool
    {
        return $case->status === CaseStatus::AiReady && $draft->status === 'ai_generated';
    }

    /** «إرسال للمراجعة القانونية»: ai_ready → lawyer_review. Requires the lawyer-access consent. */
    public function submitReview(Request $request, DentalCase $case, TransitionCase $transition, AuditLogger $audit): JsonResponse
    {
        Gate::authorize('update', $case);
        /** @var User $user */
        $user = $request->user();
        if (! $user->hasConsent(ConsentType::LawyerAccess)) {
            throw ApiException::forbidden('consent_required', 'يلزم الموافقة على اطلاع المحامي على القضية قبل الإرسال.');
        }
        $updated = DB::transaction(function () use ($case, $transition, $audit, $user): DentalCase {
            $draft = Draft::query()->where('case_id', $case->id)->lockForUpdate()->first()
                ?? throw ApiException::invalidState('لا توجد مسودة لإرسالها.');
            $updated = $transition($case, CaseStatus::LawyerReview);
            $draft->update(['status' => 'in_review']);
            $audit->record('draft.submitted_for_review', $user, $draft, ['case_id' => $case->id]);

            return $updated;
        });

        return response()->json(['data' => ['status' => $updated->status->value, 'submitted_for_review_at' => $updated->submitted_for_review_at?->toIso8601ZuluString()]]);
    }
}
