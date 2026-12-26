<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Composition\Composer;
use App\Modules\Consent\Composition\Composition;
use App\Modules\Consent\Composition\PatientPlaceholders;
use App\Modules\Consent\Customization\ChangeApplier;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\ContentChangeType;
use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentContentChange;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\Patient;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;

/**
 * Records that follow a signed consent (docs/dental-consent-api.md §12.3, plan story C7.6): a withdrawal, an addendum
 * and a corrected consent. Each is a new `draft` record that then goes through preview, present, sign and finalise
 * like any other; finalising it is what moves the parent to `withdrawn` or `superseded` (§12.1), never this class.
 *
 * Every write locks the parent row first, so the status and the "one open withdrawal / correction" checks hold
 * against a concurrent request; partial unique indexes back them up in the database. The parent gets an event
 * (`withdrawal_created`, `addendum_created`, `correction_created`) with the child's id, the child its own `created`.
 */
final class LinkedConsents
{
    /** Kinds a withdrawal or an addendum may hang off. */
    private const LINKABLE = [ConsentKind::Treatment, ConsentKind::General, ConsentKind::Ga];

    /** Kinds a corrected consent may replace. */
    private const CORRECTABLE = [ConsentKind::Treatment, ConsentKind::General];

    /** The doctor's text: the first additions block of §10. */
    private const ADDITION_KEY = ChangeApplier::ADDITION_PREFIX.'1';

    /** Section types that close a document; the doctor's block `x1` goes before them. */
    private const CLOSING = [SectionType::PatientQuestions, SectionType::PatientAck, SectionType::DoctorAck, SectionType::Guardian, SectionType::General];

    public function __construct(
        private readonly Composer $composer,
        private readonly ConsentNumbers $numbers,
        private readonly ConsentEvents $events,
        private readonly CreateConsent $create,
    ) {}

    /** `POST /dc/consents/{consent}/withdrawal`: the reason, when given, becomes block `x1`. */
    public function withdrawal(ConsentDirectory $consents, string $parentId, ?string $reason): ConsentRecord
    {
        return $this->linked($consents, $parentId, ConsentKind::Withdrawal, $reason ?? '', '', null);
    }

    /** `POST /dc/consents/{consent}/addendum`: the text becomes block `x1`, the reason goes with its change rows. */
    public function addendum(ConsentDirectory $consents, string $parentId, string $textAr, string $textEn, string $reason): ConsentRecord
    {
        return $this->linked($consents, $parentId, ConsentKind::Addendum, $textAr, $textEn, $reason);
    }

    /**
     * `POST /dc/consents/{consent}/correction`: a new record for the same patient, composed like `POST /dc/consents`,
     * with its own number and episode (and its GA record when planned), and `supersedes_id` = the parent.
     */
    public function correction(ConsentDirectory $consents, string $parentId, NewConsent $new): ConsentRecord
    {
        $scope = $consents->scope;
        $id = DB::transaction(function () use ($consents, $parentId, $new, $scope): string {
            $parent = $this->lockParent($consents, $parentId, self::CORRECTABLE);
            $open = ConsentRecord::query()->where('supersedes_id', $parent->id)
                ->where('status', '!=', ConsentStatus::Declined->value)->value('id');
            if ($open !== null) {
                throw new ApiException(409, 'correction_exists', 'يوجد إقرار مصحّح لهذا الإقرار لم يكتمل بعد.', ['consent_id' => $open]);
            }

            $child = ($this->create)($consents, new NewConsent(
                $parent->patient_id, $new->kind, $new->generalTemplateId, $new->procedures, $new->localAnaesthesia,
                $new->radiography, $new->gaPlanned, $new->isMinor, $new->layout, $new->identitySource, $new->ocrJobId,
                $new->idDocumentChecked, supersedesId: $parent->id, department: $new->department, fields: $new->fields,
            ), null);
            $this->events->record($parent, ConsentEventType::CorrectionCreated, $scope->user, $scope->role->value, ['child_id' => $child->id]);

            return $child->id;
        });

        return $consents->findOrFail($id);
    }

    private function linked(ConsentDirectory $consents, string $parentId, ConsentKind $kind, string $textAr, string $textEn, ?string $reason): ConsentRecord
    {
        $scope = $consents->scope;
        $demo = Clinic::query()->whereKey($consents->clinicId())->where('is_demo', true)->exists();
        $id = DB::transaction(function () use ($consents, $parentId, $kind, $textAr, $textEn, $reason, $scope, $demo): string {
            $parent = $this->lockParent($consents, $parentId, self::LINKABLE);
            if ($kind === ConsentKind::Withdrawal) {
                $open = ConsentRecord::query()->where('parent_id', $parent->id)->where('kind', ConsentKind::Withdrawal->value)
                    ->where('status', '!=', ConsentStatus::Declined->value)->value('id');
                if ($open !== null) {
                    throw new ApiException(409, 'withdrawal_exists', 'يوجد طلب سحب موافقة لهذا الإقرار لم يكتمل بعد.', ['consent_id' => $open]);
                }
            }

            $composition = $this->composer->linked(TemplateKind::from($kind->value), $parent->is_minor, $demo);
            $blocks = self::withAddition($composition->blocks, $textAr, $textEn);
            /** @var Patient $patient */
            $patient = $parent->patient()->with('identifiers')->firstOrFail();
            PatientPlaceholders::assertRequiredPresent($blocks, PatientPlaceholders::values($patient));

            $child = $this->write($consents, $parent, $kind, $composition, $blocks, $textAr, $textEn, $reason);
            $event = $kind === ConsentKind::Withdrawal ? ConsentEventType::WithdrawalCreated : ConsentEventType::AddendumCreated;
            $this->events->record($parent, $event, $scope->user, $scope->role->value, ['child_id' => $child->id]);

            return $child->id;
        });

        return $consents->findOrFail($id);
    }

