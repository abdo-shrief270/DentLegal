<?php

declare(strict_types=1);

namespace App\Modules\Identity\Actions;

use App\Modules\Identity\Enums\Platform;
use App\Modules\Identity\Models\User;

/**
 * A 30-day token for one device, and the device row it belongs to. A doctor's token has the `dentist` ability; a
 * Dental Consent clinic employee's is issued with `['clinic_staff']` instead, so it never reaches a DentLegal route.
 */
final class IssueDentistToken
{
    /**
     * @param  array{platform: string, name?: string|null, app_version?: string|null}  $device
     * @param  list<string>|null  $abilities  null = the doctor's abilities (config dentlegal.tokens.abilities)
     */
    public function __invoke(User $user, array $device, ?array $abilities = null): string
    {
        $token = $user->createToken(
            $device['name'] ?? $device['platform'],
            $abilities ?? config('dentlegal.tokens.abilities'),
            now()->addDays(config('dentlegal.tokens.ttl_days')),
        );
        $user->devices()->create([
            'token_id' => $token->accessToken->getKey(),
            'platform' => Platform::from($device['platform']),
            'name' => $device['name'] ?? null,
            'app_version' => $device['app_version'] ?? null,
            'last_seen_at' => now(),
        ]);
        $user->forceFill(['last_login_at' => now()])->save();

        return $token->plainTextToken;
    }
}
