<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use PHPUnit\Framework\Attributes\Group;
use Tests\TestCase;

/**
 * Smoke test: patient search stays fast with 5,000 synthetic patients for one doctor, plus the same again for a
 * second doctor in the clinic. Skip it where the machine is too slow with DC_SKIP_PERF_TESTS=1 or
 * `--exclude-group performance`.
 */
#[Group('performance')]
class PatientSearchPerformanceTest extends TestCase
{
    use ConsentFixtures;

    private const PATIENTS = 5000;

    private const BUDGET_MS = 300;

    private const FIRST = ['محمد', 'أحمد', 'عبدالله', 'فهد', 'خالد', 'سعد', 'فاطمة', 'نورة', 'سارة', 'ريم', 'Test', 'Sample', 'Jonas', 'Maria', 'Omar'];

    private const MIDDLE = ['علي', 'سالم', 'ناصر', 'إبراهيم', 'يوسف', 'مصطفى', 'حسن', 'Lee', 'Noor', 'Adam'];

    private const LAST = ['التجريبي', 'المثالي', 'الافتراضي', 'النموذجي', 'الاختباري', 'Example', 'Synthetic', 'Fictional'];

    protected function setUp(): void
    {
        parent::setUp();
        if (filter_var(env('DC_SKIP_PERF_TESTS', false), FILTER_VALIDATE_BOOL)) {
            $this->markTestSkipped('DC_SKIP_PERF_TESTS is set.');
        }
    }

    /** Bulk-inserts the patients with the same hashes the API writes. */
    private function seedPatients(User $doctor, Clinic $clinic, int $offset): void
    {
        $index = app(BlindIndex::class);
        $encryptedName = [];
        $encryptedValue = Crypt::encryptString('SYNTHETIC');
        $patients = $identifiers = $tokens = [];
        $now = now();
        for ($i = 0; $i < self::PATIENTS; $i++) {
            $n = $i + $offset;
            $name = sprintf('%s %s %s %s', self::FIRST[$n % 15], self::MIDDLE[intdiv($n, 15) % 10], self::LAST[intdiv($n, 150) % 8], 'رقم'.$n);
            $id = (string) Str::uuid7();
            // Encrypting 5,000 names one by one is the slow part; the value is irrelevant to search.
            $encryptedName[$n % 50] ??= Crypt::encryptString($name);
            $created = $now->copy()->subSeconds(self::PATIENTS - $i);
            $patients[] = ['id' => $id, 'doctor_id' => $doctor->id, 'clinic_id' => $clinic->id, 'full_name' => $encryptedName[$n % 50], 'created_by' => $doctor->id, 'created_at' => $created, 'updated_at' => $created];
            $nationalId = (string) (1_000_000_000 + $n);
            $fileNo = 'F'.$n;
            foreach ([[IdentifierType::NationalId, $nationalId], [IdentifierType::MedicalFileNo, $fileNo]] as [$type, $value]) {
                $identifiers[] = [
                    'id' => (string) Str::uuid7(), 'patient_id' => $id, 'doctor_id' => $doctor->id, 'clinic_id' => $clinic->id, 'type' => $type->value,
                    'value' => $encryptedValue, 'value_hash' => $index->identifierHash($type, $value), 'last4' => substr($value, -4), 'created_at' => $created, 'updated_at' => $created,
                ];
            }
            foreach ($index->nameTokens($name) as $hash) {
                $tokens[] = ['patient_id' => $id, 'token_hash' => $hash];
            }
        }
        foreach (['patients' => $patients, 'patient_identifiers' => $identifiers, 'patient_name_tokens' => $tokens] as $table => $rows) {
            foreach (array_chunk($rows, 1000) as $chunk) {
                DB::table($table)->insert($chunk);
            }
        }
        DB::statement('ANALYZE patients, patient_identifiers, patient_name_tokens');
    }

    public function test_search_answers_within_budget_with_5000_patients(): void
    {
        $doctor = User::factory()->dentist()->create();
        $other = User::factory()->dentist()->create();
        $clinic = $this->clinic($doctor);
        $this->member($clinic, $other, MembershipRole::Doctor);
        $this->seedPatients($doctor, $clinic, 0);
        $this->seedPatients($other, $clinic, 100_000);
        $this->actingAsDentist($doctor);

        $cases = [
            'national id' => ['1000004321', 1],
            'file number' => ['F4321', 1],
            'one common word' => ['محمد', 20],          // a page of the ~333 who share it
            'common prefix' => ['الت', 20],              // a prefix shared by ~625
            'three words' => ['احمد سالم التجريبي', 5],  // spelling variants of أحمد
            'rare word' => ['رقم4321', 1],
            'no match' => ['غيرموجود', 0],
        ];
        $this->getJson('/api/v1/dc/patients/search?q=warmup', ['X-Clinic-Id' => $clinic->id])->assertOk();

        foreach ($cases as $label => [$q, $expected]) {
            $start = hrtime(true);
            $response = $this->getJson('/api/v1/dc/patients/search?'.http_build_query(['q' => $q]), ['X-Clinic-Id' => $clinic->id]);
            $ms = (hrtime(true) - $start) / 1e6;

            $response->assertOk();
            $this->assertCount($expected, $response->json('data'), $label);
            $this->assertLessThan(self::BUDGET_MS, $ms, sprintf('%s took %.0f ms', $label, $ms));
            fwrite(STDERR, sprintf("  search %-16s %6.1f ms\n", $label, $ms));
        }
    }
}