    /**
     * The parent, locked: in scope (404), of a kind that can be followed (409 `parent_kind_not_allowed`) and signed
     * (409 `consent_not_signed`).
     *
     * @param  list<ConsentKind>  $kinds
     */
    private function lockParent(ConsentDirectory $consents, string $parentId, array $kinds): ConsentRecord
    {
        $parent = $consents->query()->whereKey($parentId)->lockForUpdate()->first() ?? throw new ModelNotFoundException;
        if (! in_array($parent->kind, $kinds, true)) {
            throw new ApiException(409, 'parent_kind_not_allowed', 'لا يمكن إنشاء هذا النوع من الإقرارات المرتبطة على هذا الإقرار.', ['kind' => $parent->kind->value]);
        }
        if ($parent->status !== ConsentStatus::Signed) {
            throw new ApiException(409, 'consent_not_signed', 'هذه العملية متاحة للإقرارات الموقّعة فقط.', ['status' => $parent->status->value]);
        }

        return $parent;
    }

    /** @param list<array<string, mixed>> $blocks */
    private function write(ConsentDirectory $consents, ConsentRecord $parent, ConsentKind $kind, Composition $composition, array $blocks, string $textAr, string $textEn, ?string $reason): ConsentRecord
    {
        $scope = $consents->scope;
        $child = ConsentRecord::query()->create([
            'number' => $this->numbers->next((int) now()->format('Y')), 'episode_id' => $parent->episode_id, 'kind' => $kind,
            'parent_id' => $parent->id, 'doctor_id' => $parent->doctor_id, 'clinic_id' => $parent->clinic_id,
            'patient_id' => $parent->patient_id, 'specialty_id' => $parent->specialty_id, 'status' => ConsentStatus::Draft,
            'is_minor' => $parent->is_minor, 'language_layout' => $parent->language_layout, 'department' => $parent->department,
            'local_anaesthesia' => false, 'radiography' => false, 'identity_source' => null,
            'identity_confirmed_by' => $scope->user->id, 'identity_confirmed_at' => now(), 'created_by' => $scope->user->id,
            'uses_draft_content' => $composition->usesDraftContent(),
        ]);
        $revision = ConsentCustomization::query()->create([
            'consent_id' => $child->id, 'revision_no' => 1, 'mode' => CustomizationMode::SavedVersion,
            'author_id' => $scope->user->id, 'content' => $blocks, 'is_current' => true,
        ]);
        foreach (['ar' => $textAr, 'en' => $textEn] as $lang => $text) {
            if ($text !== '') {
                ConsentContentChange::query()->create([
                    'customization_id' => $revision->id, 'section_ref' => self::ADDITION_KEY, 'lang' => $lang,
                    'change_type' => ContentChangeType::Added, 'original_text' => null, 'new_text' => $text,
                    'reason' => $reason, 'review_flag' => false,
                ]);
            }
        }
        $this->events->record($child, ConsentEventType::Created, $scope->user, $scope->role->value, [
            'kind' => $kind->value, 'revision_no' => 1, 'parent_id' => $parent->id,
            'uses_draft_content' => $composition->usesDraftContent(), 'has_addition' => $textAr !== '' || $textEn !== '',
        ]);

        return $child;
    }

    /**
     * The template's blocks with the doctor's text as `x1` (§10 shape, policy `addition_only`, mandatory) before the
     * closing statements; unchanged when there is no text.
     *
     * @param  list<array<string, mixed>>  $blocks
     * @return list<array<string, mixed>>
     */
    private static function withAddition(array $blocks, string $textAr, string $textEn): array
    {
        if ($textAr === '' && $textEn === '') {
            return $blocks;
        }
        $closing = array_map(fn (SectionType $t): string => $t->value, self::CLOSING);
        $at = count($blocks);
        foreach ($blocks as $i => $block) {
            if (in_array($block['section_type'] ?? null, $closing, true) || ($block['dedupe_key'] ?? null) !== null) {
                $at = $i;
                break;
            }
        }
        $addition = [
            ...ChangeApplier::additionBlock(self::ADDITION_KEY, $textAr, $textEn),
            'edit_policy' => EditPolicy::AdditionOnly->value, 'mandatory' => true,
        ];
        array_splice($blocks, $at, 0, [$addition]);

        return $blocks;
    }
}
