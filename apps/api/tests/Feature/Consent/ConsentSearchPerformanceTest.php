<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Identity\Models\User;
use Illuminate\Routing\Middleware\ThrottleRequests;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use PHPUnit\Framework\Attributes\Group;
use Tests\TestCase;

/**
 * docs/dental-consent-api.md §12.4: consent search answers within 1 s at p95 with 50,000 synthetic records for one
 * doctor (plan story C9.1). Opt-in, excluded from the default run by phpunit.xml: `php artisan test --group=perf`.
 * Prints the p50 / p95 of each query.
 */
#[Group('perf')]
class ConsentSearchPerformanceTest extends TestCase
{
    use CompositionFixtures, ConsentFixtures;

    private const RECORDS = 50_000;

    private const GA_EVERY = 10;          // every 10th treatment record has a GA record (5,000 of the 50,000)

    private const PATIENTS = 5_000;

    private const RUNS = 20;

    private const BUDGET_MS = 1000;

    private const FIRST = ['محمد', 'أحمد', 'عبدالله', 'فهد', 'خالد', 'سعد', 'فاطمة', 'نورة', 'سارة', 'ريم', 'Test', 'Sample', 'Jonas', 'Maria', 'Omar'];

    private const LAST = ['التجريبي', 'المثالي', 'الافتراضي', 'النموذجي', 'الاختباري', 'Example', 'Synthetic', 'Fictional'];

    private User $doctor;

    private Clinic $clinic;

    /** @var list<Procedure> */
    private array $procedures = [];

    /** @var array<string, string> procedure id => template version id */
    private array $versions = [];

    public function test_search_answers_within_budget_with_50000_records(): void
    {
        $started = hrtime(true);
        $this->doctor = User::factory()->dentist()->create();
        $this->clinic = $this->clinic($this->doctor);
        foreach (['endodontics', 'oral_surgery', 'periodontics'] as $specialty) {
            foreach ([1, 2] as $_) {
                $procedure = $this->procedureWithTemplate(specialty: $specialty);
                $this->procedures[] = $procedure;
                $this->versions[$procedure->id] = (string) TemplateVersion::query()->whereHas('template', fn ($q) => $q->where('procedure_id', $procedure->id))->value('id');
            }
        }
        $patients = $this->seedPatients();
        $this->seedRecords($patients);
        fwrite(STDERR, sprintf("\n  seeded %d records in %.1f s\n", DB::table('consent_records')->count(), (hrtime(true) - $started) / 1e9));
        $this->actingAsDentist($this->doctor);
        // 400 requests in a row: the API rate limit is not what this measures.
        $this->withoutMiddleware(ThrottleRequests::class);

        $page = $this->getJson('/api/v1/dc/consents', ['X-Clinic-Id' => $this->clinic->id])->assertOk();
        $cases = [
            'first page' => [[], 20],
            'next page' => [['cursor' => $page->json('meta.next_cursor')], 20],
            'status signed' => [['status' => 'signed'], 20],
            'status list' => [['status' => 'awaiting_signature,declined'], 20],
            'kind general' => [['kind' => 'general'], 20],
            'number exact' => [['q' => 'DC-2026-012345'], 1],
            'number prefix' => [['q' => 'DC-2026-0123'], 20],
            'national id' => [['q' => '1000004321'], null],
            'mobile' => [['q' => '0500004321'], null],
            'name word' => [['q' => 'محمد'], 20],
            'two name words' => [['q' => 'سارة التجريبي'], 20],
            'procedure' => [['procedure_id' => $this->procedures[3]->id], 20],
            'specialty' => [['specialty_id' => $this->procedures[0]->specialty_id], 20],
            'created month' => [['from' => '2025-06-01', 'to' => '2025-06-30'], 20],
            'signed by date' => [['signed_from' => '2026-01-01', 'sort' => 'signed_at'], 20],
            'has ga' => [['has_ga' => 'true'], 20],
            'age range' => [['age_min' => 30, 'age_max' => 40], 20],
            'combined' => [['q' => 'سارة', 'status' => 'signed', 'from' => '2025-01-01', 'age_min' => 20], 20],
            'nothing' => [['q' => 'غيرموجود'], 0],
        ];

        foreach ($cases as $label => [$query, $expected]) {
            $times = [];
            for ($i = 0; $i < self::RUNS; $i++) {
                $start = hrtime(true);
                $response = $this->getJson('/api/v1/dc/consents?'.http_build_query($query), ['X-Clinic-Id' => $this->clinic->id]);
                $times[] = (hrtime(true) - $start) / 1e6;
                $response->assertOk();
            }
            if ($expected !== null) {
                $this->assertCount($expected, $response->json('data'), $label);
            } else {
                $this->assertNotEmpty($response->json('data'), $label);
            }
            sort($times);
            $p50 = $times[intdiv(self::RUNS, 2)];
            $p95 = $times[(int) ceil(0.95 * self::RUNS) - 1];
            fwrite(STDERR, sprintf("  %-16s p50 %6.1f ms   p95 %6.1f ms\n", $label, $p50, $p95));
            $this->assertLessThan(self::BUDGET_MS, $p95, sprintf('%s: p95 %.0f ms', $label, $p95));
        }
    }

