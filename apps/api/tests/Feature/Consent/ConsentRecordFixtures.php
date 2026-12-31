<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;

/** A doctor, a clinic, a registered patient and two published procedures, for the consent API tests. Synthetic. */
trait ConsentRecordFixtures
{
    use CompositionFixtures, ConsentFixtures;

    protected User $doctor;

    protected Clinic $clinicA;

    protected string $patientId;

    protected Procedure $rct;

    protected Procedure $extraction;

    protected function setUpConsentWorld(): void
    {
        $this->modules();
        $this->rct = $this->procedureWithTemplate([
            [SectionType::Description, SectionCondition::Always, null, 'علاج السن {{tooth}}'],
            [SectionType::Risks],
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
            [SectionType::Guardian, SectionCondition::Minor],
        ]);
        $this->extraction = $this->procedureWithTemplate(specialty: 'oral_surgery');

        $this->doctor = User::factory()->dentist()->create(['name' => 'د. طبيب تجريبي']);
        $this->doctor->dentistProfile?->update(['scfhs_license_no' => 'TEST-LIC-0001']);
        $this->clinicA = $this->clinic($this->doctor);
        $this->actAs($this->doctor);
        $this->patientId = $this->postJson('/api/v1/dc/patients', ['full_name' => 'مريض تجريبي للإقرار', 'national_id' => '1000000017', 'medical_file_no' => 'F-7781', 'mobile' => '0500000101'], $this->headers())
            ->assertCreated()->json('data.id');
    }

    /** @return array<string, string> */
    protected function headers(?Clinic $clinic = null, ?User $forDoctor = null): array
    {
        $headers = ['X-Clinic-Id' => ($clinic ?? $this->clinicA)->id];
        if ($forDoctor !== null) {
            $headers['X-Doctor-Id'] = $forDoctor->id;
        }

        return $headers;
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    protected function body(array $overrides = []): array
    {
        return [
            'patient_id' => $this->patientId,
            'kind' => 'treatment',
            'general_template_id' => null,
            'procedures' => [
                ['procedure_id' => $this->rct->id, 'placeholders' => ['tooth' => '36', 'area' => null]],
                ['procedure_id' => $this->extraction->id, 'placeholders' => ['tooth' => '48']],
            ],
            'local_anaesthesia' => true,
            'radiography' => false,
            'ga_planned' => false,
            'is_minor' => false,
            'language_layout' => 'side_by_side',
            'identity_source' => 'manual',
            'ocr_job_id' => null,
            ...$overrides,
        ];
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @param  array<string, string>  $headers
     */
    protected function createConsent(array $overrides = [], array $headers = []): TestResponse
    {
        return $this->postJson('/api/v1/dc/consents', $this->body($overrides), $headers + $this->headers());
    }

    protected function ocrJob(string $status, ?string $patientId, ?User $doctor = null, ?Clinic $clinic = null): string
    {
        $id = (string) Str::uuid7();
        DB::table('ocr_jobs')->insert([
            'id' => $id, 'clinic_id' => ($clinic ?? $this->clinicA)->id, 'doctor_id' => ($doctor ?? $this->doctor)->id,
            'created_by' => ($doctor ?? $this->doctor)->id, 'status' => $status, 'patient_id' => $patientId,
            'created_at' => now(), 'updated_at' => now(),
        ]);

        return $id;
    }
}
