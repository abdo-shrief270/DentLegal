<?php

declare(strict_types=1);

namespace App\Modules\Identity\Actions;

use App\Modules\Identity\Enums\Platform;
use App\Modules\Identity\Models\User;

/** A 30-day token with the `dentist` ability for one device, and the device row it belongs to. */
final class IssueDentistToken
{
    /** @param array{platform: string, name?: string|null, app_version?: string|null} $device */
    public function __invoke(User $user, array $device): string
    {
        $token = $user->createToken(
            $device['name'] ?? $device['platform'],
            config('dentlegal.tokens.abilities'),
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
