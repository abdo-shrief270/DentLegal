<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateSection;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;

/**
 * A published procedure template with one section per edit policy, and a draft consent composed from it, for the
 * customisation tests (docs/dental-consent-api.md §10). Synthetic wording only.
 *
 * Blocks of the consent: p1.s1 editable, p1.s2 locked + mandatory, p1.s3 addition_only + mandatory,
 * p1.s4 deletion_restricted, p1.s5 editable + mandatory + review_on_change.
 */
trait CustomizationFixtures
{
    use ConsentRecordFixtures;

    protected Procedure $policyProcedure;

    protected ConsentTemplate $policyTemplate;

    protected string $consentId;

    protected function setUpCustomizationWorld(): void
    {
        $this->setUpConsentWorld();
        $this->policyProcedure = $this->procedureOf($this->specialty());
        $this->policyTemplate = $this->policyTemplateFor($this->policyProcedure, 'TEST-POLICY');

        $this->consentId = $this->createPolicyConsent();
    }

    /** A published template for the procedure with the five policy sections above. */
    protected function policyTemplateFor(Procedure $procedure, string $code): ConsentTemplate
    {
        $library = app(TemplateLibrary::class);
        $template = $library->create([
            'code' => $code, 'kind' => TemplateKind::Procedure, 'specialty_id' => $procedure->specialty_id,
            'procedure_id' => $procedure->id, 'title_ar' => 'نموذج سياسات تجريبي', 'title_en' => 'Policy test template', 'selectable' => true,
        ]);
        $library->replaceSections($this->version($template, 1), $this->policySections());
        $this->publishVersion($this->version($template, 1));

        return $template->refresh();
    }

    /** @return list<SectionData> */
    protected function policySections(): array
    {
        $s = fn (SectionType $type, EditPolicy $policy, bool $mandatory, bool $review, string $ar, string $en): SectionData => new SectionData($type, SectionCondition::Always, null, $policy, $mandatory, $review, $ar, $en);

        return [
            $s(SectionType::Description, EditPolicy::Editable, false, false, 'سيتم علاج السن {{tooth}} بعناية.', 'Tooth {{tooth}} will be treated with care.'),
            $s(SectionType::Risks, EditPolicy::Locked, true, false, 'قد يحدث ألم بسيط بعد العلاج.', 'Mild pain may occur after treatment.'),
            $s(SectionType::Benefits, EditPolicy::AdditionOnly, true, false, 'يحافظ العلاج على السن.', 'The treatment keeps the tooth.'),
            $s(SectionType::Alternatives, EditPolicy::DeletionRestricted, false, false, 'البديل هو الخلع.', 'The alternative is extraction.'),
            $s(SectionType::PostCare, EditPolicy::Editable, true, true, 'تجنب الأكل لمدة ساعتين.', 'Avoid eating for two hours.'),
        ];
    }

    protected function createPolicyConsent(): string
    {
        return $this->createConsent([
            'procedures' => [['procedure_id' => $this->policyProcedure->id, 'placeholders' => ['tooth' => '36']]],
            'local_anaesthesia' => false,
        ])->assertCreated()->json('data.id');
    }

    /**
     * @param  list<array<string, mixed>>  $changes
     * @param  array<string, string>  $headers
     */
    protected function customise(array $changes, int $base = 1, string $mode = 'advanced', ?string $consentId = null, array $headers = []): TestResponse
    {
        return $this->postJson('/api/v1/dc/consents/'.($consentId ?? $this->consentId).'/customizations', [
            'base_revision_no' => $base, 'mode' => $mode, 'changes' => $changes,
        ], $headers + $this->headers());
    }

    /** @return array<string, string> section id => serialised row, for every section of every version */
    protected function librarySnapshot(): array
    {
        return TemplateSection::query()->orderBy('id')->get()
            ->mapWithKeys(fn (TemplateSection $s): array => [$s->id => json_encode($s->getAttributes(), JSON_UNESCAPED_UNICODE) ?: ''])->all()
            + DB::table('template_versions')->orderBy('id')->get()
                ->mapWithKeys(fn (object $v): array => ['v:'.$v->id => json_encode($v, JSON_UNESCAPED_UNICODE) ?: ''])->all();
    }
}
