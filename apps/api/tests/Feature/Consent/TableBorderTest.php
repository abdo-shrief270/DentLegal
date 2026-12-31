<?php

namespace Tests\Feature\Consent;

use Illuminate\Support\Facades\DB;
use Tests\TestCase;

/**
 * Dental Consent gets a database of its own. These are its tables. The only thing they may point to outside this list is
 * the account (`users`), and no other table may point into it. (`consents` is DentLegal's: what a dentist agreed to.)
 */
class TableBorderTest extends TestCase
{
    private const CONSENT_TABLES = [
        'clinic_logos', 'clinic_memberships', 'clinic_staff_invites', 'clinics', 'consent_content_changes',
        'consent_customizations', 'consent_events', 'consent_files', 'consent_number_sequences', 'consent_procedures',
        'consent_records', 'consent_signatories', 'consent_signature_hashes', 'consent_snapshots', 'consent_templates',
        'consent_witnesses', 'dental_specialties', 'digital_signature_records', 'ocr_jobs', 'patient_identifiers', 'patient_name_tokens', 'patients',
        'procedures', 'staff_grants', 'template_change_proposal_items', 'template_change_proposals', 'template_sections',
        'template_versions', 'treatment_episodes',
    ];

    public function test_the_list_of_tables_is_whole(): void
    {
        $tables = array_column(DB::select("select tablename from pg_tables where schemaname = 'public'"), 'tablename');

        $this->assertSame([], array_values(array_diff(self::CONSENT_TABLES, $tables)), 'A listed table does not exist.');
        // Every Consent table has "consent", "clinic", "patient", "template" or its own word in its name, or points to one that is listed.
        $looksLikeConsent = array_filter($tables, fn (string $t): bool => preg_match('/^(consent_|clinic|patient|template_|staff_grant|treatment_)/', $t) === 1);
        $this->assertSame([], array_values(array_diff($looksLikeConsent, self::CONSENT_TABLES)), 'A new Consent table belongs on the list.');
    }

    public function test_consent_has_its_own_migrations_folder(): void
    {
        $theirs = array_map('basename', glob(database_path('consent-migrations/*.php')) ?: []);
        $this->assertNotEmpty($theirs);
        $this->assertSame([], array_values(array_intersect($theirs, array_map('basename', glob(database_path('migrations/*.php')) ?: []))));

        $table = '/Schema::\w+\(\'(\w+)\'/';
        foreach (['migrations' => false, 'consent-migrations' => true] as $folder => $isConsent) {
            foreach (glob(database_path("$folder/*.php")) ?: [] as $file) {
                preg_match_all($table, (string) file_get_contents($file), $found);
                foreach ($found[1] as $name) {
                    $this->assertSame($isConsent, in_array($name, self::CONSENT_TABLES, true), basename($file)." changes $name: it belongs in the other folder.");
                }
            }
        }
    }

    public function test_the_only_foreign_key_over_the_border_is_the_account(): void
    {
        $over = [];
        $keys = DB::select("select conrelid::regclass::text as child, confrelid::regclass::text as parent from pg_constraint where contype = 'f' and connamespace = 'public'::regnamespace");
        $this->assertNotEmpty($keys);
        foreach ($keys as $key) {
            $from = in_array($key->child, self::CONSENT_TABLES, true);
            $to = in_array($key->parent, self::CONSENT_TABLES, true);
            if ($from !== $to && ! ($from && $key->parent === 'users')) {
                $over[] = "$key->child -> $key->parent";
            }
        }

        $this->assertSame([], $over, 'A foreign key crosses the border between DentLegal and Dental Consent.');
    }
}
