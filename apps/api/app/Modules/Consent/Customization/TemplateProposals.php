<?php

declare(strict_types=1);

namespace App\Modules\Consent\Customization;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ProposalStatus;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\TemplateChangeProposal;
use App\Modules\Consent\Models\TemplateChangeProposalItem;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;

/**
 * Proposed library changes (docs/dental-consent-api.md §10, plan §6.4): a doctor submits customised blocks of a
 * consent; the portal admin accepts them into a new **draft** version of the template, or rejects them. Nothing here
 * publishes anything, and published versions are never written to.
 *
 * The proposed text is section text in template form: where the doctor only appended, it is the template's own text
 * (placeholders intact) plus the appended text; where the doctor replaced it, the values the composer filled into
 * that section are turned back into their `{{placeholder}}`, so no tooth, area or patient value travels to the
 * library from the composed text.
 */
final class TemplateProposals
{
    public function __construct(
        private readonly ConsentEvents $events,
        private readonly TemplateLibrary $library,
        private readonly AuditLogger $audit,
    ) {}

    /** @param list<string> $blockKeys */
    public function submit(ConsentDirectory $consents, string $id, array $blockKeys, ?string $note): TemplateChangeProposal
    {
        $scope = $consents->scope;
        $record = $consents->query()->whereKey($id)->first() ?? throw new ModelNotFoundException;
        $current = ConsentCustomization::query()->where('consent_id', $record->id)->where('is_current', true)->firstOrFail();
        $first = ConsentCustomization::query()->where('consent_id', $record->id)->where('revision_no', 1)->firstOrFail();
        $currentByKey = self::byKey($current->content);
        $firstByKey = self::byKey($first->content);

        $errors = FieldErrors::make();
        $items = [];
        $templateIds = [];
        $versionId = null;
        foreach ($blockKeys as $i => $key) {
            $block = $currentByKey[$key] ?? null;
            if ($block === null) {
                $errors->add("block_keys.{$i}", 'not_found', 'هذا القسم غير موجود في النسخة الحالية من الإقرار.');

                continue;
            }
            $sectionId = $block['source']['section_id'] ?? null;
            $section = is_string($sectionId) ? TemplateSection::query()->find($sectionId) : null;
            if ($section === null || ! isset($firstByKey[$key])) {
                $errors->add("block_keys.{$i}", 'not_proposable', 'يمكن اقتراح تعديلات على أقسام النموذج فقط، لا على الأقسام المضافة.');

                continue;
            }
            $changed = false;
            foreach (['ar', 'en'] as $lang) {
                $composed = (string) ($firstByKey[$key]['body_'.$lang] ?? '');
                $now = (string) ($block['body_'.$lang] ?? '');
                if ($now === $composed) {
                    continue;
                }
                $changed = true;
                $raw = $lang === 'ar' ? $section->body_ar : $section->body_en;
                $items[] = [
                    'block_key' => $key, 'section_id' => $section->id, 'section_ordinal' => $section->ordinal,
                    'section_type' => $section->section_type, 'lang' => $lang,
                    'original_text' => $raw, 'proposed_text' => self::templateForm($raw, $composed, $now),
                ];
            }
            if (! $changed) {
                $errors->add("block_keys.{$i}", 'unchanged', 'نص هذا القسم مطابق لنص النموذج، فلا يوجد تعديل لاقتراحه.');

                continue;
            }
            $templateIds[(string) $block['source']['template_id']] = true;
            $versionId ??= (string) $block['source']['version_id'];
        }
        if (count($templateIds) > 1) {
            $errors->add('block_keys', 'mixed_templates', 'اقترح تعديلات على نموذج واحد في كل مرة.');
        }
        $errors->throwIfAny();

        return DB::transaction(function () use ($record, $scope, $items, $templateIds, $versionId, $note): TemplateChangeProposal {
            $proposal = TemplateChangeProposal::query()->create([
                'consent_id' => $record->id, 'template_id' => array_key_first($templateIds), 'version_id' => $versionId,
                'reason' => $note, 'proposed_by' => $scope->user->id, 'status' => ProposalStatus::Pending,
            ]);
            foreach ($items as $n => $item) {
                TemplateChangeProposalItem::query()->create(['proposal_id' => $proposal->id, 'ordinal' => $n + 1, ...$item]);
            }
            $this->events->record($record, ConsentEventType::ProposalSubmitted, $scope->user, $scope->role->value, [
                'proposal_id' => $proposal->id, 'template_id' => $proposal->template_id, 'items_count' => count($items),
            ]);

            return $proposal;
        });
    }

