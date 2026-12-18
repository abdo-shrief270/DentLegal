<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Middleware;

use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Support\ConsentScope;
use App\Support\Api\ApiException;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * `dc.entitled`: the acting doctor must be entitled to Dental Consent. Only for routes that create, customise, sign
 * or finalise. Never on read, search, download or verification routes: history stays available (§3.4).
 */
final class RequireConsentEntitlement
{
    public function __construct(private readonly ConsentEntitlement $entitlement) {}

    public function handle(Request $request, Closure $next): Response
    {
        // Under `dc.scope:none` an employee has no acting doctor, so nothing is created in their name.
        $scope = ConsentScope::tryFrom($request) ?? throw ApiException::forbidden();
        $result = $this->entitlement->allows($scope->doctor());
        if (! $result->allowed) {
            throw new ApiException(403, 'entitlement_required', 'لا يمكن إنشاء إقرارات جديدة بهذا الحساب حاليًا.', ['reason' => $result->reason]);
        }

        return $next($request);
    }
}
