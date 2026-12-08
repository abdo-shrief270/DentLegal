<?php

declare(strict_types=1);

namespace App\Modules\Identity\Http\Controllers;

use App\Modules\Identity\Actions\ActivateDentist;
use App\Modules\Identity\Actions\PasswordLogin;
use App\Modules\Identity\Enums\Platform;
use App\Modules\Identity\Http\Resources\MeResource;
use App\Modules\Identity\Models\User;
use App\Support\Phone;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

/** Dentist sign-in with a password (decided 6 Dec 2026: no SMS or email provider). */
final class PasswordAuthController
{
    /** Phone number or email + password → a 30-day token for this device. */
    public function login(Request $request, PasswordLogin $login): JsonResponse
    {
        $data = $request->validate([
            'login' => ['required', 'string', 'max:255'],
            'password' => ['required', 'string', 'max:255'],
            ...self::deviceRules(),
        ]);
        /** @var array{platform: string, name?: string|null, app_version?: string|null} $device */
        $device = $data['device'];

        return self::session($login($data['login'], $data['password'], $device));
    }

    /** Phone number + the activation code from the admin + a new password → signed in. */
    public function activate(Request $request, ActivateDentist $activate): JsonResponse
    {
        $data = $request->validate([
            'phone' => ['required', 'string', 'max:20'],
            'code' => ['required', 'string', 'max:20'],
            // The same rule as the dashboard's «تعيين كلمة المرور».
            'password' => ['required', 'string', 'max:255', Password::min(10)->letters()->numbers()],
            ...self::deviceRules(),
        ]);
        $phone = Phone::normalizeSaudiMobile($data['phone']) ?? throw ValidationException::withMessages(['phone' => 'رقم الجوال غير صحيح.']);
        /** @var array{platform: string, name?: string|null, app_version?: string|null} $device */
        $device = $data['device'];

        return self::session($activate($phone, $data['code'], $data['password'], $device));
    }

    /** @return array<string, mixed> */
    private static function deviceRules(): array
    {
        return [
            'device' => ['required', 'array'],
            'device.platform' => ['required', Rule::in([Platform::Ios->value, Platform::Android->value, Platform::Web->value])],
            'device.name' => ['nullable', 'string', 'max:80'],
            'device.app_version' => ['nullable', 'string', 'max:32'],
        ];
    }

    /** @param array{token: string, user: User} $result */
    private static function session(array $result): JsonResponse
    {
        $result['user']->load('dentistProfile');

        return response()->json(['data' => [
            'token' => $result['token'],
            'needs_profile' => $result['user']->needsProfile(),
            'user' => new MeResource($result['user']),
        ]]);
    }
}
