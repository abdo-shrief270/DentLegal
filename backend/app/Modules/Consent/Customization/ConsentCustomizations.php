<?php

declare(strict_types=1);

namespace App\Modules\Consent\Customization;

use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Consent\Models\ConsentContentChange;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Records\PreviewConsent;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;

/**
 * Customisation of one consent's text (docs/dental-consent-api.md §10, plan §6.4): numbered revisions in
 * `consent_customizations`, exactly one current, each applied change recorded in `consent_content_changes`.
 * The template versions are never written to.
 *
 * Writes run in one transaction that locks the consent row first (the same lock the event chain takes), then checks
 * that the record is a draft and that `base_revision_no` is still the current revision: two writers from the same
 * base serialise on the lock and the second gets 409 `revision_conflict`. The partial unique index on `is_current`
 * is the database's own guarantee behind it.
 */
final class ConsentCustomizations
{
    public function __construct(private readonly ConsentEvents $events, private readonly PreviewConsent $preview) {}

    /** @return list<array<string, mixed>> */
    public function list(ConsentDirectory $consents, string $id): array
    {
        $record = $consents->query()->whereKey($id)->first() ?? throw new ModelNotFoundException;

        return ConsentCustomization::query()->where('consent_id', $record->id)->with('author:id,name')->withCount('changes')
            ->orderBy('revision_no')->get()
            ->map(fn (ConsentCustomization $r): array => [
                'revision_no' => $r->revision_no,
                'mode' => $r->mode->value,
                'author' => ['id' => $r->author_id, 'name' => $r->author?->name],
                'created_at' => $r->created_at->toIso8601ZuluString(),
                'is_current' => $r->is_current,
                'changes_count' => (int) $r->getAttribute('changes_count'),
            ])->values()->all();
    }

    /**
     * Applies the changes to the base revision and stores the result as the next revision.
     *
     * @param  list<array<string, mixed>>  $changes
     * @return array{revision_no: int, document: array<string, mixed>, warnings: list<array{key: string, code: string, message: string}>}
     */
    public function customise(ConsentDirectory $consents, string $id, int $baseRevisionNo, CustomizationMode $mode, array $changes): array
    {
        $scope = $consents->scope;

        return DB::transaction(function () use ($consents, $id, $baseRevisionNo, $mode, $changes, $scope): array {
            [$record, $current] = $this->lockDraft($consents, $id, $baseRevisionNo);
            $applied = ChangeApplier::apply($current->content, $changes, $mode, $this->nextAddition($record));
            if ($applied->failed()) {
                throw new ApiException(422, $applied->errors[0]['code'], 'تعذّر تطبيق التعديلات: راجع الأقسام المشار إليها.', ['changes' => $applied->errors]);
            }

            $revision = $this->store($record, $current, $mode, $applied->blocks, $scope->user->id);
            foreach ($applied->rows as $row) {
                ConsentContentChange::query()->create(['customization_id' => $revision->id, ...$row]);
            }
            $this->events->record($record, ConsentEventType::Customised, $scope->user, $scope->role->value, [
                'revision_no' => $revision->revision_no, 'base_revision_no' => $current->revision_no,
                'mode' => $mode->value, 'changes_count' => count($applied->rows), 'review_flagged' => $applied->reviewKeys !== [],
            ]);

            return [
                'revision_no' => $revision->revision_no,
                'document' => $this->preview->document($record, $revision),
                'warnings' => array_map(fn (string $key): array => [
                    'key' => $key, 'code' => 'review_on_change',
                    'message' => 'هذا القسم يُراجَع عند تعديله: سيظهر التعديل لفريق المكتبة، ولا يمنع التوقيع.',
                ], $applied->reviewKeys),
            ];
        });
    }

    /**
     * A new revision equal to revision 1, the composed template text. Nothing is erased: earlier revisions stay.
     *
     * @return array{revision_no: int, document: array<string, mixed>, warnings: list<array{key: string, code: string, message: string}>}
     */
    public function reset(ConsentDirectory $consents, string $id, ?int $baseRevisionNo): array
    {
        $scope = $consents->scope;

        return DB::transaction(function () use ($consents, $id, $baseRevisionNo, $scope): array {
            [$record, $current] = $this->lockDraft($consents, $id, $baseRevisionNo);
            $first = ConsentCustomization::query()->where('consent_id', $record->id)->where('revision_no', 1)->firstOrFail();
            $revision = $this->store($record, $current, CustomizationMode::SavedVersion, $first->content, $scope->user->id);
            $this->events->record($record, ConsentEventType::CustomizationReset, $scope->user, $scope->role->value, [
                'revision_no' => $revision->revision_no, 'base_revision_no' => $current->revision_no,
            ]);

            return ['revision_no' => $revision->revision_no, 'document' => $this->preview->document($record, $revision), 'warnings' => []];
        });
    }

