<?php

declare(strict_types=1);

namespace App\Modules\Partner\Http\Middleware;

use App\Modules\Partner\ConsentProgram;
use App\Support\Api\ApiException;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Server to server: HTTP Basic with the client `consent` and CONSENT_CLIENT_SECRET. Without a secret there is no such route. */
final class RequirePartnerClient
{
    public function handle(Request $request, Closure $next): Response
    {
        $secret = ConsentProgram::clientSecret();
        if ($secret === null) {
            throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
        }
        if ($request->getUser() !== ConsentProgram::CLIENT || ! hash_equals($secret, (string) $request->getPassword())) {
            throw new ApiException(401, 'unauthenticated', 'بيانات الدخول غير صحيحة.');
        }

        return $next($request);
    }
}
