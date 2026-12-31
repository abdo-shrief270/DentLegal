<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\PatientIdentifier;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

/**
 * DENTAL_CONSENT_PLAN.md §4.4: the database itself refuses what must never happen. Violations are written with raw
 * statements, so nothing in the application could be the one saying no.
 */
class ConsentIntegrityTest extends TestCase
{
    use ConsentFixtures;

    private User $doctor;

    private Clinic $clinic;

    private Patient $patient;

    protected function setUp(): void
    {
        parent::setUp();
        $this->doctor = User::factory()->dentist()->create();
        $this->clinic = $this->clinic($this->doctor);
        $this->patient = $this->patient($this->doctor, $this->clinic);
    }

    /** @param array<string, mixed> $values */
    private function updateConsent(ConsentRecord $consent, array $values): void
    {
        DB::table('consent_records')->where('id', $consent->id)->update($values);
    }

    public function test_signed_needs_every_column_finalisation_writes(): void
    {
        $consent = $this->consent($this->patient);
        $this->signatory($consent);
        $signed = $this->signedColumns($consent);

        $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, ['status' => 'signed']), 'consent_records_signed_check');
        foreach (['signed_at', 'finalized_by', 'pdf_file_id', 'pdf_sha256', 'patient_ack_at'] as $missing) {
            $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, [...$signed, $missing => null]), 'consent_records_signed_check');
        }
        // A signing time on a record that is not signed is just as false.
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, ['signed_at' => now()]), 'consent_records_signed_at_check');
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, ['status' => 'no_such_status']), 'consent_records_status_check');

        $this->updateConsent($consent, $signed);
        DB::statement('SET CONSTRAINTS ALL IMMEDIATE');
        $this->assertSame(ConsentStatus::Signed, $consent->refresh()->status);
    }

    public function test_signed_needs_a_confirmed_patient_guardian_or_representative(): void
    {
        $none = $this->consent($this->patient);
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($none, $this->signedColumns($none)), 'needs a confirmed patient, guardian or representative signature');

        // Signed, but never confirmed.
        $unconfirmed = $this->consent($this->patient);
        $signatory = $this->signatory($unconfirmed, 'patient', confirmed: false);
        $signature = $this->file($unconfirmed, ConsentFileKind::Signature);
        $signatory->update(['signature_file_id' => $signature->id, 'signature_sha256' => $signature->sha256, 'signature_captured_at' => now()]);
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($unconfirmed, $this->signedColumns($unconfirmed)), 'needs a confirmed patient');

        $doctorOnly = $this->consent($this->patient);
        $this->signatory($doctorOnly, 'doctor');
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($doctorOnly, $this->signedColumns($doctorOnly)), 'needs a confirmed patient');

        // A guardian or a representative signs for the patient.
        foreach (['guardian', 'representative'] as $role) {
            $consent = $this->consent($this->patient);
            $this->signatory($consent, $role);
            $this->updateConsent($consent, $this->signedColumns($consent));
            DB::statement('SET CONSTRAINTS ALL IMMEDIATE');
            $this->assertSame(ConsentStatus::Signed, $consent->refresh()->status);
        }
    }

    public function test_a_confirmation_is_all_or_nothing_and_a_consent_has_one_signing_party(): void
    {
        $consent = $this->consent($this->patient);
        $signatory = $this->signatory($consent, 'patient', confirmed: false);
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)->update(['confirmed_at' => now()]), 'consent_signatories_confirmed_check');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)->update(['decline_reason' => 'changed_mind']), 'consent_signatories_decline_reason_check');
        $this->assertDatabaseRefuses(fn () => $this->signatory($consent, 'guardian', confirmed: false), 'consent_signatories_one_signing_party');
        // The doctor's own row is not a signing party.
        $this->signatory($consent, 'doctor', confirmed: false);
        // A signature file without its hash, or with another one, is refused.
        $file = $this->file($consent, ConsentFileKind::Signature);
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)->update(['signature_file_id' => $file->id]), 'with the same hash');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)
            ->update(['signature_file_id' => $file->id, 'signature_sha256' => hash('sha256', 'another')]), 'a file of its own kind with the same hash');
    }

    public function test_signature_hashes_are_kept_for_good(): void
    {
        $hash = hash('sha256', 'a synthetic signature');
        DB::table('consent_signature_hashes')->insert(['sha256' => $hash]);

        $this->assertDatabaseRefuses(fn () => DB::table('consent_signature_hashes')->insert(['sha256' => $hash]), 'consent_signature_hashes_pkey');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signature_hashes')->where('sha256', $hash)->delete(), 'consent_signature_hashes is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signature_hashes')->update(['sha256' => hash('sha256', 'x')]), 'consent_signature_hashes is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::statement('TRUNCATE consent_signature_hashes'), 'consent_signature_hashes is insert-only');
    }

    public function test_after_signing_only_the_signature_file_may_be_dropped(): void
    {
        $consent = $this->signedConsent($this->patient);
        $signatory = ConsentSignatory::query()->where('consent_id', $consent->id)->firstOrFail();
        $fileId = (string) $signatory->signature_file_id;

        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)
            ->update(['signature_file_id' => null, 'confirmed_revision_no' => 2]), 'consent_signatories: a signed consent is immutable');
        // While the signatory points at it, the file stays.
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('id', $fileId)->delete(), 'foreign key');

        DB::table('consent_signatories')->where('id', $signatory->id)->update(['signature_file_id' => null, 'updated_at' => now()]);
        DB::table('consent_files')->where('id', $fileId)->delete();
        $this->assertDatabaseMissing('consent_files', ['id' => $fileId]);
        $this->assertNotNull($signatory->refresh()->signature_sha256);
        $this->assertNotNull($signatory->confirmed_at);
    }

    public function test_a_signed_consent_only_moves_to_withdrawn_or_superseded(): void
    {
        $consent = $this->signedConsent($this->patient);

        foreach ([
            ['status' => 'draft', 'signed_at' => null],
            ['pdf_sha256' => hash('sha256', 'another pdf')],
            ['patient_id' => $this->patient($this->doctor, $this->clinic)->id],
            ['local_anaesthesia' => true],
            ['signed_at' => now()->addDay()],
            ['status' => 'withdrawn', 'withdrawn_at' => now(), 'pdf_sha256' => hash('sha256', 'another pdf')],
            ['withdrawn_at' => now()],
        ] as $change) {
            $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, $change), 'a signed consent is immutable');
        }
        $this->assertDatabaseRefuses(fn () => DB::table('consent_records')->where('id', $consent->id)->delete(), 'a signed consent is immutable');

        $this->updateConsent($consent, ['status' => 'withdrawn', 'withdrawn_at' => now(), 'updated_at' => now()]);
        $this->assertSame(ConsentStatus::Withdrawn, $consent->refresh()->status);
        $this->assertNotNull($consent->withdrawn_at);
        $this->assertNotNull($consent->signed_at);
        // Withdrawn is final.
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, ['status' => 'signed', 'withdrawn_at' => null]), 'a signed consent is immutable');

        $second = $this->signedConsent($this->patient);
        $this->updateConsent($second, ['status' => 'superseded', 'superseded_at' => now()]);
        $this->assertSame(ConsentStatus::Superseded, $second->refresh()->status);
    }

    public function test_an_unsigned_consent_can_still_change_and_go(): void
    {
        $consent = $this->consent($this->patient);
        $signatory = $this->signatory($consent, 'patient', confirmed: false);

        $consent->update(['status' => ConsentStatus::AwaitingPatientReview, 'radiography' => true]);
        // Sent back to draft: the signatory is discarded before anything was signed.
        $signatory->delete();
        $consent->delete();

        $this->assertDatabaseMissing('consent_records', ['id' => $consent->id]);
    }

    public function test_snapshots_files_and_events_are_insert_only(): void
    {
        $consent = $this->consent($this->patient);
        $file = $this->file($consent, ConsentFileKind::JsonExport);
        DB::table('consent_snapshots')->insert(['consent_id' => $consent->id, 'content' => '[]', 'doctor' => '{}', 'clinic' => '{}', 'template_versions' => '[]', 'json_file_id' => $file->id]);
        DB::table('consent_events')->insert(['consent_id' => $consent->id, 'event' => 'created', 'hash' => hash('sha256', 'first')]);

        $this->assertDatabaseRefuses(fn () => DB::table('consent_snapshots')->where('consent_id', $consent->id)->update(['content' => '["tampered"]']), 'consent_snapshots is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_snapshots')->where('consent_id', $consent->id)->delete(), 'consent_snapshots is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('id', $file->id)->update(['sha256' => hash('sha256', 'tampered')]), 'consent_files is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('id', $file->id)->delete(), 'consent_files is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_events')->where('consent_id', $consent->id)->update(['event' => 'tampered']), 'consent_events is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_events')->where('consent_id', $consent->id)->delete(), 'consent_events is insert-only');
        foreach (['consent_snapshots', 'consent_files', 'consent_events', 'consent_signatories'] as $table) {
            $this->assertDatabaseRefuses(fn () => DB::statement("TRUNCATE {$table} CASCADE"), 'is insert-only');
        }

        // The examination-sheet image is not evidence: it is removed once the patient is confirmed.
        $sheet = $this->file($consent, ConsentFileKind::ExamSheet);
        DB::table('consent_files')->where('id', $sheet->id)->delete();
        $this->assertDatabaseMissing('consent_files', ['id' => $sheet->id]);

        // §12.1: what a failed finalisation left behind (referenced by nothing) may go; referenced evidence may not.
        foreach ([ConsentFileKind::FinalPdf, ConsentFileKind::JsonExport, ConsentFileKind::LogoSnapshot] as $kind) {
            $orphan = $this->file($consent, $kind);
            DB::table('consent_files')->where('id', $orphan->id)->delete();
            $this->assertDatabaseMissing('consent_files', ['id' => $orphan->id]);
        }
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('kind', 'logo')->orWhere('id', $file->id)->delete(), 'consent_files is insert-only');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_files')->where('id', $file->id)->update(['kind' => 'exam_sheet']), 'consent_files is insert-only');
    }

    public function test_signatories_are_frozen_once_the_consent_is_signed(): void
    {
        $consent = $this->signedConsent($this->patient);
        $signatory = ConsentSignatory::query()->where('consent_id', $consent->id)->firstOrFail();

        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)->update(['relation' => 'tampered']), 'consent_signatories: a signed consent is immutable');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $signatory->id)->delete(), 'consent_signatories: a signed consent is immutable');
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->insert([
            'id' => (string) Str::uuid7(), 'consent_id' => $consent->id, 'role' => 'guardian', 'full_name' => 'x',
        ]), 'consent_signatories: a signed consent is immutable');
        // Moving a signatory of an open consent onto the signed one is refused too.
        $open = $this->consent($this->patient);
        $other = $this->signatory($open, 'representative', confirmed: false);
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->where('id', $other->id)->update(['consent_id' => $consent->id]), 'consent_signatories: a signed consent is immutable');

        $this->assertSame('مريض تجريبي', $signatory->refresh()->full_name);
    }

    public function test_a_drawing_cannot_be_reused(): void
    {
        $first = $this->consent($this->patient);
        $second = $this->consent($this->patient);
        $signature = $this->file($first, ConsentFileKind::Signature, 'the same strokes');

        // The same image again, on another consent or the same one.
        $this->assertDatabaseRefuses(fn () => $this->file($second, ConsentFileKind::Signature, 'the same strokes'), 'consent_files_drawing_unique');
        $this->assertDatabaseRefuses(fn () => $this->file($first, ConsentFileKind::Signature, 'the same strokes'), 'consent_files_drawing_unique');
        // Other kinds may repeat: two consents can embed the same logo snapshot.
        $this->file($first, ConsentFileKind::LogoSnapshot, 'logo');
        $this->file($second, ConsentFileKind::LogoSnapshot, 'logo');
        // A signatory can't point at another consent's files, or at a file of the wrong kind.
        $row = fn (array $files) => ['id' => (string) Str::uuid7(), 'consent_id' => $second->id, 'role' => 'patient', 'full_name' => 'x', ...$files];
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->insert($row(['signature_file_id' => $signature->id, 'signature_sha256' => $signature->sha256])), 'foreign key');
        $ownExport = $this->file($second, ConsentFileKind::JsonExport);
        $this->assertDatabaseRefuses(fn () => DB::table('consent_signatories')->insert($row(['signature_file_id' => $ownExport->id, 'signature_sha256' => $ownExport->sha256])), 'a file of its own kind');
        // A consent's PDF must be its own file too.
        $pdf = $this->file($first, ConsentFileKind::FinalPdf);
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($second, ['pdf_file_id' => $pdf->id]), 'foreign key');

        $own = $this->file($second, ConsentFileKind::Signature);
        DB::table('consent_signatories')->insert($row(['signature_file_id' => $own->id, 'signature_sha256' => $own->sha256]));
        $this->assertDatabaseHas('consent_signatories', ['consent_id' => $second->id, 'signature_file_id' => $own->id]);
    }

    public function test_a_consent_cannot_link_across_doctors_or_clinics(): void
    {
        $otherDoctor = User::factory()->dentist()->create();
        $this->member($this->clinic, $otherDoctor, MembershipRole::Doctor);
        $otherClinic = $this->clinic($this->doctor);
        $episode = $this->episode($this->patient);
        $base = [
            'episode_id' => $episode->id, 'kind' => 'treatment', 'patient_id' => $this->patient->id,
            'doctor_id' => $this->doctor->id, 'clinic_id' => $this->clinic->id, 'created_by' => $this->doctor->id,
        ];
        $insert = fn (array $over) => DB::table('consent_records')->insert(['id' => (string) Str::uuid7(), 'number' => 'DC-TEST-X'.Str::random(6), ...$base, ...$over]);

        // Another doctor of the same clinic, and the same doctor in another clinic.
        $this->assertDatabaseRefuses(fn () => $insert(['doctor_id' => $otherDoctor->id]), 'foreign key');
        $this->assertDatabaseRefuses(fn () => $insert(['clinic_id' => $otherClinic->id]), 'foreign key');
        $this->assertDatabaseRefuses(fn () => DB::table('treatment_episodes')->insert([
            'id' => (string) Str::uuid7(), 'patient_id' => $this->patient->id, 'doctor_id' => $otherDoctor->id, 'clinic_id' => $this->clinic->id,
        ]), 'foreign key');
        // Another patient's episode.
        $otherPatient = $this->patient($this->doctor, $this->clinic);
        $this->assertDatabaseRefuses(fn () => $insert(['episode_id' => $this->episode($otherPatient)->id]), 'foreign key');
        // An existing consent can't be handed to another doctor either.
        $consent = $this->consent($this->patient, $episode);
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($consent, ['doctor_id' => $otherDoctor->id]), 'foreign key');
        // Identifiers follow their patient.
        $this->assertDatabaseRefuses(fn () => DB::table('patient_identifiers')->insert([
            'id' => (string) Str::uuid7(), 'patient_id' => $this->patient->id, 'doctor_id' => $otherDoctor->id, 'clinic_id' => $this->clinic->id,
            'type' => 'national_id', 'value' => 'x', 'value_hash' => hash('sha256', 'x'),
        ]), 'foreign key');

        $insert([]);
        $this->assertSame(2, ConsentRecord::query()->where('patient_id', $this->patient->id)->count());
    }

    public function test_a_ga_consent_needs_a_treatment_parent_in_the_same_episode(): void
    {
        $episode = $this->episode($this->patient);
        $treatment = $this->consent($this->patient, $episode);
        $general = $this->consent($this->patient, $episode, ['kind' => 'general']);
        $elsewhere = $this->consent($this->patient);
        $ga = fn (?string $parentId) => $this->consent($this->patient, $episode, ['kind' => 'ga', 'parent_id' => $parentId]);

        $this->assertDatabaseRefuses(fn () => $ga(null), 'a GA consent needs a treatment consent');
        $this->assertDatabaseRefuses(fn () => $ga($general->id), 'a GA consent needs a treatment consent');
        $this->assertDatabaseRefuses(fn () => $ga($elsewhere->id), 'a GA consent needs a treatment consent');

        $linked = $ga($treatment->id);
        $this->assertSame($treatment->id, $linked->parent?->id);
        // Neither side of the link can be turned into something else afterwards.
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($linked, ['parent_id' => null]), 'a GA consent needs a treatment consent');
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($treatment, ['kind' => 'general']), 'parent of a GA consent');
        $this->assertDatabaseRefuses(fn () => $this->updateConsent($general, ['kind' => 'ga']), 'a GA consent needs a treatment consent');
    }

    public function test_a_module_template_is_never_selectable(): void
    {
        $row = fn (array $over) => ['id' => (string) Str::uuid7(), 'code' => 'test-'.Str::random(8), 'title_ar' => 'نموذج تجريبي', 'title_en' => 'Test template', ...$over];

        $this->assertDatabaseRefuses(fn () => DB::table('consent_templates')->insert($row(['kind' => 'module', 'selectable' => true])), 'consent_templates_module_check');
        // selectable defaults to true, so a module must say false.
        $this->assertDatabaseRefuses(fn () => DB::table('consent_templates')->insert($row(['kind' => 'module'])), 'consent_templates_module_check');

        $module = $row(['kind' => 'module', 'selectable' => false]);
        DB::table('consent_templates')->insert($module);
        DB::table('consent_templates')->insert($row(['kind' => 'procedure']));
        $this->assertDatabaseRefuses(fn () => DB::table('consent_templates')->where('id', $module['id'])->update(['selectable' => true]), 'consent_templates_module_check');

        // §12.3: the same for withdrawal and addendum templates, which the server picks itself.
        foreach (['withdrawal', 'addendum'] as $kind) {
            $this->assertDatabaseRefuses(fn () => DB::table('consent_templates')->insert($row(['kind' => $kind])), 'consent_templates_module_check');
            DB::table('consent_templates')->insert($row(['kind' => $kind, 'selectable' => false]));
        }
        $this->assertDatabaseRefuses(fn () => DB::table('consent_templates')->insert($row(['kind' => 'nope', 'selectable' => false])), 'consent_templates_kind_check');
    }

    public function test_publishing_needs_reviewers_and_a_published_version_is_immutable(): void
    {
        $template = ConsentTemplate::query()->create(['code' => 'test-extraction', 'kind' => 'procedure', 'title_ar' => 'نموذج تجريبي', 'title_en' => 'Test template']);
        $version = TemplateVersion::query()->create(['template_id' => $template->id, 'version_no' => 1]);
        $section = ['version_id' => $version->id, 'section_type' => 'risks', 'body_ar' => 'نص تجريبي', 'body_en' => 'Test text'];
        DB::table('template_sections')->insert(['id' => (string) Str::uuid7(), 'ordinal' => 1, ...$section]);
        $publish = ['status' => 'published', 'clinical_reviewer' => 'Reviewer One (test)', 'legal_reviewer' => 'Reviewer Two (test)', 'approved_on' => '2026-12-01', 'published_at' => now()];
        $update = fn (array $values) => DB::table('template_versions')->where('id', $version->id)->update($values);

        // A draft is freely editable.
        $update(['layout' => 'sequential']);
        DB::table('template_sections')->where('version_id', $version->id)->update(['body_en' => 'Edited test text']);

        foreach (['clinical_reviewer', 'legal_reviewer', 'approved_on'] as $missing) {
            $this->assertDatabaseRefuses(fn () => $update([...$publish, $missing => null]), 'template_versions_published_check');
        }
        $this->assertDatabaseRefuses(fn () => $update([...$publish, 'legal_reviewer' => '  ']), 'template_versions_published_check');

        $update($publish);
        $this->assertDatabaseRefuses(fn () => $update(['legal_reviewer' => 'Someone Else (test)']), 'a published version is immutable');
        $this->assertDatabaseRefuses(fn () => $update(['status' => 'draft']), 'a published version is immutable');
        $this->assertDatabaseRefuses(fn () => $update(['status' => 'archived', 'content_hash' => hash('sha256', 'x')]), 'a published version is immutable');
        $this->assertDatabaseRefuses(fn () => DB::table('template_versions')->where('id', $version->id)->delete(), 'a published version is immutable');
        // Its text is part of it.
        $this->assertDatabaseRefuses(fn () => DB::table('template_sections')->where('version_id', $version->id)->update(['body_ar' => 'نص آخر']), 'a published version is immutable');
        $this->assertDatabaseRefuses(fn () => DB::table('template_sections')->where('version_id', $version->id)->delete(), 'a published version is immutable');
        $this->assertDatabaseRefuses(fn () => DB::table('template_sections')->insert(['id' => (string) Str::uuid7(), 'ordinal' => 2, ...$section]), 'a published version is immutable');

        // Archiving is the one way on, and the end.
        $update(['status' => 'archived', 'updated_at' => now()]);
        $this->assertDatabaseRefuses(fn () => $update(['status' => 'published']), 'a published version is immutable');

        // A draft version goes with its sections.
        $draft = TemplateVersion::query()->create(['template_id' => $template->id, 'version_no' => 2]);
        DB::table('template_sections')->insert(['id' => (string) Str::uuid7(), 'ordinal' => 1, ...$section, 'version_id' => $draft->id]);
        $draft->delete();
        $this->assertDatabaseMissing('template_sections', ['version_id' => $draft->id]);
    }

    public function test_grants_and_identifiers_keep_their_own_rules(): void
    {
        $staff = User::factory()->clinicStaff()->create();
        $grant = $this->grant($this->clinic, $staff, $this->doctor, [StaffPermission::ConsentsView, StaffPermission::ConsentsDownload]);
        $this->assertSame(['consents.view', 'consents.download'], $grant->refresh()->permissions);
        $this->assertSame([StaffPermission::ConsentsView, StaffPermission::ConsentsDownload], $grant->grantedPermissions());

        // One grant in force per employee and doctor; a revoked one makes room for the next.
        $this->assertDatabaseRefuses(fn () => $this->grant($this->clinic, $staff, $this->doctor), 'staff_grants_active_unique');
        $grant->update(['revoked_at' => now()]);
        $this->assertSame([], $this->grant($this->clinic, $staff, $this->doctor, [])->refresh()->permissions);
        $this->assertDatabaseRefuses(fn () => DB::table('staff_grants')->where('id', $grant->id)->update(['permissions' => '{consents.finalize}']), 'staff_grants_permissions_check');

        // The same national ID can't be registered twice for one doctor in one clinic; file numbers may repeat.
        $second = $this->patient($this->doctor, $this->clinic);
        $identifier = fn (Patient $p, string $type, string $value) => PatientIdentifier::query()->create([
            'patient_id' => $p->id, 'doctor_id' => $p->doctor_id, 'clinic_id' => $p->clinic_id,
            'type' => $type, 'value' => $value, 'value_hash' => hash('sha256', 'test-pepper|'.$value), 'last4' => substr($value, -4),
        ]);
        $created = $identifier($this->patient, 'national_id', '1000000000');
        $this->assertDatabaseRefuses(fn () => $identifier($second, 'national_id', '1000000000'), 'patient_identifiers_national_id_unique');
        $identifier($this->patient, 'medical_file_no', 'TEST-0001');
        $identifier($second, 'medical_file_no', 'TEST-0001');

        // Names and identifiers are encrypted at rest.
        $this->assertSame('1000000000', $created->refresh()->value);
        $this->assertStringNotContainsString('1000000000', (string) DB::table('patient_identifiers')->where('id', $created->id)->value('value'));
        $this->assertNotSame('مريض تجريبي', DB::table('patients')->where('id', $this->patient->id)->value('full_name'));
        $this->assertSame('مريض تجريبي', $this->patient->refresh()->full_name);
    }
}
