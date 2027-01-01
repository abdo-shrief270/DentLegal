<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Middleware;

use App\Support\Api\ApiException;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Dental Consent moves to a program of its own (infrastructure, docs/plans/consent-move.md). From that day nothing may be
 * read or written here any more, so that a consent is never in two places; an
 * app from before shows the sentence below.
 */
final class ConsentIsHere
{
    public function handle(Request $request, Closure $next): Response
    {
        if ((bool) config('dentlegal.consent_program.moved')) {
            throw new ApiException(426, 'app_update_required', 'يتوفر إصدار أحدث من التطبيق. حدّث التطبيق للمتابعة.');
        }

        return $next($request);
    }
}