    /**
     * A new draft version of the template, copied from its latest version, with the proposed text in the matching
     * sections (same ordinal and type). 409 `version_draft_exists` while a draft exists, `proposal_outdated` when a
     * section no longer matches; nothing is created then.
     *
     * @return array{0: TemplateChangeProposal, 1: list<array{field: string, code: string, message: string}>}
     */
    public function accept(string $id, ?string $note, User $admin): array
    {
        return DB::transaction(function () use ($id, $note, $admin): array {
            $proposal = $this->lockPending($id);
            $template = ConsentTemplate::query()->findOrFail($proposal->template_id);
            $draft = $this->library->newVersion($template);
            $sections = TemplateSection::query()->where('version_id', $draft->id)->orderBy('ordinal')->get()->values();

            $data = [];
            foreach ($sections as $s) {
                $data[$s->ordinal] = ['ar' => $s->body_ar, 'en' => $s->body_en, 'section' => $s];
            }
            foreach ($proposal->items as $item) {
                $target = $data[$item->section_ordinal] ?? null;
                if ($target === null || $target['section']->section_type !== $item->section_type) {
                    throw new ApiException(409, 'proposal_outdated', 'تغيّرت أقسام النموذج منذ هذا الاقتراح؛ طبّقه يدويًا في المحرر.', ['block_key' => $item->block_key]);
                }
                $data[$item->section_ordinal][$item->lang->value] = $item->proposed_text;
            }

            $problems = [];
            $list = [];
            foreach (array_values($data) as $i => $row) {
                $s = SectionData::fromModel($row['section']);
                $list[] = new SectionData($s->type, $s->condition, $s->dedupeKey, $s->editPolicy, $s->mandatory, $s->reviewOnChange, $row['ar'], $row['en']);
                foreach (['ar' => $row['ar'], 'en' => $row['en']] as $lang => $body) {
                    foreach (ContentRules::body($body, $lang)['errors'] as $e) {
                        $problems[] = ['field' => "sections.{$i}.body_{$lang}", 'code' => $e['code'], 'message' => $e['message']];
                    }
                }
            }
            $this->library->replaceSections($draft, $list);

            $proposal->update([
                'status' => ProposalStatus::Accepted, 'decided_by' => $admin->id, 'decided_at' => now(),
                'decision_note' => $note, 'result_version_id' => $draft->id,
            ]);
            $this->audit->record('dc.proposal_accepted', $admin, $proposal, ['template_id' => $template->id, 'version_id' => $draft->id]);

            return [$proposal->refresh(), $problems];
        });
    }

    public function reject(string $id, ?string $note, User $admin): TemplateChangeProposal
    {
        return DB::transaction(function () use ($id, $note, $admin): TemplateChangeProposal {
            $proposal = $this->lockPending($id);
            $proposal->update(['status' => ProposalStatus::Rejected, 'decided_by' => $admin->id, 'decided_at' => now(), 'decision_note' => $note]);
            $this->audit->record('dc.proposal_rejected', $admin, $proposal, ['template_id' => $proposal->template_id]);

            return $proposal->refresh();
        });
    }

    private function lockPending(string $id): TemplateChangeProposal
    {
        $proposal = TemplateChangeProposal::query()->lockForUpdate()->findOrFail($id);
        if ($proposal->status !== ProposalStatus::Pending) {
            throw new ApiException(409, 'proposal_not_pending', 'تم البت في هذا الاقتراح من قبل.', ['status' => $proposal->status->value]);
        }

        return $proposal;
    }

