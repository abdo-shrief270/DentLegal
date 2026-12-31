<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Identity\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use InvalidArgumentException;
use LogicException;

/**
 * The only writer of `consent_events` (DENTAL_CONSENT_PLAN.md §4.2, §8.6): insert-only rows, hash-chained per consent.
 *
 * `hash = sha256(prev_hash . canonical_json(row))`, where `prev_hash` is the hash of the previous event **of the same
 * consent** (null for its first event, which is always `created`) and the canonical JSON holds consent_id,
 * occurred_at (UTC, whole seconds, as the column stores it), actor_id, actor_role, event and the metadata with its keys sorted. The bigserial id
 * is left out: it is assigned by the insert and only orders the rows.
 *
 * Why per consent and not one global chain: the plan describes each consent's trail as its own piece of evidence
 * (the migration's "per-consent event chain", the evidence repository of §8.5 stores "the event trail" of one consent),
 * so one consent's chain can be exported and checked on its own without anyone else's events. A global chain would
 * also serialise every event of every clinic behind one lock. What a per-consent chain gives up (spotting a whole
 * chain removed) is covered by the insert-only triggers and by the verifier's rule that a chain starts with `created`.
 *
 * Appends lock the consent row first, so two events of one consent can't both read the same previous hash and fork
 * the chain. Metadata holds ids, counts, states and short codes only: no text, no names, no identifiers (enforced
 * below, so a careless caller fails loudly instead of leaking content into evidence).
 */
final class ConsentEvents
{
    private const METADATA_KEY = '/^[a-z][a-z0-9_]{0,39}$/';

    /** Ids, enum values, version numbers, `DC-2026-000123`: Latin letters, digits and . _ : - only, no spaces. */
    private const METADATA_STRING = '/^[A-Za-z0-9][A-Za-z0-9_.:\-]{0,63}$/';

    private const METADATA_LIST_MAX = 50;

    /** @param array<string, mixed> $metadata */
    public function record(ConsentRecord|string $consent, ConsentEventType $event, ?User $actor, ?string $actorRole, array $metadata = []): ConsentEvent
    {
        $consentId = $consent instanceof ConsentRecord ? $consent->id : $consent;
        self::assertSafeMetadata($metadata);

        return DB::transaction(function () use ($consentId, $event, $actor, $actorRole, $metadata): ConsentEvent {
            DB::table('consent_records')->where('id', $consentId)->lockForUpdate()->value('id')
                ?? throw new LogicException('Events are recorded for an existing consent.');
            $prev = DB::table('consent_events')->where('consent_id', $consentId)->orderByDesc('id')->value('hash');
            $prev = is_string($prev) ? $prev : null;
            if ($prev === null && $event !== ConsentEventType::Created) {
                throw new LogicException('A consent\'s event chain starts with created.');
            }

            $row = [
                'consent_id' => $consentId,
                'occurred_at' => self::timestamp(CarbonImmutable::now('UTC')->startOfSecond()),
                'actor_id' => $actor?->id,
                'actor_role' => $actorRole,
                'event' => $event->value,
                'metadata' => $metadata,
            ];
            $id = DB::table('consent_events')->insertGetId([
                ...$row,
                'metadata' => json_encode((object) $metadata, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR),
                'prev_hash' => $prev,
                'hash' => self::hash($prev, $row),
            ]);

            return ConsentEvent::query()->findOrFail($id);
        });
    }

    /**
     * Re-checks one consent's chain: links, hashes, and that it starts with `created`. For the nightly job (§8.6).
     */
    public function verify(string $consentId): ChainVerification
    {
        $prev = null;
        $checked = 0;
        foreach (DB::table('consent_events')->where('consent_id', $consentId)->orderBy('id')->cursor() as $e) {
            $row = [
                'consent_id' => (string) $e->consent_id,
                'occurred_at' => self::timestamp(CarbonImmutable::parse((string) $e->occurred_at)->utc()),
                'actor_id' => $e->actor_id === null ? null : (string) $e->actor_id,
                'actor_role' => $e->actor_role === null ? null : (string) $e->actor_role,
                'event' => (string) $e->event,
                'metadata' => (array) json_decode((string) $e->metadata, true, 512, JSON_THROW_ON_ERROR),
            ];
            $id = (int) $e->id;
            if ($checked === 0 && $row['event'] !== ConsentEventType::Created->value) {
                return ChainVerification::broken($consentId, $checked, $id, 'first_event_not_created');
            }
            if ($e->prev_hash !== $prev) {
                return ChainVerification::broken($consentId, $checked, $id, 'prev_hash_mismatch');
            }
            if (! hash_equals(self::hash($prev, $row), (string) $e->hash)) {
                return ChainVerification::broken($consentId, $checked, $id, 'hash_mismatch');
            }
            $prev = (string) $e->hash;
            $checked++;
        }

        return ChainVerification::intact($consentId, $checked);
    }

    /**
     * Every consent's chain; yields only the broken ones. A consent with no events at all is broken too: `created` is
     * written in the transaction that creates the record.
     *
     * @return iterable<ChainVerification>
     */
    public function brokenChains(): iterable
    {
        foreach (DB::table('consent_records')->orderBy('id')->lazyById(500, 'id') as $consent) {
            $result = $this->verify((string) $consent->id);
            if ($result->checked === 0 && $result->ok) {
                yield ChainVerification::broken((string) $consent->id, 0, null, 'no_events');
            } elseif (! $result->ok) {
                yield $result;
            }
        }
    }

    /** @param array<string, mixed> $row */
    public static function hash(?string $prevHash, array $row): string
    {
        return hash('sha256', ($prevHash ?? '').self::canonical($row));
    }

    /** @param array<string, mixed> $row */
    public static function canonical(array $row): string
    {
        $metadata = $row['metadata'] ?? [];
        $canonical = [
            'consent_id' => $row['consent_id'],
            'occurred_at' => $row['occurred_at'],
            'actor_id' => $row['actor_id'],
            'actor_role' => $row['actor_role'],
            'event' => $row['event'],
            'metadata' => (object) self::sortKeys(is_array($metadata) ? $metadata : []),
        ];

        return json_encode($canonical, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
    }

    /** @param array<array-key, mixed> $metadata */
    public static function assertSafeMetadata(array $metadata): void
    {
        foreach ($metadata as $key => $value) {
            if (! is_string($key) || preg_match(self::METADATA_KEY, $key) !== 1) {
                throw new InvalidArgumentException('Event metadata keys are short snake_case names.');
            }
            $values = is_array($value) && array_is_list($value) && count($value) <= self::METADATA_LIST_MAX ? $value : [$value];
            foreach ($values as $v) {
                $ok = $v === null || is_bool($v) || is_int($v) || (is_string($v) && preg_match(self::METADATA_STRING, $v) === 1);
                if (! $ok) {
                    throw new InvalidArgumentException("Event metadata '{$key}' must be an id, a count, a state or a short code: never content.");
                }
            }
        }
    }

    private static function timestamp(CarbonImmutable $at): string
    {
        // The column keeps whole seconds; the id orders events within one second.
        return $at->format('Y-m-d\TH:i:s\Z');
    }

    /**
     * @param  array<array-key, mixed>  $value
     * @return array<array-key, mixed>
     */
    private static function sortKeys(array $value): array
    {
        if (! array_is_list($value)) {
            ksort($value, SORT_STRING);
        }

        return array_map(fn (mixed $v): mixed => is_array($v) ? self::sortKeys($v) : $v, $value);
    }
}
