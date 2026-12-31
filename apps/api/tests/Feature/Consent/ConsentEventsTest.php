<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use InvalidArgumentException;
use LogicException;
use Tests\TestCase;

/** DENTAL_CONSENT_PLAN.md §8.6: insert-only, hash-chained per consent, metadata only. */
class ConsentEventsTest extends TestCase
{
    use ConsentFixtures;

    private ConsentEvents $events;

    private User $doctor;

    protected function setUp(): void
    {
        parent::setUp();
        $this->events = app(ConsentEvents::class);
        $this->doctor = User::factory()->dentist()->create();
    }

    public function test_each_consent_has_its_own_chain_and_each_hash_covers_the_previous_one(): void
    {
        $patient = $this->patient($this->doctor, $this->clinic($this->doctor));
        $a = $this->consent($patient);
        $b = $this->consent($patient);

        $a1 = $this->events->record($a, ConsentEventType::Created, $this->doctor, 'dentist', ['kind' => 'treatment', 'revision_no' => 1]);
        $b1 = $this->events->record($b, ConsentEventType::Created, $this->doctor, 'dentist');
        $a2 = $this->events->record($a, ConsentEventType::PreviewOpened, $this->doctor, 'dentist', ['revision_no' => 1]);
        $b2 = $this->events->record($b, ConsentEventType::PreviewOpened, null, null, ['revision_no' => 1]);

        $this->assertNull($a1->prev_hash);
        $this->assertNull($b1->prev_hash);
        $this->assertSame($a1->hash, $a2->prev_hash);   // not b1's, recorded in between
        $this->assertSame($b1->hash, $b2->prev_hash);

        $row = DB::table('consent_events')->where('id', $a2->id)->first();
        $expected = hash('sha256', $a1->hash.json_encode([
            'consent_id' => $a->id,
            'occurred_at' => $a2->occurred_at->utc()->format('Y-m-d\TH:i:s\Z'),
            'actor_id' => $this->doctor->id,
            'actor_role' => 'dentist',
            'event' => 'preview_opened',
            'metadata' => ['revision_no' => 1],
        ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES));
        $this->assertSame($expected, $row->hash);

        $this->assertTrue($this->events->verify($a->id)->ok);
        $this->assertSame(2, $this->events->verify($a->id)->checked);
        $this->assertTrue($this->events->verify($b->id)->ok);
        $this->assertSame([], iterator_to_array($this->events->brokenChains(), false));
    }

    public function test_the_verifier_detects_an_edited_or_removed_row(): void
    {
        $consent = $this->consent($this->patient($this->doctor, $this->clinic($this->doctor)));
        $this->events->record($consent, ConsentEventType::Created, $this->doctor, 'dentist');
        $second = $this->events->record($consent, ConsentEventType::PreviewOpened, $this->doctor, 'dentist', ['revision_no' => 1]);
        $third = $this->events->record($consent, ConsentEventType::PreviewOpened, $this->doctor, 'dentist', ['revision_no' => 1]);

        // What the triggers prevent, done behind their back to show the chain still catches it.
        DB::statement('ALTER TABLE consent_events DISABLE TRIGGER consent_events_no_update_delete');
        DB::table('consent_events')->where('id', $second->id)->update(['metadata' => json_encode(['revision_no' => 2])]);
        $edited = $this->events->verify($consent->id);
        $this->assertFalse($edited->ok);
        $this->assertSame('hash_mismatch', $edited->reason);
        $this->assertSame($second->id, $edited->brokenAtEventId);

        DB::table('consent_events')->where('id', $second->id)->delete();
        $removed = $this->events->verify($consent->id);
        $this->assertSame('prev_hash_mismatch', $removed->reason);
        $this->assertSame($third->id, $removed->brokenAtEventId);
        DB::statement('ALTER TABLE consent_events ENABLE TRIGGER consent_events_no_update_delete');

        $broken = iterator_to_array($this->events->brokenChains(), false);
        $this->assertCount(1, $broken);
        $this->assertSame($consent->id, $broken[0]->consentId);
    }

    public function test_a_consent_without_events_is_reported(): void
    {
        $consent = $this->consent($this->patient($this->doctor, $this->clinic($this->doctor)));

        $broken = iterator_to_array($this->events->brokenChains(), false);

        $this->assertSame([$consent->id], array_map(fn ($r) => $r->consentId, $broken));
        $this->assertSame('no_events', $broken[0]->reason);
    }

    public function test_the_database_keeps_events_insert_only(): void
    {
        $consent = $this->consent($this->patient($this->doctor, $this->clinic($this->doctor)));
        $event = $this->events->record($consent, ConsentEventType::Created, $this->doctor, 'dentist');

        $this->assertDatabaseRefuses(fn () => ConsentEvent::query()->whereKey($event->id)->update(['event' => 'finalised']), 'insert-only');
        $this->assertDatabaseRefuses(fn () => ConsentEvent::query()->whereKey($event->id)->delete(), 'insert-only');
    }

    public function test_a_chain_starts_with_created(): void
    {
        $consent = $this->consent($this->patient($this->doctor, $this->clinic($this->doctor)));

        $this->expectException(LogicException::class);
        $this->events->record($consent, ConsentEventType::PreviewOpened, $this->doctor, 'dentist');
    }

    /** @return iterable<string, array{array<string, mixed>}> */
    public static function contentMetadata(): iterable
    {
        yield 'a name' => [['patient' => 'مريض تجريبي']];
        yield 'text with spaces' => [['note' => 'Tooth 36 hurts']];
        yield 'a nested object' => [['section' => ['body_en' => 'x']]];
        yield 'a float' => [['score' => 0.5]];
        yield 'a bad key' => [['Patient Name' => 'x']];
    }

    /**
     * @param  array<string, mixed>  $metadata
     *
     * @dataProvider contentMetadata
     */
    public function test_metadata_never_holds_content_or_personal_data(array $metadata): void
    {
        $consent = $this->consent($this->patient($this->doctor, $this->clinic($this->doctor)));

        $this->expectException(InvalidArgumentException::class);
        $this->events->record($consent, ConsentEventType::Created, $this->doctor, 'dentist', $metadata);
    }

    public function test_metadata_takes_ids_counts_states_and_short_codes(): void
    {
        $consent = $this->consent($this->patient($this->doctor, $this->clinic($this->doctor)));

        $event = $this->events->record($consent, ConsentEventType::Created, $this->doctor, 'dentist', [
            'parent_id' => $consent->id, 'revision_no' => 3, 'uses_draft_content' => false, 'kind' => 'ga',
            'number' => 'DC-2026-000123-GA', 'ocr_job_id' => null, 'version_ids' => [$consent->id],
        ]);

        $this->assertSame(3, $event->metadata['revision_no']);
        $this->assertTrue($this->events->verify($consent->id)->ok);
    }
}
