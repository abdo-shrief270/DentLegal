<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Support\ValidationMessages;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;

/**
 * `POST /dc/me/verify-password` (docs/dental-consent-api.md §12.1): the staff app lock's fallback when the device has
 * no biometrics. Checks the signed-in user's own password and issues nothing. Five wrong passwords a minute per user,
 * like the sign-in, then 429 `rate_limited`. The lock protects the device and is no part of the patient's consent.
 */
final class PasswordCheckController
{
    public const MAX_FAILURES_PER_MINUTE = 5;

    public function __invoke(Request $request, AuditLogger $audit): Response
    {
        $data = $request->validate(['password' => ['required', 'string', 'max:200']], ValidationMessages::with([
            'password.required' => 'اكتب كلمة المرور.',
        ]));
        /** @var User $user */
        $user = $request->user();
        $key = 'dc.verify-password:'.$user->id;
        if (RateLimiter::tooManyAttempts($key, self::MAX_FAILURES_PER_MINUTE)) {
            throw ApiException::rateLimited(RateLimiter::availableIn($key));
        }
        if ($user->password === null || ! Hash::check((string) $data['password'], $user->password)) {
            RateLimiter::hit($key, 60);
            $audit->record('dc.app_lock.password_failed', $user, $user);

            throw new ApiException(422, 'password_incorrect', 'كلمة المرور غير صحيحة.');
        }
        RateLimiter::clear($key);

        return response()->noContent();
    }
}