    /**
     * Patients with the same hashes the API writes: national ID, file number, mobile, name tokens; two in three
     * with a recorded age.
     *
     * @return list<string> patient ids
     */
    private function seedPatients(): array
    {
        $index = app(BlindIndex::class);
        $encryptedName = [];
        $encryptedValue = Crypt::encryptString('SYNTHETIC');
        $patients = $identifiers = $tokens = $ids = [];
        $now = now();
        for ($n = 0; $n < self::PATIENTS; $n++) {
            $name = sprintf('%s %s %s', self::FIRST[$n % 15], self::LAST[intdiv($n, 15) % 8], 'رقم'.$n);
            $id = (string) Str::uuid7();
            $ids[] = $id;
            $encryptedName[$n % 50] ??= Crypt::encryptString($name);
            $age = $n % 3 === 0 ? null : 18 + $n % 60;
            $patients[] = [
                'id' => $id, 'doctor_id' => $this->doctor->id, 'clinic_id' => $this->clinic->id, 'full_name' => $encryptedName[$n % 50],
                'age' => $age === null ? null : $encryptedValue, 'age_hash' => $age === null ? null : $index->ageHash($age),
                'age_recorded_at' => $age === null ? null : $now, 'created_by' => $this->doctor->id, 'created_at' => $now, 'updated_at' => $now,
            ];
            $values = [
                [IdentifierType::NationalId, (string) (1_000_000_000 + $n), (string) (1_000_000_000 + $n)],
                [IdentifierType::MedicalFileNo, 'F'.$n, 'F'.$n],
                [IdentifierType::Mobile, sprintf('+96650%07d', $n), sprintf('+96650%07d', $n)],
            ];
            foreach ($values as [$type, $value, $hashed]) {
                $identifiers[] = [
                    'id' => (string) Str::uuid7(), 'patient_id' => $id, 'doctor_id' => $this->doctor->id, 'clinic_id' => $this->clinic->id, 'type' => $type->value,
                    'value' => $encryptedValue, 'value_hash' => $index->identifierHash($type, $hashed), 'last4' => substr($value, -4), 'created_at' => $now, 'updated_at' => $now,
                ];
            }
            foreach ($index->nameTokens($name) as $hash) {
                $tokens[] = ['patient_id' => $id, 'token_hash' => $hash];
            }
        }
        $this->insert(['patients' => $patients, 'patient_identifiers' => $identifiers, 'patient_name_tokens' => $tokens]);

        return $ids;
    }

