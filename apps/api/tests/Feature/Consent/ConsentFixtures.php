<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Consent\Models\TreatmentEpisode;
use App\Modules\Identity\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;

/** Synthetic clinics, patients and consents for the Dental Consent tests. Nothing here is a real person. */
trait ConsentFixtures
{
    private int $consentSeq = 0;

    protected function clinic(User $owner, ?MembershipRole $role = MembershipRole::Owner): Clinic
    {
        $clinic = Clinic::query()->create(['name_ar' => 'عيادة تجريبية', 'name_en' => 'Test Clinic', 'city' => 'جدة', 'created_by' => $owner->id]);
        if ($role !== null) {
            $this->member($clinic, $owner, $role);
        }

        return $clinic;
    }

    protected function member(Clinic $clinic, User $user, MembershipRole $role, MembershipStatus $status = MembershipStatus::Active): ClinicMembership
    {
        return ClinicMembership::query()->create(['clinic_id' => $clinic->id, 'user_id' => $user->id, 'role' => $role, 'status' => $status]);
    }

    /** Signs in with the token a real sign-in would give: `clinic_staff` for an employee, `dentist` for a doctor. */
    protected function actAs(User $user): User
    {
        $this->app['auth']->forgetGuards();
        $ability = match (true) {
            $user->hasRole('dentist') => 'dentist',
            $user->hasRole('clinic_staff') => 'clinic_staff',
            default => '*',
        };
        Sanctum::actingAs($user, [$ability]);

        return $user;
    }

    /** A synthetic image of the given size, encoded by GD as png, jpeg, webp or gif. */
    protected function image(int $width, int $height, string $format = 'png'): string
    {
        $image = imagecreatetruecolor($width, $height);
        imagefilledrectangle($image, 0, 0, $width - 1, $height - 1, (int) imagecolorallocate($image, 20, 90, 160));
        ob_start();
        match ($format) {
            'jpeg' => imagejpeg($image),
            'webp' => imagewebp($image),
            'gif' => imagegif($image),
            default => imagepng($image),
        };

        return (string) ob_get_clean();
    }

    /** @param list<StaffPermission> $permissions */
    protected function grant(Clinic $clinic, User $staff, User $doctor, array $permissions = [StaffPermission::ConsentsView]): StaffGrant
    {
        return StaffGrant::query()->create([
            'clinic_id' => $clinic->id, 'staff_user_id' => $staff->id, 'doctor_user_id' => $doctor->id,
            'permissions' => $permissions, 'granted_by' => $doctor->id,
        ]);
    }

    protected function patient(User $doctor, Clinic $clinic): Patient
    {
        return Patient::query()->create(['doctor_id' => $doctor->id, 'clinic_id' => $clinic->id, 'full_name' => 'مريض تجريبي', 'created_by' => $doctor->id]);
    }

    protected function episode(Patient $patient): TreatmentEpisode
    {
        return TreatmentEpisode::query()->create(['doctor_id' => $patient->doctor_id, 'clinic_id' => $patient->clinic_id, 'patient_id' => $patient->id]);
    }

    /** @param array<string, mixed> $attributes */
    protected function consent(Patient $patient, ?TreatmentEpisode $episode = null, array $attributes = []): ConsentRecord
    {
        $episode ??= $this->episode($patient);

        return ConsentRecord::query()->create([
            'number' => sprintf('DC-TEST-%06d', ++$this->consentSeq), 'episode_id' => $episode->id, 'kind' => 'treatment',
            'doctor_id' => $patient->doctor_id, 'clinic_id' => $patient->clinic_id, 'patient_id' => $patient->id,
            'created_by' => $patient->doctor_id, ...$attributes,
        ])->refresh();
    }

    protected function file(ConsentRecord $consent, ConsentFileKind $kind, ?string $contents = null): ConsentFile
    {
        $id = (string) Str::uuid7();

        return ConsentFile::query()->create([
            'id' => $id, 'consent_id' => $consent->id, 'clinic_id' => $consent->clinic_id, 'kind' => $kind,
            'storage_key' => "consent/test/{$id}.bin", 'wrapped_key' => 'v1:test', 'mime' => $kind === ConsentFileKind::FinalPdf ? 'application/pdf' : 'image/png',
            'size_bytes' => 10, 'sha256' => hash('sha256', $contents ?? $id), 'created_by' => $consent->doctor_id,
        ]);
    }

    /** A signing party; with `$confirmed`, the signature and the confirmation the signing session leaves behind. */
    protected function signatory(ConsentRecord $consent, string $role = 'patient', bool $confirmed = true): ConsentSignatory
    {
        $signature = $confirmed ? $this->file($consent, ConsentFileKind::Signature) : null;

        return ConsentSignatory::query()->create([
            'consent_id' => $consent->id, 'role' => $role, 'full_name' => 'مريض تجريبي',
            'signature_file_id' => $signature?->id, 'signature_sha256' => $signature?->sha256,
            'review_completed_at' => $confirmed ? now() : null, 'signature_captured_at' => $confirmed ? now() : null,
            'confirmed_at' => $confirmed ? now() : null, 'confirmed_revision_no' => $confirmed ? 1 : null,
            'document_sha256' => $confirmed ? hash('sha256', 'synthetic document '.$consent->id) : null,
        ]);
    }

    /** The columns finalisation writes. */
    protected function signedColumns(ConsentRecord $consent): array
    {
        return [
            'status' => 'signed', 'signed_at' => now(), 'finalized_by' => $consent->doctor_id, 'patient_ack_at' => now(),
            'pdf_file_id' => $this->file($consent, ConsentFileKind::FinalPdf)->id, 'pdf_sha256' => hash('sha256', 'synthetic pdf '.$consent->id),
        ];
    }

    /** A consent finalised the way the application will do it. */
    protected function signedConsent(Patient $patient): ConsentRecord
    {
        $consent = $this->consent($patient);
        $this->signatory($consent);
        DB::table('consent_records')->where('id', $consent->id)->update($this->signedColumns($consent));
        DB::statement('SET CONSTRAINTS ALL IMMEDIATE');
        DB::statement('SET CONSTRAINTS ALL DEFERRED');

        return $consent->refresh();
    }

    /** Runs the statements in a savepoint and expects the database to refuse them. */
    protected function assertDatabaseRefuses(callable $statements, string $because): void
    {
        try {
            DB::transaction(function () use ($statements): void {
                $statements();
                // Deferred constraint triggers would otherwise wait for a commit the test never makes.
                DB::statement('SET CONSTRAINTS ALL IMMEDIATE');
            });
        } catch (QueryException $e) {
            DB::statement('SET CONSTRAINTS ALL DEFERRED');
            $this->assertStringContainsString($because, $e->getMessage());

            return;
        }
        $this->fail('The database accepted a change it must refuse: '.$because);
    }
}