    /**
     * Word-level diff per block and language between two revisions, and the recorded changes between them.
     *
     * @return array{blocks: list<array<string, mixed>>, changes: list<array<string, mixed>>}
     */
    public function diff(ConsentDirectory $consents, string $id, ?int $from, ?int $to): array
    {
        $record = $consents->query()->whereKey($id)->first() ?? throw new ModelNotFoundException;
        $revisions = ConsentCustomization::query()->where('consent_id', $record->id)->with('author:id,name')->get()->keyBy('revision_no');
        $current = $revisions->first(fn (ConsentCustomization $r): bool => $r->is_current) ?? throw new ModelNotFoundException;
        $from ??= 1;
        $to ??= $current->revision_no;
        $errors = FieldErrors::make();
        foreach (['from' => $from, 'to' => $to] as $field => $no) {
            if (! $revisions->has($no)) {
                $errors->add($field, 'not_found', 'لا توجد نسخة بهذا الرقم لهذا الإقرار.');
            }
        }
        $errors->throwIfAny();

        /** @var ConsentCustomization $old */
        $old = $revisions->get($from);
        /** @var ConsentCustomization $new */
        $new = $revisions->get($to);
        $low = min($from, $to);
        $high = max($from, $to);
        $ids = $revisions->filter(fn (ConsentCustomization $r): bool => $r->revision_no > $low && $r->revision_no <= $high)->pluck('id');
        $byId = $revisions->keyBy('id');
        $changes = ConsentContentChange::query()->whereIn('customization_id', $ids)->orderBy('created_at')->orderBy('id')->get()
            ->sortBy(fn (ConsentContentChange $c): int => $byId[$c->customization_id]->revision_no)
            ->map(function (ConsentContentChange $c) use ($byId): array {
                $revision = $byId[$c->customization_id];

                return [
                    'revision_no' => $revision->revision_no,
                    'key' => $c->section_ref,
                    'lang' => $c->lang->value,
                    'type' => $c->change_type->value,
                    'original_text' => $c->original_text,
                    'new_text' => $c->new_text,
                    'reason' => $c->reason,
                    'review_flag' => $c->review_flag,
                    'author' => ['id' => $revision->author_id, 'name' => $revision->author?->name],
                    'created_at' => $c->created_at->toIso8601ZuluString(),
                ];
            })->values()->all();

        return ['blocks' => self::blockDiff($old->content, $new->content), 'changes' => $changes];
    }

    /**
     * @param  list<array<string, mixed>>  $old
     * @param  list<array<string, mixed>>  $new
     * @return list<array{key: string, lang: string, status: string, ops: list<array{op: string, text: string}>}>
     */
    public static function blockDiff(array $old, array $new): array
    {
        $oldByKey = [];
        foreach ($old as $b) {
            $oldByKey[(string) $b['key']] = $b;
        }
        $newByKey = [];
        foreach ($new as $b) {
            $newByKey[(string) $b['key']] = $b;
        }

        // The new order, with each removed block placed after the block it followed in the old revision.
        $keys = array_keys($newByKey);
        $after = null;
        foreach (array_keys($oldByKey) as $key) {
            if (! isset($newByKey[$key])) {
                $pos = $after === null ? 0 : (int) array_search($after, $keys, true) + 1;
                array_splice($keys, $pos, 0, [$key]);
            }
            $after = $key;
        }

        $out = [];
        foreach ($keys as $key) {
            $status = match (true) {
                ! isset($oldByKey[$key]) => 'added',
                ! isset($newByKey[$key]) => 'removed',
                default => 'modified',
            };
            foreach (['ar', 'en'] as $lang) {
                $a = (string) ($oldByKey[$key]['body_'.$lang] ?? '');
                $b = (string) ($newByKey[$key]['body_'.$lang] ?? '');
                if ($a !== $b) {
                    $out[] = ['key' => $key, 'lang' => $lang, 'status' => $status, 'ops' => WordDiff::diff($a, $b)];
                }
            }
        }

        return $out;
    }

    /**
     * The locked record and its current revision, once the record is a draft and the base is current.
     *
     * @return array{0: ConsentRecord, 1: ConsentCustomization}
     */
    private function lockDraft(ConsentDirectory $consents, string $id, ?int $baseRevisionNo): array
    {
        $record = $consents->query()->whereKey($id)->lockForUpdate()->first() ?? throw new ModelNotFoundException;
        if ($record->status !== ConsentStatus::Draft) {
            throw new ApiException(409, 'consent_not_draft', 'لا يمكن تعديل نص الإقرار بعد خروجه من حالة المسودة.', ['status' => $record->status->value]);
        }
        $current = ConsentCustomization::query()->where('consent_id', $record->id)->where('is_current', true)->lockForUpdate()->firstOrFail();
        if ($baseRevisionNo !== null && $baseRevisionNo !== $current->revision_no) {
            throw new ApiException(409, 'revision_conflict', 'تغيّر نص الإقرار منذ فتحته. حدّث الصفحة ثم أعد التعديل.', ['current_revision_no' => $current->revision_no]);
        }

        return [$record, $current];
    }

    /** @param list<array<string, mixed>> $content */
    private function store(ConsentRecord $record, ConsentCustomization $current, CustomizationMode $mode, array $content, string $authorId): ConsentCustomization
    {
        $next = (int) ConsentCustomization::query()->where('consent_id', $record->id)->max('revision_no') + 1;
        // The old one first: the partial unique index allows one current revision per consent at any moment.
        $current->update(['is_current' => false]);
        $revision = ConsentCustomization::query()->create([
            'consent_id' => $record->id, 'revision_no' => $next, 'mode' => $mode,
            'author_id' => $authorId, 'content' => $content, 'is_current' => true,
        ]);
        $record->touch();

        return $revision;
    }

    /** One more than the highest `x<n>` any revision of this consent used, so an addition's key is never reused. */
    private function nextAddition(ConsentRecord $record): int
    {
        $max = 0;
        foreach (ConsentCustomization::query()->where('consent_id', $record->id)->pluck('content') as $content) {
            foreach ((array) $content as $block) {
                $key = is_array($block) ? (string) ($block['key'] ?? '') : '';
                if (ChangeApplier::isAddition($key)) {
                    $max = max($max, (int) substr($key, 1));
                }
            }
        }

        return $max + 1;
    }
}