    /**
     * 45,000 treatment and general records over two years, every 10th treatment with its GA record, 30 % signed
     * (with the signatory, files and columns finalisation leaves), the rest draft, awaiting signature or declined.
     *
     * @param  list<string>  $patients
     */
    private function seedRecords(array $patients): void
    {
        $episodes = $records = $procedures = [];
        $start = strtotime('2025-01-01 08:00:00');
        $span = strtotime('2026-12-01 08:00:00') - $start;
        $parents = (int) (self::RECORDS * self::GA_EVERY / (self::GA_EVERY + 1)) + 1;
        $count = 0;
        $statuses = ['draft', 'draft', 'draft', 'draft', 'draft', 'awaiting_signature', 'declined', 'signed', 'signed', 'signed'];
        for ($i = 0; $count < self::RECORDS; $i++) {
            $patient = $patients[$i % self::PATIENTS];
            $created = date('Y-m-d H:i:s', $start + intdiv($span, $parents) * $i);
            $episode = (string) Str::uuid7();
            $general = $i % 10 === 9;
            $ga = ! $general && $i % self::GA_EVERY === 0;
            $episodes[] = ['id' => $episode, 'doctor_id' => $this->doctor->id, 'clinic_id' => $this->clinic->id, 'patient_id' => $patient, 'ga_planned' => $ga, 'created_at' => $created, 'updated_at' => $created];
            $id = (string) Str::uuid7();
            $first = $this->procedures[$i % 6];
            $number = sprintf('DC-2026-%06d', $i + 1);
            $status = $statuses[$i % 10];
            $base = [
                'episode_id' => $episode, 'doctor_id' => $this->doctor->id, 'clinic_id' => $this->clinic->id, 'patient_id' => $patient,
                'local_anaesthesia' => false, 'radiography' => false, 'language_layout' => 'side_by_side', 'identity_source' => 'manual',
                'created_by' => $this->doctor->id, 'created_at' => $created, 'updated_at' => $created,
                'declined_at' => $status === 'declined' ? $created : null,
            ];
            $records[] = [...$base, 'id' => $id, 'number' => $number, 'kind' => $general ? 'general' : 'treatment', 'parent_id' => null,
                'specialty_id' => $general ? null : $first->specialty_id, 'status' => $status === 'signed' ? 'awaiting_doctor_finalization' : $status];
            $count++;
            if (! $general) {
                $procedures[] = ['id' => (string) Str::uuid7(), 'consent_id' => $id, 'procedure_id' => $first->id, 'template_version_id' => $this->versions[$first->id], 'ordinal' => 1, 'placeholders' => '{}', 'created_at' => $created, 'updated_at' => $created];
                if ($i % 3 === 0) {
                    $second = $this->procedures[($i + 3) % 6];
                    $procedures[] = ['id' => (string) Str::uuid7(), 'consent_id' => $id, 'procedure_id' => $second->id, 'template_version_id' => $this->versions[$second->id], 'ordinal' => 2, 'placeholders' => '{}', 'created_at' => $created, 'updated_at' => $created];
                }
            }
            if ($ga && $count < self::RECORDS) {
                $records[] = [...$base, 'id' => (string) Str::uuid7(), 'number' => $number.'-GA', 'kind' => 'ga', 'parent_id' => $id,
                    'specialty_id' => $first->specialty_id, 'status' => 'draft', 'declined_at' => null];
                $count++;
            }
        }
        $this->insert(['treatment_episodes' => $episodes, 'consent_records' => $records, 'consent_procedures' => $procedures]);

        // Signed: the files, the confirmed signatory, then the columns finalisation writes, in bulk.
        DB::statement(<<<'SQL'
            INSERT INTO consent_files (id, consent_id, clinic_id, kind, storage_key, wrapped_key, mime, size_bytes, sha256, created_by, created_at)
            SELECT gen_random_uuid(), r.id, r.clinic_id, k.kind, 'consent/perf/' || r.id || '/' || k.kind, 'v1:perf',
                   CASE k.kind WHEN 'final_pdf' THEN 'application/pdf' ELSE 'image/png' END, 10,
                   encode(sha256(convert_to(r.id::text || k.kind, 'UTF8')), 'hex'), r.doctor_id, r.created_at
            FROM consent_records r CROSS JOIN (VALUES ('final_pdf'), ('signature')) AS k(kind)
            WHERE r.status = 'awaiting_doctor_finalization'
        SQL);
        DB::statement(<<<'SQL'
            INSERT INTO consent_signatories (id, consent_id, role, full_name, signature_file_id, signature_sha256, review_completed_at,
                signature_captured_at, confirmed_at, confirmed_revision_no, document_sha256, created_at, updated_at)
            SELECT gen_random_uuid(), f.consent_id, 'patient', 'SYNTHETIC', f.id, f.sha256, f.created_at, f.created_at, f.created_at, 1,
                   encode(sha256(convert_to('document ' || f.consent_id, 'UTF8')), 'hex'), f.created_at, f.created_at
            FROM consent_files f WHERE f.kind = 'signature' AND f.storage_key LIKE 'consent/perf/%'
        SQL);
        DB::statement('ANALYZE consent_files, consent_signatories');
        DB::statement(<<<'SQL'
            UPDATE consent_records r SET status = 'signed', signed_at = r.created_at + interval '1 day', finalized_by = r.doctor_id,
                patient_ack_at = r.created_at + interval '1 day', pdf_file_id = f.id, pdf_sha256 = f.sha256
            FROM consent_files f WHERE f.consent_id = r.id AND f.kind = 'final_pdf' AND r.status = 'awaiting_doctor_finalization'
        SQL);
        DB::statement('ANALYZE patients, patient_identifiers, patient_name_tokens, treatment_episodes, consent_records, consent_procedures');
    }

    /** @param array<string, list<array<string, mixed>>> $tables */
    private function insert(array $tables): void
    {
        foreach ($tables as $table => $rows) {
            foreach (array_chunk($rows, 1000) as $chunk) {
                DB::table($table)->insert($chunk);
            }
            // Fresh statistics, or the foreign-key checks of the next table scan this one row by row.
            DB::statement("ANALYZE {$table}");
        }
    }
}
