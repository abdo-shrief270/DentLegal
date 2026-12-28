<?php

declare(strict_types=1);

namespace App\Modules\Security\Http\Middleware;

use App\Modules\Security\SecurityMonitor;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

/**
 * Counts 401 and 403 answers per signed-in user (or IP) for the «طلبات مرفوضة كثيرة» security event. Answers that the
 * apps get routinely as part of a normal flow (the NDA gate, a required update, the portal's two-factor step) are not
 * counted.
 */
final class RecordAccessDenials
{
    private const ROUTINE = ['nda_required', 'two_factor_required', 'session_required', 'app_update_required', 'login_expired'];

    public function __construct(private readonly SecurityMonitor $monitor) {}

    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);
        $status = $response->getStatusCode();
        if ($status !== 401 && $status !== 403) {
            return $response;
        }
        try {
            $code = $response instanceof JsonResponse ? (string) data_get($response->getData(true), 'error.code', '') : '';
            if (! in_array($code, self::ROUTINE, true)) {
                $user = $request->user();
                $this->monitor->accessDenied($status, $user === null ? null : (string) $user->getAuthIdentifier(), $code);
            }
        } catch (Throwable $e) {
            report($e);
        }

        return $response;
    }
}
