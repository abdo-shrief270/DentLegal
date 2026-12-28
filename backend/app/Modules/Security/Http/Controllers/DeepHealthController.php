<?php

declare(strict_types=1);

namespace App\Modules\Security\Http\Controllers;

use App\Modules\Security\Health\HealthProbe;
use App\Support\Api\ApiException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * GET /api/v1/health for the uptime monitor (.github/workflows/uptime.yml): `X-Health-Token` must match HEALTH_TOKEN.
 * Without a configured token the route doesn't exist (404). 200 when every component is ok, 503 otherwise; the body
 * names the components and says ok or fail, nothing more.
 */
final class DeepHealthController
{
    public function __invoke(Request $request, HealthProbe $probe): JsonResponse
    {
        $token = (string) config('dentlegal.health.token');
        if ($token === '') {
            throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
        }
        if (! hash_equals($token, (string) $request->header('X-Health-Token'))) {
            throw new ApiException(401, 'unauthenticated', 'رمز فحص الصحة غير صحيح.');
        }
        $result = $probe->run();

        return response()->json($result, $result['status'] === 'ok' ? 200 : 503, ['Cache-Control' => 'no-store']);
    }
}
