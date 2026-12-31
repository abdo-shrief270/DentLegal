<?php

declare(strict_types=1);

namespace App\Modules\Partner\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Actions\VerifyPassword;
use App\Modules\Identity\Enums\Role;
use App\Modules\Partner\ConsentProgram;
use App\Modules\Partner\DoctorFacts;
use App\Support\Api\ApiException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * `POST /api/v1/partner/sign-in`: a doctor typed their DentLegal login and password in Dental Consent, and its server
 * asks whether they are right. The answer is the doctor's facts and no token of DentLegal. Same limits, lock-out and
 * audit log as the app's own sign-in. Behind RequirePartnerClient.
 */
final class DoctorSignInController
{
    public function __invoke(Request $request, VerifyPassword $verify, AuditLogger $audit): JsonResponse
    {
        /** @var array{login: string, password: string} $data */
        $data = $request->validate([
            'login' => ['required', 'string', 'max:200'],
            'password' => ['required', 'string', 'max:200'],
        ]);
        $doctor = $verify($data['login'], $data['password'], [Role::Dentist], partner: true);
        $row = DoctorFacts::query()->where('f.user_id', $doctor->id)->first();
        $facts = $row === null ? null : DoctorFacts::fromRow($row);
        if ($facts === null || ! $facts->active) {
            throw new ApiException(422, 'invalid_credentials', 'بيانات الدخول غير صحيحة. تأكد من رقم الجوال أو البريد وكلمة المرور.');
        }
        $audit->record('auth.partner_sign_in', $doctor, $doctor, ['client' => ConsentProgram::CLIENT]);

        return response()->json(['doctor' => $facts->toArray()], headers: ['Cache-Control' => 'no-store']);
    }
}
