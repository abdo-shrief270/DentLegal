<?php

declare(strict_types=1);

namespace App\Modules\Partner\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Actions\VerifyPassword;
use App\Modules\Identity\Enums\Role;
use App\Modules\Partner\ConsentProgram;
use App\Modules\Partner\SignInCodes;
use App\Support\Api\ApiException;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Str;

/**
 * DentLegal's page «المتابعة إلى Dental Consent» (GET and POST /oauth/authorize): a doctor who comes from the Dental
 * Consent app signs in here and is sent back with a code. The password is seen by DentLegal only, and checked with the
 * same limits as the app's sign-in. Nobody stays signed in here: the page asks each time.
 */
final class SignInPageController
{
    private const TEXT = [
        'ar' => [
            'title' => 'تسجيل الدخول', 'tagline' => 'الحماية القانونية لأطباء الأسنان', 'to' => 'للمتابعة إلى',
            'login' => 'رقم الجوال أو البريد الإلكتروني', 'password' => 'كلمة المرور', 'show' => 'إظهار كلمة المرور', 'submit' => 'دخول ومتابعة',
            'shares' => 'يستلم Dental Consent اسمك ورقم ترخيصك وجوالك وبريدك فقط، ولا يرى كلمة المرور.', 'cancel' => 'إلغاء والعودة إلى التطبيق', 'other' => 'English',
            'invalid_credentials' => 'بيانات الدخول غير صحيحة. تأكد من رقم الجوال أو البريد وكلمة المرور.',
            'account_locked' => 'تم إيقاف تسجيل الدخول لهذا الحساب مؤقتًا بعد محاولات خاطئة متكررة. حاول مرة أخرى بعد :minutes دقيقة.',
            'rate_limited' => 'محاولات كثيرة. حاول مرة أخرى بعد :minutes دقيقة.',
            'missing' => 'اكتب رقم الجوال أو البريد وكلمة المرور.',
            'broken' => 'تعذّر فتح صفحة الدخول', 'broken_help' => 'ارجع إلى التطبيق وحاول مرة أخرى.',
        ],
        'en' => [
            'title' => 'Sign in', 'tagline' => 'Legal protection for dentists', 'to' => 'to continue to',
            'login' => 'Mobile number or email', 'password' => 'Password', 'show' => 'Show password', 'submit' => 'Sign in and continue',
            'shares' => 'Dental Consent receives only your name, licence number, mobile number and email. It never sees your password.', 'cancel' => 'Cancel and return to the app', 'other' => 'العربية',
            'invalid_credentials' => 'These details are not right. Check your mobile number or email, and your password.',
            'account_locked' => 'Sign-in to this account is paused after repeated wrong attempts. Try again in :minutes min.',
            'rate_limited' => 'Too many attempts. Try again in :minutes min.',
            'missing' => 'Enter your mobile number or email, and your password.',
            'broken' => 'The sign-in page could not be opened', 'broken_help' => 'Go back to the app and try again.',
        ],
    ];

    public function __construct(private readonly VerifyPassword $verify, private readonly SignInCodes $codes, private readonly AuditLogger $audit) {}

    public function show(Request $request): Response|RedirectResponse
    {
        return $this->refusal($request) ?? $this->page($request);
    }

    public function submit(Request $request): Response|RedirectResponse
    {
        $refusal = $this->refusal($request);
        if ($refusal !== null) {
            return $refusal;
        }
        $login = self::input($request, 'login');
        $password = self::input($request, 'password');
        if (trim($login) === '' || $password === '' || strlen($login) > 200 || strlen($password) > 200) {
            return $this->page($request, 'missing', status: 422);
        }
        try {
            $doctor = ($this->verify)($login, $password, [Role::Dentist]);
        } catch (ApiException $e) {
            $known = in_array($e->errorCode, ['account_locked', 'rate_limited'], true) ? $e->errorCode : 'invalid_credentials';

            return $this->page($request, $known, (int) ceil((int) ($e->headers['Retry-After'] ?? 60) / 60), $e->status);
        }
        $this->audit->record('auth.partner_sign_in', $doctor, $doctor, ['client' => ConsentProgram::CLIENT]);

        return $this->back($request, ['code' => $this->codes->issue($doctor->id, self::input($request, 'redirect_uri'), self::input($request, 'code_challenge'))]);
    }

