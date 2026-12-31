<?php

declare(strict_types=1);

namespace App\Modules\Ai;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

/**
 * Which Claude model and effort each use of AI runs on: the admin's choice (ai_settings) or the default in
 * config('dentlegal.ai.uses'). Sent to ai-svc as `llm` with every request, so a change applies to the next request.
 */
final class AiSettings
{
    private const CACHE_KEY = 'ai_settings.v1';

    /** @return list<string> */
    public static function uses(): array
    {
        return array_keys((array) config('dentlegal.ai.uses'));
    }

    /** @return array{model: string, effort: string} */
    public static function for(string $use): array
    {
        $all = self::all();
        if (! isset($all[$use])) {
            throw new \InvalidArgumentException("unknown AI use {$use}");
        }

        return ['model' => $all[$use]['model'], 'effort' => $all[$use]['effort']];
    }

    /** @return array<string, array{model: string, effort: string, customised: bool, updated_at: string|null, updated_by: string|null}> */
    public static function all(): array
    {
        /** @var array<string, array{model: string, effort: string, updated_at: string|null, updated_by: string|null}> $rows */
        $rows = Cache::rememberForever(self::CACHE_KEY, fn (): array => DB::table('ai_settings')->get()
            ->mapWithKeys(fn (object $r): array => [(string) $r->use => [
                'model' => (string) $r->model,
                'effort' => (string) $r->effort,
                'updated_at' => $r->updated_at !== null ? (string) $r->updated_at : null,
                'updated_by' => $r->updated_by !== null ? (string) $r->updated_by : null,
            ]])->all());

        $out = [];
        foreach ((array) config('dentlegal.ai.uses') as $use => $default) {
            $row = $rows[$use] ?? null;
            // A stored model that was later removed from the list falls back to the default instead of failing requests.
            $usable = $row !== null && isset(config('dentlegal.ai.models')[$row['model']]);
            $out[(string) $use] = [
                'model' => $usable ? $row['model'] : (string) $default['model'],
                'effort' => $usable ? $row['effort'] : (string) $default['effort'],
                'customised' => $usable,
                'updated_at' => $row['updated_at'] ?? null,
                'updated_by' => $row['updated_by'] ?? null,
            ];
        }

        return $out;
    }

    public static function set(string $use, string $model, string $effort, ?string $actorId): void
    {
        DB::table('ai_settings')->upsert(
            [['use' => $use, 'model' => $model, 'effort' => $effort, 'updated_by' => $actorId, 'created_at' => now(), 'updated_at' => now()]],
            ['use'],
            ['model', 'effort', 'updated_by', 'updated_at'],
        );
        Cache::forget(self::CACHE_KEY);
    }
}
