<?php

use App\Http\Middleware\RequireAppVersion;
use App\Http\Middleware\RequireTwoFactor;
use App\Http\Middleware\SecurityHeaders;
use App\Http\Middleware\WithholdCredentialsFromDentistWeb;
use App\Modules\Admin\Console\AiSpendAlert;
use App\Modules\Admin\Console\InviteAdmin;
use App\Modules\Citations\Console\BackfillCitations;
use App\Modules\Compliance\Console\PurgeExpiredData;
use App\Modules\Compliance\Console\SecurityCheck;
use App\Modules\Consent\Console\CleanUpOcrJobs;
use App\Modules\Consent\Console\ImportTemplates;
use App\Modules\Consent\Console\PruneOrphanFiles;
use App\Modules\Consent\Http\Middleware\ConsentIsHere;
use App\Modules\Consent\Http\Middleware\RequireConsentEntitlement;
use App\Modules\Consent\Http\Middleware\ResolveConsentScope;
use App\Modules\Credits\Console\LoadTestConsultations;
use App\Modules\Feedback\Console\AiHealthDigest;
use App\Modules\Feedback\Console\RollUpUsageStats;
use App\Modules\Nda\Http\Middleware\RequireNdaAcceptance;
use App\Modules\Partner\Console\SendDoctorFeed;
use App\Modules\Partner\Http\Middleware\RequirePartnerClient;
use App\Modules\Security\Console\ScanAiUsage;
use App\Modules\Security\Console\SecurityDigest;
use App\Modules\Security\Http\Middleware\RecordAccessDenials;
use App\Support\Api\ErrorRenderer;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Laravel\Sanctum\Http\Middleware\CheckAbilities;
use Laravel\Sanctum\Http\Middleware\CheckForAnyAbility;
use Spatie\Permission\Middleware\PermissionMiddleware;
use Spatie\Permission\Middleware\RoleMiddleware;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        // Sanctum SPA mode for the dashboard (portal.<domain>): cookie session + CSRF on API routes from stateful domains.
        $middleware->statefulApi();
        // No web login page: a guest on the API gets the JSON 401, even without `Accept: application/json`.
        $middleware->redirectGuestsTo(fn (Request $request): ?string => $request->is('api/*') ? null : '/');
        $middleware->append(SecurityHeaders::class);
        // Counts 401/403 answers per user or IP for the security events (Security module).
        $middleware->append(RecordAccessDenials::class);
        // Outermost, so it sees the CORS headers HandleCors adds (including on preflights it answers itself).
        $middleware->prepend(WithholdCredentialsFromDentistWeb::class);
        // Behind Caddy (§8): trust X-Forwarded-* only from the proxies listed in TRUSTED_PROXIES (comma-separated
        // IPs/CIDRs, e.g. the Docker network), so request()->ip() and isSecure() see the real client. Empty = none.
        $proxies = array_values(array_filter(array_map('trim', explode(',', (string) env('TRUSTED_PROXIES', '')))));
        if ($proxies !== []) {
            $middleware->trustProxies(at: $proxies);
        }
        $middleware->alias([
            'two_factor' => RequireTwoFactor::class,
            'app.version' => RequireAppVersion::class,
            'abilities' => CheckAbilities::class,
            'ability' => CheckForAnyAbility::class,
            'role' => RoleMiddleware::class,
            'permission' => PermissionMiddleware::class,
            'dc.here' => ConsentIsHere::class,
            'dc.scope' => ResolveConsentScope::class,
            'dc.entitled' => RequireConsentEntitlement::class,
            'nda' => RequireNdaAcceptance::class,
            'partner.client' => RequirePartnerClient::class,
        ]);
    })
    ->withCommands([
        RollUpUsageStats::class,
        PurgeExpiredData::class,
        SecurityCheck::class,
        BackfillCitations::class,
        InviteAdmin::class,
        AiHealthDigest::class,
        AiSpendAlert::class,
        LoadTestConsultations::class,
        ImportTemplates::class,
        CleanUpOcrJobs::class,
        PruneOrphanFiles::class,
        SecurityDigest::class,
        ScanAiUsage::class,
        SendDoctorFeed::class,
    ])
    ->withExceptions(function (Exceptions $exceptions): void {
        ErrorRenderer::register($exceptions);
    })->create();