    /**
     * The proposed text in template form. `raw` is the section's template text, `composed` the same text as the
     * composer filled it (revision 1), `now` the consent's current text.
     */
    public static function templateForm(string $raw, string $composed, string $now): string
    {
        $values = self::filledValues($raw, $composed);
        if (str_starts_with($now, $composed)) {
            return $raw.self::unfill(substr($now, strlen($composed)), $values);
        }

        return self::unfill($now, $values);
    }

    /**
     * The value the composer put in place of each placeholder of `raw`, read back from `composed`. A placeholder left
     * unfilled (it still reads `{{name}}`) has no value.
     *
     * @return array<string, string> name => value
     */
    public static function filledValues(string $raw, string $composed): array
    {
        $parts = preg_split('/\{\{\s*([^{}]*?)\s*\}\}/u', $raw, -1, PREG_SPLIT_DELIM_CAPTURE);
        if ($parts === false || count($parts) === 1) {
            return [];
        }
        $pattern = '';
        $names = [];
        foreach ($parts as $i => $part) {
            if ($i % 2 === 0) {
                $pattern .= preg_quote($part, '/');
            } else {
                $pattern .= '(.*?)';
                $names[] = $part;
            }
        }
        if (preg_match('/^'.$pattern.'$/su', $composed, $m) !== 1) {
            return [];
        }
        $values = [];
        foreach ($names as $n => $name) {
            $value = trim($m[$n + 1]);
            if ($value !== '' && $value !== '{{'.$name.'}}' && ! isset($values[$name])) {
                $values[$name] = $value;
            }
        }

        return $values;
    }

    /** @param array<string, string> $values */
    private static function unfill(string $text, array $values): string
    {
        uasort($values, fn (string $a, string $b): int => mb_strlen($b) <=> mb_strlen($a));
        foreach ($values as $name => $value) {
            $text = str_replace($value, '{{'.$name.'}}', $text);
        }

        return $text;
    }

    /**
     * @param  list<array<string, mixed>>  $blocks
     * @return array<string, array<string, mixed>>
     */
    private static function byKey(array $blocks): array
    {
        $out = [];
        foreach ($blocks as $b) {
            $out[(string) $b['key']] = $b;
        }

        return $out;
    }

    /** @return array<string, mixed> The proposal row of the admin list. */
    public static function summary(TemplateChangeProposal $p): array
    {
        return [
            'id' => $p->id,
            'status' => $p->status->value,
            'template' => $p->template === null ? null : ['id' => $p->template->id, 'code' => $p->template->code, 'title_ar' => $p->template->title_ar, 'title_en' => $p->template->title_en],
            'version' => $p->version === null ? null : ['id' => $p->version->id, 'version_no' => $p->version->version_no],
            'items_count' => array_key_exists('items_count', $p->getAttributes()) ? (int) $p->getAttribute('items_count') : $p->items->count(),
            'note' => $p->reason,
            'proposed_by' => ['id' => $p->proposed_by, 'name' => $p->proposer?->name],
            'created_at' => $p->created_at->toIso8601ZuluString(),
            'decided_by' => $p->decided_by === null ? null : ['id' => $p->decided_by, 'name' => $p->decider?->name],
            'decided_at' => $p->decided_at?->toIso8601ZuluString(),
            'decision_note' => $p->decision_note,
            'result_version_id' => $p->result_version_id,
        ];
    }

    /** @return array<string, mixed> The proposal with the original and proposed text of each section and language. */
    public static function detail(TemplateChangeProposal $p): array
    {
        return [
            ...self::summary($p),
            'items' => $p->items->map(fn (TemplateChangeProposalItem $i): array => [
                'block_key' => $i->block_key,
                'section_id' => $i->section_id,
                'section_ordinal' => $i->section_ordinal,
                'section_type' => $i->section_type->value,
                'lang' => $i->lang->value,
                'original_text' => $i->original_text,
                'proposed_text' => $i->proposed_text,
                'diff' => WordDiff::diff($i->original_text, $i->proposed_text),
            ])->values()->all(),
        ];
    }
}
