<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Actions\ActivateStaff;
use App\Modules\Identity\Http\Controllers\PasswordAuthController;
use App\Support\Phone;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

/** POST /dc/staff/activate: public, throttled like /auth/activate. The response has the shape of /auth/login's. */
final class StaffActivationController
{
    public function __invoke(Request $request, ActivateStaff $activate): JsonResponse
    {
        $data = $request->validate([
            'phone' => ['required', 'string', 'max:20'],
            'access_code' => ['required', 'string', 'max:20'],
            // The same rule as the dentist activation.
            'password' => ['required', 'string', 'max:255', 'confirmed', Password::min(10)->letters()->numbers()],
            ...PasswordAuthController::deviceRules(),
        ]);
        $phone = Phone::normalizeSaudiMobile((string) $data['phone']) ?? throw ValidationException::withMessages(['phone' => 'رقم الجوال غير صحيح.']);
        /** @var array{platform: string, name?: string|null, app_version?: string|null} $device */
        $device = $data['device'];

        return PasswordAuthController::session($activate($phone, (string) $data['access_code'], (string) $data['password'], $device));
    }
}