    /** What is wrong with the request itself. Sent back to the app only when the address to go to is a registered one. */
    private function refusal(Request $request): Response|RedirectResponse|null
    {
        abort_unless(ConsentProgram::signInIsOn(), 404);
        if (self::input($request, 'client_id') !== ConsentProgram::CLIENT || ! in_array(self::input($request, 'redirect_uri'), ConsentProgram::redirectUris(), true)
            || preg_match('/\A[A-Za-z0-9._~-]{16,200}\z/', self::input($request, 'state')) !== 1) {
            return $this->answer('partner.sign-in-broken', $request, 400);
        }
        if (self::input($request, 'response_type') !== 'code' || self::input($request, 'code_challenge_method') !== 'S256'
            || preg_match('/\A[A-Za-z0-9_-]{43}\z/', self::input($request, 'code_challenge')) !== 1) {
            return $this->back($request, ['error' => 'invalid_request']);
        }

        return null;
    }

    private function page(Request $request, ?string $error = null, int $minutes = 1, int $status = 200): Response
    {
        $carried = ['response_type', 'client_id', 'redirect_uri', 'state', 'code_challenge', 'code_challenge_method'];
        $params = array_combine($carried, array_map(fn (string $n): string => self::input($request, $n), $carried));

        return $this->answer('partner.sign-in', $request, $status, [
            'params' => $params, 'error' => $error, 'minutes' => max(1, $minutes), 'login' => $error === null ? '' : self::input($request, 'login'),
            'cancel' => $this->address($request, ['error' => 'access_denied']),
        ]);
    }

    /** @param array<string, mixed> $data */
    private function answer(string $view, Request $request, int $status, array $data = []): Response
    {
        $lang = self::input($request, 'lang') === 'en' ? 'en' : 'ar';
        $nonce = Str::random(32);
        // Browsers hold the redirect after a form against form-action too, so the app's own address is named there.
        $back = $view === 'partner.sign-in' ? ' '.self::origin(self::input($request, 'redirect_uri')) : '';

        return response()->view($view, [...$data, 'lang' => $lang, 't' => self::TEXT[$lang], 'nonce' => $nonce], $status, [
            'Cache-Control' => 'no-store',
            'X-Robots-Tag' => 'noindex, nofollow',
            'Content-Security-Policy' => "default-src 'none'; style-src 'nonce-{$nonce}'; script-src 'nonce-{$nonce}'; img-src 'self'; font-src 'self'; form-action 'self'{$back}; frame-ancestors 'none'; base-uri 'none'",
        ]);
    }

    /** @param array<string, string> $result */
    private function back(Request $request, array $result): RedirectResponse
    {
        return redirect()->away($this->address($request, $result), 302, ['Cache-Control' => 'no-store']);
    }

    /** @param array<string, string> $result */
    private function address(Request $request, array $result): string
    {
        $uri = self::input($request, 'redirect_uri');

        return $uri.(str_contains($uri, '?') ? '&' : '?').http_build_query([...$result, 'state' => self::input($request, 'state')]);
    }

    /** "https://host" of a web address, "scheme:" of an app's own scheme. */
    private static function origin(string $uri): string
    {
        $p = (array) parse_url($uri);
        $scheme = (string) ($p['scheme'] ?? '');

        return $scheme === 'https' ? 'https://'.($p['host'] ?? '').(isset($p['port']) ? ':'.$p['port'] : '') : $scheme.':';
    }

    private static function input(Request $request, string $name): string
    {
        $value = $request->input($name);

        return is_string($value) ? $value : '';
    }
}
