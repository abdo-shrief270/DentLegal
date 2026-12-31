<?php

declare(strict_types=1);

namespace App\Modules\Partner\Http\Controllers;

use App\Modules\Partner\DoctorFacts;
use App\Modules\Partner\SignInCodes;
use App\Support\Api\ApiException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * `POST /api/v1/partner/token`: Dental Consent's server hands in the code and the app's secret and gets the doctor's
 * facts. It gets no token of DentLegal: Dental Consent opens a session of its own. Every refusal looks the same.
 */
final class ExchangeCodeController
{
    public function __invoke(Request $request, SignInCodes $codes): JsonResponse
    {
        /** @var array{code: string, redirect_uri: string, code_verifier: string} $data */
        $data = $request->validate([
            'grant_type' => ['required', 'in:authorization_code'],
            'code' => ['required', 'string', 'max:200'],
            'redirect_uri' => ['required', 'string', 'max:500'],
            'code_verifier' => ['required', 'string', 'regex:/\A[A-Za-z0-9._~-]{43,128}\z/'],
        ]);
        $id = $codes->redeem($data['code'], $data['redirect_uri'], $data['code_verifier']);
        $row = $id === null ? null : DoctorFacts::query()->where('f.user_id', $id)->first();
        $facts = $row === null ? null : DoctorFacts::fromRow($row);
        if ($facts === null || ! $facts->active) { // Switched off within that minute: no way in either.
            throw new ApiException(400, 'invalid_grant', 'رمز الدخول غير صالح أو انتهت صلاحيته.');
        }

        return response()->json(['doctor' => $facts->toArray()], headers: ['Cache-Control' => 'no-store']);
    }
}
