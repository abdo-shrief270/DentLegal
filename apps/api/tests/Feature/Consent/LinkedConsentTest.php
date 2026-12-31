<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Entitlement\EntitlementResult;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Models\ConsentContentChange;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Models\User;
use Database\Seeders\ConsentDemoTemplateSeeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** docs/dental-consent-api.md §12.3: withdrawal, addendum and corrected consent. Synthetic data only. */
class LinkedConsentTest extends TestCase
{
    use ConsentRecordFixtures;

    private ConsentTemplate $withdrawalTemplate;

    private ConsentTemplate $addendumTemplate;

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpConsentWorld();
        $this->withdrawalTemplate = $this->templateWith(TemplateKind::Withdrawal, [
            [SectionType::Description, SectionCondition::Always, null, 'سحب الموافقة'],
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
            [SectionType::Guardian, SectionCondition::Minor],
        ], code: 'TEST-WITHDRAWAL');
        $this->addendumTemplate = $this->templateWith(TemplateKind::Addendum, [
            [SectionType::Description, SectionCondition::Always, null, 'ملحق'],
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
        ], code: 'TEST-ADDENDUM');
    }

    /** A record moved to `signed` the way finalisation will (§12.1 is built elsewhere): signatory, PDF, columns. */
    private function sign(string $id): ConsentRecord
    {
        $consent = ConsentRecord::query()->findOrFail($id);
        $this->signatory($consent);
        DB::table('consent_records')->where('id', $id)->update($this->signedColumns($consent));
        DB::statement('SET CONSTRAINTS ALL IMMEDIATE');
        DB::statement('SET CONSTRAINTS ALL DEFERRED');

        return $consent->refresh();
    }

    private function signedTreatment(array $overrides = []): ConsentRecord
    {
        return $this->sign($this->createConsent($overrides)->assertCreated()->json('data.id'));
    }

    private function withdraw(string $id, array $body = [], array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/consents/{$id}/withdrawal", $body, $headers + $this->headers());
    }

    private function addendum(string $id, array $body = [], array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/consents/{$id}/addendum", $body + ['text_ar' => 'نص ملحق تجريبي', 'reason' => 'سبب تجريبي'], $headers + $this->headers());
    }

    private function correct(string $id, array $overrides = [], array $headers = []): TestResponse
    {
        $body = $this->body($overrides);
        unset($body['patient_id']);

        return $this->postJson("/api/v1/dc/consents/{$id}/correction", $body, $headers + $this->headers());
    }

    /** @return list<string> */
    private function events(string $id): array
    {
        return ConsentEvent::query()->where('consent_id', $id)->orderBy('id')->pluck('event')->all();
    }

    /** @return list<array<string, mixed>> */
    private function blocks(string $id): array
    {
        return ConsentCustomization::query()->where('consent_id', $id)->where('is_current', true)->firstOrFail()->content;
    }

    public function test_a_withdrawal_is_a_new_draft_after_the_signed_consent_with_the_reason_as_x1(): void
    {
        $parent = $this->signedTreatment(['is_minor' => true, 'language_layout' => 'sequential']);

        $data = $this->withdraw($parent->id, ['reason' => '  المريض غيّر رأيه بعد التفكير.  '])->assertCreated()->json('data');

        $this->assertSame('withdrawal', $data['kind']);
        $this->assertSame('draft', $data['status']);
        $this->assertSame($parent->id, $data['parent_id']);
        $this->assertSame($this->patientId, $data['patient']['id']);
        $this->assertNotSame($parent->number, $data['number']);
        $this->assertMatchesRegularExpression('/^DC-\d{4}-\d{6}$/', $data['number']);
        $this->assertSame([], $data['procedures']);
        $this->assertTrue($data['is_minor']);
        $this->assertSame('sequential', $data['language_layout']);
        $this->assertSame(1, $data['current_revision_no']);
        $child = ConsentRecord::query()->findOrFail($data['id']);
        $this->assertSame($parent->episode_id, $child->episode_id);
        $this->assertNull($child->supersedes_id);

        // Revision 1: the template, then the reason as x1 before the closing statements; guardian kept for a minor.
        $blocks = $this->blocks($child->id);
        $this->assertSame(['g.s1', 'x1', 'g.s2', 'g.s3'], array_column($blocks, 'key'));
        $x1 = $blocks[1];
        $this->assertSame(['additions', 'additions', 'addition_only', true, 'المريض غيّر رأيه بعد التفكير.', ''], [$x1['group'], $x1['section_type'], $x1['edit_policy'], $x1['mandatory'], $x1['body_ar'], $x1['body_en']]);
        $this->assertSame($this->withdrawalTemplate->id, $blocks[0]['source']['template_id']);
        $change = ConsentContentChange::query()->sole();
        $this->assertSame(['x1', 'ar', 'added', null], [$change->section_ref, $change->lang->value, $change->change_type->value, $change->reason]);

        // Events: the child's chain starts with created; the parent gets withdrawal_created with the child's id.
        $this->assertSame(['created'], $this->events($child->id));
        $event = ConsentEvent::query()->where('consent_id', $parent->id)->orderByDesc('id')->firstOrFail();
        $this->assertSame('withdrawal_created', $event->event);
        $this->assertSame(['child_id' => $child->id], $event->metadata);
        $this->assertTrue(app(ConsentEvents::class)->verify($parent->id)->ok);
        $this->assertTrue(app(ConsentEvents::class)->verify($child->id)->ok);

        // The parent is not touched: finalising the withdrawal is what withdraws it (§12.1).
        $this->assertSame(ConsentStatus::Signed, $parent->refresh()->status);
    }

    public function test_a_withdrawal_without_a_reason_has_no_x1(): void
    {
        $parent = $this->signedTreatment();

        $id = $this->withdraw($parent->id)->assertCreated()->json('data.id');
        $this->assertSame(['g.s1', 'g.s2'], array_column($this->blocks($id), 'key'));
        $id2 = $this->withdraw($this->signedTreatment()->id, ['reason' => '   '])->assertCreated()->json('data.id');
        $this->assertSame(['g.s1', 'g.s2'], array_column($this->blocks($id2), 'key'));
        $this->assertSame(0, ConsentContentChange::query()->count());
    }

    public function test_one_open_withdrawal_at_a_time(): void
    {
        $parent = $this->signedTreatment();
        $first = $this->withdraw($parent->id)->assertCreated()->json('data.id');

        $this->withdraw($parent->id)->assertStatus(409)
            ->assertJsonPath('error.code', 'withdrawal_exists')->assertJsonPath('error.details.consent_id', $first);

        // A declined withdrawal no longer counts.
        DB::table('consent_records')->where('id', $first)->update(['status' => 'declined', 'declined_at' => now()]);
        $second = $this->withdraw($parent->id)->assertCreated()->json('data.id');
        $this->assertNotSame($first, $second);

        // The database refuses a second open one even without the application's check.
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->where('id', $first)->update(['status' => 'draft', 'declined_at' => null]), 'consent_records_one_open_withdrawal');
    }

    public function test_the_parent_must_be_signed_and_of_a_kind_that_can_be_followed(): void
    {
        $draft = $this->createConsent()->assertCreated()->json('data.id');
        $this->withdraw($draft)->assertStatus(409)->assertJsonPath('error.code', 'consent_not_signed')->assertJsonPath('error.details.status', 'draft');
        $this->addendum($draft)->assertStatus(409)->assertJsonPath('error.code', 'consent_not_signed');
        $this->correct($draft)->assertStatus(409)->assertJsonPath('error.code', 'consent_not_signed');

        // Withdrawn and superseded records are no longer signed.
        $withdrawn = $this->signedTreatment();
        DB::table('consent_records')->where('id', $withdrawn->id)->update(['status' => 'withdrawn', 'withdrawn_at' => now()]);
        $this->withdraw($withdrawn->id)->assertStatus(409)->assertJsonPath('error.details.status', 'withdrawn');
        $this->addendum($withdrawn->id)->assertStatus(409)->assertJsonPath('error.code', 'consent_not_signed');
        $this->correct($withdrawn->id)->assertStatus(409)->assertJsonPath('error.code', 'consent_not_signed');

        // An addendum is not followed by another record, even once signed.
        $addendum = $this->sign($this->addendum($this->signedTreatment()->id)->assertCreated()->json('data.id'));
        $this->withdraw($addendum->id)->assertStatus(409)->assertJsonPath('error.code', 'parent_kind_not_allowed')->assertJsonPath('error.details.kind', 'addendum');
        $this->addendum($addendum->id)->assertStatus(409)->assertJsonPath('error.code', 'parent_kind_not_allowed');
        $this->correct($addendum->id)->assertStatus(409)->assertJsonPath('error.code', 'parent_kind_not_allowed');

        // A GA record can be withdrawn or have an addendum, but is corrected through its treatment record.
        $this->templateWith(TemplateKind::Ga, [[SectionType::Description]]);
        $ga = $this->sign((string) $this->createConsent(['ga_planned' => true])->assertCreated()->json('data.ga_consent_id'));
        $this->withdraw($ga->id)->assertCreated()->assertJsonPath('data.parent_id', $ga->id);
        $this->addendum($ga->id)->assertCreated();
        $this->correct($ga->id)->assertStatus(409)->assertJsonPath('error.code', 'parent_kind_not_allowed')->assertJsonPath('error.details.kind', 'ga');

        $this->assertSame(0, ConsentRecord::query()->where('parent_id', $draft)->count());
    }

    public function test_no_published_template_is_422_and_a_demo_clinic_uses_the_synthetic_drafts(): void
    {
        $parent = $this->signedTreatment();
        DB::table('consent_templates')->whereIn('id', [$this->withdrawalTemplate->id, $this->addendumTemplate->id])->update(['status' => 'retired']);

        $this->withdraw($parent->id)->assertStatus(422)
            ->assertJsonPath('error.code', 'template_not_published')->assertJsonPath('error.details.template_kind', 'withdrawal');
        $this->addendum($parent->id)->assertStatus(422)
            ->assertJsonPath('error.code', 'template_not_published')->assertJsonPath('error.details.template_kind', 'addendum');
        $this->assertSame(1, ConsentRecord::query()->count());

        // The synthetic drafts are used by demo clinics only.
        $this->seed(ConsentDemoTemplateSeeder::class);
        $this->withdraw($parent->id)->assertStatus(422)->assertJsonPath('error.code', 'template_not_published');
        $this->clinicA->update(['is_demo' => true]);
        $id = $this->withdraw($parent->id, ['reason' => 'سبب تجريبي'])->assertCreated()->assertJsonPath('data.uses_draft_content', true)->json('data.id');
        $preview = $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk();
        $preview->assertJsonPath('data.watermark', 'draft')->assertJsonPath('data.header.title_en', 'Withdrawal of consent (demo template)');
        $this->assertStringContainsString('مريض تجريبي للإقرار', $preview->json('data.blocks.0.body_ar'));
        $addendum = $this->addendum($parent->id)->assertCreated()->json('data.id');
        $this->postJson("/api/v1/dc/consents/{$addendum}/preview", [], $this->headers())->assertOk()
            ->assertJsonPath('data.header.title_en', 'Consent addendum (demo template)');
    }

    public function test_the_preview_header_names_the_parent(): void
    {
        $parent = $this->signedTreatment();
        $signedAt = $parent->signed_at?->toIso8601ZuluString();

        foreach ([$this->withdraw($parent->id)->json('data.id'), $this->addendum($parent->id)->json('data.id')] as $id) {
            $doc = $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk()->json('data');
            $this->assertSame(['number' => $parent->number, 'signed_at' => $signedAt], $doc['header']['parent']);
            $this->assertSame([], $doc['header']['procedures']);
        }
        $draft = $this->createConsent()->json('data.id');
        $this->assertNull($this->postJson("/api/v1/dc/consents/{$draft}/preview", [], $this->headers())->assertOk()->json('data.header.parent'));
        $this->assertArrayHasKey('parent', $this->postJson("/api/v1/dc/consents/{$draft}/preview", [], $this->headers())->json('data.header'));
    }

    public function test_an_addendum_carries_the_text_as_x1_and_several_are_allowed(): void
    {
        $parent = $this->signedTreatment();

        $data = $this->addendum($parent->id, ['text_ar' => "سطر أول\r\nسطر **ثانٍ**", 'text_en' => 'An added line.', 'reason' => 'إضافة سن آخر'])
            ->assertCreated()->json('data');
        $this->assertSame('addendum', $data['kind']);
        $this->assertSame($parent->id, $data['parent_id']);
        $blocks = $this->blocks($data['id']);
        $this->assertSame(['g.s1', 'x1', 'g.s2'], array_column($blocks, 'key'));
        $this->assertSame("سطر أول\nسطر **ثانٍ**", $blocks[1]['body_ar']);
        $this->assertSame('An added line.', $blocks[1]['body_en']);
        $this->assertSame('addition_only', $blocks[1]['edit_policy']);
        $rows = ConsentContentChange::query()->orderBy('lang')->get();
        $this->assertSame(['ar', 'en'], $rows->map(fn (ConsentContentChange $c): string => $c->lang->value)->all());
        $this->assertSame(['إضافة سن آخر', 'إضافة سن آخر'], $rows->pluck('reason')->all());
        $this->assertSame('addendum_created', ConsentEvent::query()->where('consent_id', $parent->id)->orderByDesc('id')->value('event'));

        $this->addendum($parent->id)->assertCreated();
        $this->assertSame(2, ConsentRecord::query()->where('parent_id', $parent->id)->where('kind', 'addendum')->count());
        $this->assertSame(ConsentStatus::Signed, $parent->refresh()->status);
    }

    public function test_validation_codes_of_the_withdrawal_and_addendum_bodies(): void
    {
        $parent = $this->signedTreatment();
        $codes = fn ($response, string $field): array => $response->assertStatus(422)->assertJsonPath('error.code', 'validation_failed')->json("error.details.codes.{$field}");

        $this->assertSame(['max'], $codes($this->withdraw($parent->id, ['reason' => str_repeat('س', 501)]), 'reason'));
        $this->assertSame(['string'], $codes($this->withdraw($parent->id, ['reason' => ['x']]), 'reason'));
        $this->assertSame(['html_not_allowed'], $codes($this->withdraw($parent->id, ['reason' => '<b>سبب</b>']), 'reason'));
        $this->assertSame(['placeholder_not_allowed'], $codes($this->withdraw($parent->id, ['reason' => 'سبب {{tooth}}']), 'reason'));
        $this->assertSame(['unclosed_bold'], $codes($this->withdraw($parent->id, ['reason' => 'سبب **غامق']), 'reason'));

        $post = fn (array $body) => $this->postJson("/api/v1/dc/consents/{$parent->id}/addendum", $body, $this->headers());
        $this->assertSame(['required'], $codes($post(['reason' => 'سبب']), 'text_ar'));
        $this->assertSame(['required'], $codes($post(['text_ar' => 'نص']), 'reason'));
        $this->assertSame(['required'], $codes($post(['text_ar' => '   ', 'reason' => 'سبب']), 'text_ar'));
        $this->assertSame(['required'], $codes($post(['text_ar' => 'نص', 'reason' => '   ']), 'reason'));
        $this->assertSame(['max'], $codes($post(['text_ar' => str_repeat('ن', 2001), 'reason' => 'سبب']), 'text_ar'));
        $this->assertSame(['max'], $codes($post(['text_ar' => 'نص', 'text_en' => str_repeat('a', 2001), 'reason' => 'سبب']), 'text_en'));
        $this->assertSame(['max'], $codes($post(['text_ar' => 'نص', 'reason' => str_repeat('س', 501)]), 'reason'));
        $this->assertSame(['html_not_allowed'], $codes($post(['text_ar' => 'نص', 'text_en' => '<i>x</i>', 'reason' => 'سبب']), 'text_en'));
        $this->assertSame(['placeholder_not_allowed'], $codes($post(['text_ar' => 'نص {{patient_name}}', 'reason' => 'سبب']), 'text_ar'));

        $this->assertSame(1, ConsentRecord::query()->count());
    }

    public function test_a_correction_is_a_new_record_for_the_same_patient_that_supersedes_the_parent(): void
    {
        $this->templateWith(TemplateKind::Ga, [[SectionType::Description]]);
        $parent = $this->signedTreatment();

        $data = $this->correct($parent->id, ['ga_planned' => true, 'procedures' => [['procedure_id' => $this->extraction->id, 'placeholders' => ['tooth' => '38']]]])
            ->assertCreated()->json('data');

        $child = ConsentRecord::query()->findOrFail($data['id']);
        $this->assertSame($parent->id, $child->supersedes_id);
        $this->assertNull($child->parent_id);
        $this->assertSame('treatment', $data['kind']);
        $this->assertSame('draft', $data['status']);
        $this->assertSame($this->patientId, $data['patient']['id']);
        $this->assertNotSame($parent->number, $data['number']);
        $this->assertNotSame($parent->episode_id, $child->episode_id);
        $this->assertSame($this->extraction->id, $data['procedures'][0]['procedure_id']);
        // GA rules as at creation: the GA record hangs off the correction, not off the old record.
        $ga = ConsentRecord::query()->findOrFail($data['ga_consent_id']);
        $this->assertSame($child->id, $ga->parent_id);
        $this->assertNull($ga->supersedes_id);

        $this->assertSame('created', $this->events($child->id)[0]);
        $event = ConsentEvent::query()->where('consent_id', $parent->id)->orderByDesc('id')->firstOrFail();
        $this->assertSame('correction_created', $event->event);
        $this->assertSame(['child_id' => $child->id], $event->metadata);
        $this->assertSame($parent->id, ConsentEvent::query()->where('consent_id', $child->id)->where('event', 'created')->value('metadata')['supersedes_id']);
        $this->assertSame(ConsentStatus::Signed, $parent->refresh()->status);

        // One open correction at a time; a declined one no longer counts.
        $this->correct($parent->id)->assertStatus(409)->assertJsonPath('error.code', 'correction_exists')->assertJsonPath('error.details.consent_id', $child->id);
        DB::table('consent_records')->where('id', $child->id)->update(['status' => 'declined', 'declined_at' => now()]);
        $this->correct($parent->id, ['kind' => 'general', 'general_template_id' => $this->templateWith(TemplateKind::General, [[SectionType::Description]])->id, 'procedures' => null])
            ->assertCreated()->assertJsonPath('data.kind', 'general');
    }

    public function test_correction_body_rules(): void
    {
        $parent = $this->signedTreatment();
        $body = $this->body();

        $this->postJson("/api/v1/dc/consents/{$parent->id}/correction", $body, $this->headers())->assertStatus(422)
            ->assertJsonPath('error.details.codes.patient_id', ['prohibited']);
        $this->correct($parent->id, ['kind' => 'withdrawal'])->assertStatus(422)->assertJsonPath('error.details.codes.kind', ['in']);
        $this->correct($parent->id, ['procedures' => []])->assertStatus(422)->assertJsonPath('error.details.codes.procedures', ['required_if']);
        $this->correct($parent->id, ['identity_source' => 'ocr'])->assertStatus(422)->assertJsonPath('error.details.codes.ocr_job_id', ['required_if']);
        $this->correct($parent->id, ['procedures' => [['procedure_id' => (string) Str::uuid()]]])->assertStatus(422)
            ->assertJsonPath('error.details.codes', ['procedures.0.procedure_id' => ['procedure_not_selectable']]);
        $this->assertSame(1, ConsentRecord::query()->count());
    }

    public function test_who_may_create_each_record(): void
    {
        $parent = $this->signedTreatment();
        $asStaff = ['X-Doctor-Id' => $this->doctor->id];
        $staff = function (array $permissions): User {
            $user = User::factory()->clinicStaff()->create();
            $this->member($this->clinicA, $user, MembershipRole::Staff);
            if ($permissions !== []) {
                $this->grant($this->clinicA, $user, $this->doctor, $permissions);
            }

            return $user;
        };

        // No grant at all: the scope itself refuses. Grants without `consents.prepare`: no withdrawal or addendum.
        $this->actAs($staff([]));
        $this->withdraw($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->addendum($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->correct($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->actAs($staff([StaffPermission::ConsentsView, StaffPermission::ConsentsSignSession, StaffPermission::PatientsManage]));
        $this->withdraw($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->addendum($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->correct($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'doctor_required');

        // `consents.prepare`: withdrawal and addendum, but never a correction (doctor only, whatever the grant).
        $preparer = $staff([StaffPermission::ConsentsPrepare, StaffPermission::ConsentsView, StaffPermission::ConsentsSignSession, StaffPermission::ConsentsDownload, StaffPermission::PatientsManage]);
        $this->actAs($preparer);
        $withdrawal = $this->withdraw($parent->id, [], $asStaff)->assertCreated()->json('data.id');
        $this->assertSame('clinic_staff', ConsentEvent::query()->where('consent_id', $withdrawal)->value('actor_role'));
        $this->assertSame($this->doctor->id, ConsentRecord::query()->findOrFail($withdrawal)->doctor_id);
        $this->addendum($parent->id, [], $asStaff)->assertCreated();
        $this->correct($parent->id, [], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'doctor_required');

        // Another doctor of the clinic, and the same doctor in another clinic: the record doesn't exist for them.
        $other = User::factory()->dentist()->create();
        $this->member($this->clinicA, $other, MembershipRole::Doctor);
        $this->actAs($other);
        $this->withdraw($parent->id)->assertNotFound();
        $this->addendum($parent->id)->assertNotFound();
        $this->correct($parent->id)->assertNotFound();
        $this->actAs($this->doctor);
        $otherClinic = $this->clinic($this->doctor);
        $this->withdraw($parent->id, [], $this->headers($otherClinic))->assertNotFound();
        $this->addendum($parent->id, [], $this->headers($otherClinic))->assertNotFound();
        $this->correct($parent->id, [], $this->headers($otherClinic))->assertNotFound();
        // An employee of the other clinic, even with the grant there.
        $outsider = User::factory()->clinicStaff()->create();
        $this->member($otherClinic, $outsider, MembershipRole::Staff);
        $this->grant($otherClinic, $outsider, $this->doctor, [StaffPermission::ConsentsPrepare]);
        $this->actAs($outsider);
        $this->withdraw($parent->id, [], $asStaff + $this->headers($otherClinic))->assertNotFound();
        $this->addendum($parent->id, [], $asStaff + $this->headers($otherClinic))->assertNotFound();
        $this->withdraw($parent->id, [], $asStaff)->assertForbidden();

        // The doctor corrects.
        $this->actAs($this->doctor);
        $this->correct($parent->id)->assertCreated();
        $this->withdraw((string) Str::uuid())->assertNotFound();
    }

    public function test_the_three_routes_need_the_entitlement(): void
    {
        $parent = $this->signedTreatment();
        $this->app->instance(ConsentEntitlement::class, new class implements ConsentEntitlement
        {
            public function allows(User $doctor): EntitlementResult
            {
                return EntitlementResult::deny('subscription_inactive');
            }
        });

        $this->withdraw($parent->id)->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->addendum($parent->id)->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->correct($parent->id)->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->assertSame(1, ConsentRecord::query()->count());
    }

    public function test_x1_takes_additions_only_and_the_next_block_is_x2(): void
    {
        $id = $this->withdraw($this->signedTreatment()->id, ['reason' => 'سبب تجريبي'])->assertCreated()->json('data.id');
        $customise = fn (array $changes) => $this->postJson("/api/v1/dc/consents/{$id}/customizations", ['base_revision_no' => 1, 'mode' => 'advanced', 'changes' => $changes], $this->headers());

        $customise([['op' => 'replace', 'key' => 'x1', 'lang' => 'ar', 'text' => 'سبب آخر', 'reason' => 'تصحيح']])->assertStatus(422)->assertJsonPath('error.code', 'addition_only');
        $customise([['op' => 'remove_block', 'key' => 'x1', 'reason' => 'حذف']])->assertStatus(422)->assertJsonPath('error.code', 'block_mandatory');
        $customise([['op' => 'append', 'key' => 'x1', 'lang' => 'ar', 'text' => 'تفصيل إضافي'], ['op' => 'add_block', 'after_key' => 'x1', 'body_ar' => 'فقرة جديدة']])
            ->assertCreated()->assertJsonPath('data.document.blocks.1.body_ar', "سبب تجريبي\nتفصيل إضافي")->assertJsonPath('data.document.blocks.2.key', 'x2');
    }

    public function test_the_database_keeps_linked_records_coherent(): void
    {
        $parent = $this->signedTreatment();
        $addendum = $this->addendum($parent->id)->assertCreated()->json('data.id');
        $row = fn (array $values): array => [
            'id' => (string) Str::uuid7(), 'number' => 'DC-TEST-'.Str::random(8), 'episode_id' => $parent->episode_id,
            'doctor_id' => $parent->doctor_id, 'clinic_id' => $parent->clinic_id, 'patient_id' => $parent->patient_id,
            'created_by' => $parent->doctor_id, 'created_at' => now(), 'updated_at' => now(), ...$values,
        ];

        // A withdrawal or addendum needs a treatment, general or GA parent.
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->insert($row(['kind' => 'withdrawal'])), 'a withdrawal or addendum needs');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->insert($row(['kind' => 'addendum', 'parent_id' => $addendum])), 'a withdrawal or addendum needs');
        // A correction supersedes a treatment or general record of the same patient, doctor and clinic.
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->insert($row(['kind' => 'treatment', 'supersedes_id' => $addendum, 'episode_id' => $this->episodeFor($parent)])), 'a corrected consent supersedes');
        $otherPatient = $this->patient($this->doctor, $this->clinicA);
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->insert($row([
            'kind' => 'treatment', 'supersedes_id' => $parent->id, 'patient_id' => $otherPatient->id, 'episode_id' => $this->episode($otherPatient)->id,
        ])), 'a corrected consent supersedes');
        // One open correction per record.
        $this->correct($parent->id)->assertCreated();
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->insert($row(['kind' => 'treatment', 'supersedes_id' => $parent->id, 'episode_id' => $this->episodeFor($parent)])), 'consent_records_one_open_correction');
    }

    private function episodeFor(ConsentRecord $record): string
    {
        return DB::table('treatment_episodes')->insertGetId([
            'id' => (string) Str::uuid7(), 'doctor_id' => $record->doctor_id, 'clinic_id' => $record->clinic_id, 'patient_id' => $record->patient_id,
            'created_at' => now(), 'updated_at' => now(),
        ], 'id');
    }
}
