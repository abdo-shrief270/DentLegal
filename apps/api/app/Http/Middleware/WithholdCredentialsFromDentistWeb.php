<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * The dentist web app (app.<domain>) authenticates with a bearer token and needs CORS, but never cookies. It shares the
 * site with the portal, so the browser would send a lawyer's or admin's session cookie along; CORS settings are global
 * and allow credentials for the portal. Dropping Access-Control-Allow-Credentials for this origin keeps such responses
 * unreadable there: a script injected into the web app can't act as a signed-in portal user. The Dental Consent web
 * app (consent.<domain>) is treated the same way.
 */
final class WithholdCredentialsFromDentistWeb
{
    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);

        $origin = $request->headers->get('Origin');
        foreach ([config('dentlegal.dentist_web_url'), config('dentlegal.consent_web_url')] as $tokenOnly) {
            if (is_string($tokenOnly) && $tokenOnly !== '' && $origin === $tokenOnly) {
                $response->headers->remove('Access-Control-Allow-Credentials');
            }
        }

        return $response;
    }
}
