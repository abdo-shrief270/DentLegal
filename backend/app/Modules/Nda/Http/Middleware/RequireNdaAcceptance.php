<?php

declare(strict_types=1);

namespace App\Modules\Nda\Http\Middleware;

use App\Modules\Identity\Models\User;
use App\Modules\Nda\NdaGate;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Dentist feature routes answer 403 `nda_required` until the dentist accepts the current NDA. Sign-out, the profile,
 * consents, the device, the NDA itself and account deletion stay outside this middleware (routes/api.php).
 */
final class RequireNdaAcceptance
{
    public function __construct(private readonly NdaGate $gate) {}

    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if ($user instanceof User && ($pending = $this->gate->pendingFor($user)) !== null) {
            throw NdaGate::required($pending);
        }

        return $next($request);
    }
}
