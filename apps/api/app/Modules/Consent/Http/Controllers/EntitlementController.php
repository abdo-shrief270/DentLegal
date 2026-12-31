<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Support\ConsentScope;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Whether the acting doctor may create and finalise new consents. Reading existing ones never depends on it. */
final class EntitlementController
{
    public function show(Request $request, ConsentEntitlement $entitlement): JsonResponse
    {
        $result = $entitlement->allows(ConsentScope::from($request)->doctor());

        // `entitled` is the name the Dental Consent app reads; builds up to 1.9.1 read only that, so both are sent.
        return response()->json(['data' => ['allowed' => $result->allowed, 'entitled' => $result->allowed, 'reason' => $result->reason]]);
    }
}
