<?php

declare(strict_types=1);

namespace App\Modules\Admin\Actions;

use App\Modules\Admin\Support\IssuedInvitation;
use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\Support\ActivationCode;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;

/**
 * «رمز دخول جديد»: a new activation code for an existing dentist who forgot their password. Entering it in the app
 * with a new password signs them out of every other device. An earlier unused code for the same dentist stops working.
 */
final class IssueAccessCode
{
    public function __construct(private readonly SendInvitation $send, private readonly AuditLogger $audit) {}

    public function __invoke(User $admin, User $dentist): IssuedInvitation
    {
        if (! $dentist->hasRole(Role::Dentist->value) || $dentist->phone_e164 === null) {
            throw ApiException::invalidState('رمز الدخول متاح لحسابات الأطباء فقط.');
        }
        if ($dentist->status !== UserStatus::Active) {
            throw ApiException::invalidState('فعّل الحساب أولًا ثم أصدر رمز الدخول.');
        }
        $code = ActivationCode::generate();
        $invitation = DB::transaction(function () use ($admin, $dentist, $code): Invitation {
            Invitation::query()->open()->where('role', Role::Dentist->value)->where('phone_e164', $dentist->phone_e164)->update(['revoked_at' => now()]);
            $invitation = Invitation::query()->create([
                'role' => Role::Dentist, 'name' => $dentist->name, 'phone_e164' => $dentist->phone_e164,
                'token_hash' => ActivationCode::hashFor($dentist->phone_e164, $code),
                'expires_at' => now()->addDays((int) config('dentlegal.invitations.access_code_days')),
                'meta' => ['reset' => true], 'invited_by' => $admin->id,
            ]);
            $this->audit->record('auth.access_code_issued', $admin, $dentist);

            return $invitation;
        });
        ($this->send)($invitation, $code);

        return new IssuedInvitation($invitation, $code);
    }
}
