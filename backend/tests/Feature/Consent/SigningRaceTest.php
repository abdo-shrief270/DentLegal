<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Records\ConsentEvents;
use Illuminate\Foundation\Testing\RefreshDatabaseState;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use PDO;
use Tests\TestCase;

/**
 * docs/dental-consent-api.md §11: two confirmations of one record at the same moment (two taps, two devices) give
 * exactly one success. The record is committed for real so two processes can see it; they queue on a row lock this
 * test holds, then race. The database is migrated afresh for the next test, since the evidence tables refuse deletes.
 */
class SigningRaceTest extends TestCase
{
    use SigningFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->setUpConsentWorld();
    }

    protected function tearDown(): void
    {
        RefreshDatabaseState::$migrated = false;
        parent::tearDown();
    }

    public function test_two_confirms_at_once_give_exactly_one_success(): void
    {
        if (! function_exists('pcntl_fork')) {
            $this->markTestSkipped('pcntl is not available.');
        }
        [$id, $hash] = $this->signedSession();
        // Leave the test transaction: what was built so far is committed, and no connection is shared with the children.
        DB::connection()->commit();
        DB::disconnect();

        $config = DB::connection()->getConfig();
        $blocker = new PDO("pgsql:host={$config['host']};port={$config['port']};dbname={$config['database']}", (string) $config['username'], (string) $config['password']);
        $blocker->beginTransaction();
        $blocker->query("SELECT id FROM consent_records WHERE id = '{$id}' FOR UPDATE");
        DB::disconnect();

        $out = (string) tempnam(sys_get_temp_dir(), 'dc-confirm-race-');
        $children = [];
        for ($i = 0; $i < 2; $i++) {
            $pid = pcntl_fork();
            if ($pid === 0) {
                $status = $this->confirm($id, $hash)->getStatusCode();
                file_put_contents($out, $status."\n", FILE_APPEND | LOCK_EX);
                posix_kill(getmypid(), SIGKILL);   // leave without running the parent's shutdown handlers
            }
            $children[] = $pid;
        }
        usleep(500_000);   // both requests are now waiting on the lock
        $blocker->commit();
        foreach ($children as $pid) {
            pcntl_waitpid($pid, $status);
        }

        $codes = array_map('intval', array_filter(explode("\n", (string) file_get_contents($out))));
        unlink($out);
        sort($codes);
        $this->assertSame([200, 409], $codes);
        $this->assertSame(ConsentStatus::AwaitingDoctorFinalization, ConsentRecord::query()->findOrFail($id)->status);
        $this->assertSame(1, ConsentEvent::query()->where('consent_id', $id)->where('event', 'consent_confirmed')->count());
        $this->assertTrue(app(ConsentEvents::class)->verify($id)->ok);
    }
}
