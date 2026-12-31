<?php

declare(strict_types=1);

namespace App\Modules\Partner;

use Illuminate\Support\Facades\Cache;

/**
 * The codes between DentLegal's sign-in page and Dental Consent (OAuth 2.0 authorization code with PKCE, S256 only):
 * good for a minute, used once, and worth nothing without the secret that the app kept. Only a hash of a code is kept.
 */
final class SignInCodes
{
    public const SECONDS = 60;

    public function issue(string $userId, string $redirectUri, string $challenge): string
    {
        $code = bin2hex(random_bytes(32));
        Cache::put(self::key($code), ['user_id' => $userId, 'redirect_uri' => $redirectUri, 'challenge' => $challenge], self::SECONDS);

        return $code;
    }

    /** The account a code was made for, or null. A code is gone after the first try, right or wrong. */
    public function redeem(string $code, string $redirectUri, string $verifier): ?string
    {
        // add() is one step in the cache: of two tries at the same moment only one gets through.
        if (! Cache::add(self::key($code).':used', true, 2 * self::SECONDS)) {
            return null;
        }
        $kept = Cache::pull(self::key($code));
        if (! is_array($kept) || $kept['redirect_uri'] !== $redirectUri || ! hash_equals($kept['challenge'], self::challenge($verifier))) {
            return null;
        }

        return $kept['user_id'];
    }

    public static function challenge(string $verifier): string
    {
        return rtrim(strtr(base64_encode(hash('sha256', $verifier, true)), '+/', '-_'), '=');
    }

    private static function key(string $code): string
    {
        return 'partner:code:'.hash('sha256', $code);
    }
}
