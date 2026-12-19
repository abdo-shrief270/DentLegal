<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Records\ConsentNumbers;
use Illuminate\Support\Facades\DB;
use PDO;
use PDOException;
use Tests\TestCase;

/**
 * docs/dental-consent-api.md §8: `DC-<year>-<000123>`, one sequence per year. The concurrency tests use their own
 * connections and commit for real (the test transaction would hide one connection's rows from another), on years no
 * consent will ever carry, and clean up after themselves.
 */
class ConsentNumbersTest extends TestCase
{
    private const YEARS = [2991, 2992, 2993];

    protected function tearDown(): void
    {
        $pdo = $this->pdo();
        $pdo->exec('DELETE FROM consent_number_sequences WHERE year IN ('.implode(',', self::YEARS).')');
        parent::tearDown();
    }

    public function test_numbers_follow_the_format_and_count_up_per_year(): void
    {
        $numbers = app(ConsentNumbers::class);

        $this->assertSame('DC-2026-000001', $numbers->next(2026));
        $this->assertSame('DC-2026-000002', $numbers->next(2026));
        $this->assertSame('DC-2027-000001', $numbers->next(2027));
        $this->assertSame('DC-2026-000003', $numbers->next(2026));
        $this->assertSame('DC-2026-000003-GA', ConsentNumbers::ga('DC-2026-000003'));
    }

    public function test_a_rolled_back_create_gives_its_number_back(): void
    {
        $numbers = app(ConsentNumbers::class);
        $numbers->next(2026);
        try {
            DB::transaction(function () use ($numbers): void {
                $this->assertSame('DC-2026-000002', $numbers->next(2026));
                throw new \RuntimeException('create failed');
            });
        } catch (\RuntimeException) {
        }

        $this->assertSame('DC-2026-000002', $numbers->next(2026));
    }

    public function test_a_second_transaction_waits_for_the_first_and_then_gets_the_next_number(): void
    {
        $year = self::YEARS[0];
        $first = $this->pdo();
        $second = $this->pdo();
        $second->exec("SET lock_timeout = '300ms'");

        $first->beginTransaction();
        $this->assertSame(1, $this->allocate($first, $year));

        $second->beginTransaction();
        try {
            $this->allocate($second, $year);
            $this->fail('The second transaction took a number while the first still held the year.');
        } catch (PDOException $e) {
            $this->assertStringContainsString('lock timeout', $e->getMessage());
        }
        $second->rollBack();

        $first->commit();
        $second->beginTransaction();
        $this->assertSame(2, $this->allocate($second, $year));
        $second->commit();
    }

    public function test_concurrent_processes_never_get_the_same_number(): void
    {
        if (! function_exists('pcntl_fork')) {
            $this->markTestSkipped('pcntl is not available.');
        }
        $year = self::YEARS[1];
        $workers = 6;
        $each = 25;
        $out = tempnam(sys_get_temp_dir(), 'dc-numbers-');

        $children = [];
        for ($w = 0; $w < $workers; $w++) {
            $pid = pcntl_fork();
            if ($pid === 0) {
                $pdo = $this->pdo();
                $got = [];
                for ($i = 0; $i < $each; $i++) {
                    $pdo->beginTransaction();
                    $got[] = $this->allocate($pdo, $year);
                    usleep(random_int(0, 2000));   // hold the row a little, so the others queue on it
                    $pdo->commit();
                }
                file_put_contents($out, implode("\n", $got)."\n", FILE_APPEND | LOCK_EX);
                posix_kill(getmypid(), SIGKILL);   // leave without running the parent's shutdown handlers
            }
            $children[] = $pid;
        }
        foreach ($children as $pid) {
            pcntl_waitpid($pid, $status);
        }

        $values = array_map('intval', array_filter(explode("\n", (string) file_get_contents($out))));
        unlink($out);
        sort($values);
        $this->assertSame(range(1, $workers * $each), $values);
    }

    private function allocate(PDO $pdo, int $year): int
    {
        $stmt = $pdo->prepare(ConsentNumbers::UPSERT);
        $stmt->execute([$year]);

        return (int) $stmt->fetchColumn();
    }

    private function pdo(): PDO
    {
        $c = config('database.connections.pgsql');

        return new PDO(
            sprintf('pgsql:host=%s;port=%s;dbname=%s', $c['host'], $c['port'], $c['database']),
            $c['username'], $c['password'], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION],
        );
    }
}
