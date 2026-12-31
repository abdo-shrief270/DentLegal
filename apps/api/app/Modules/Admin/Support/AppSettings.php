<?php

declare(strict_types=1);

namespace App\Modules\Admin\Support;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

/** Small admin-editable settings (app_settings), cached until changed. */
final class AppSettings
{
    private const CACHE_KEY = 'app_settings.v1';

    public static function get(string $key, mixed $default = null): mixed
    {
        /** @var array<string, mixed> $all */
        $all = Cache::rememberForever(self::CACHE_KEY, fn (): array => DB::table('app_settings')->pluck('value', 'key')
            ->map(fn (string $v): mixed => json_decode($v, true))->all());

        return array_key_exists($key, $all) ? $all[$key] : $default;
    }

    /** @return array{updated_at: string|null, updated_by: string|null} */
    public static function meta(string $key): array
    {
        $row = DB::table('app_settings')->leftJoin('users', 'users.id', '=', 'app_settings.updated_by')
            ->where('key', $key)->first(['app_settings.updated_at', 'users.name']);

        return ['updated_at' => $row?->updated_at === null ? null : now()->parse($row->updated_at)->toIso8601ZuluString(), 'updated_by' => $row->name ?? null];
    }

    public static function set(string $key, mixed $value, ?string $userId): void
    {
        DB::table('app_settings')->upsert(
            [['key' => $key, 'value' => json_encode($value), 'updated_by' => $userId, 'created_at' => now(), 'updated_at' => now()]],
            ['key'], ['value', 'updated_by', 'updated_at'],
        );
        Cache::forget(self::CACHE_KEY);
    }
}
