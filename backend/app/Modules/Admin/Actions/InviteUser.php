<?php

declare(strict_types=1);

namespace App\Modules\Admin\Actions;

use App\Modules\Admin\Support\IssuedInvitation;
use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\Support\ActivationCode;
use App\Support\Api\ApiException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * «دعوة طبيب» / «دعوة محامٍ» (PROJECT1_PLAN.md S7.1). A dentist gets an activation code bound to their phone number
 * (they enter it in the app with a new password); a lawyer gets a one-time link to set a password and enrol
 * two-factor. The code or link is returned once to the admin, who sends it by hand when no SMS or email provider is
 * configured (decided 6 Dec 2026).
 */
final class InviteUser
{
    public function __construct(private readonly SendInvitation $send, private readonly AuditLogger $audit) {}

    /** @param array{name: string, phone_e164: string, email?: string|null, specialty?: string|null, city?: string|null} $data */
    public function dentist(User $admin, array $data): IssuedInvitation
    {
        if (User::query()->withTrashed()->where('phone_e164', $data['phone_e164'])->exists()) {
            throw new ApiException(409, 'already_registered', 'هذا الرقم مسجّل لحساب قائم.');
        }
        $email = isset($data['email']) && $data['email'] !== '' ? mb_strtolower($data['email']) : null;
        if ($email !== null && User::query()->withTrashed()->where('email', $email)->exists()) {
            throw new ApiException(409, 'already_registered', 'هذا البريد مسجّل لحساب قائم.');
        }
        $code = ActivationCode::generate();

        return $this->create($admin, [
            'role' => Role::Dentist, 'name' => $data['name'], 'phone_e164' => $data['phone_e164'], 'email' => $email,
            'token_hash' => ActivationCode::hashFor($data['phone_e164'], $code),
            'expires_at' => now()->addDays((int) config('dentlegal.invitations.dentist_days')),
            'meta' => ['specialty' => $data['specialty'] ?? null, 'city' => $data['city'] ?? null],
        ], $code);
    }

    /** @param array{name: string, email: string, license_no: string, firm_name?: string|null} $data */
    public function lawyer(User $admin, array $data): IssuedInvitation
    {
        $email = mb_strtolower($data['email']);
        if (User::query()->withTrashed()->where('email', $email)->exists()) {
            throw new ApiException(409, 'already_registered', 'هذا البريد مسجّل لحساب قائم.');
        }
        if (Invitation::query()->open()->where('email', $email)->exists()) {
            throw new ApiException(409, 'already_invited', 'توجد دعوة سارية لهذا البريد. استخدم «إعادة إرسال الدعوة».');
        }
        $token = Str::random(48);

        return $this->create($admin, [
            'role' => Role::Lawyer, 'name' => $data['name'], 'email' => $email, 'token_hash' => hash('sha256', $token),
            'expires_at' => now()->addDays((int) config('dentlegal.invitations.dashboard_days')),
            'meta' => ['license_no' => $data['license_no'], 'firm_name' => $data['firm_name'] ?? null],
        ], $token);
    }

    /** «دعوة مشرف» (super admins only): a one-time link like a lawyer's, for one admin role. */
    public function admin(User $admin, string $name, string $email, Role $role): IssuedInvitation
    {
        if (! $role->isAdmin()) {
            throw ApiException::invalidState('هذا ليس دورًا إداريًا.');
        }
        $email = mb_strtolower($email);
        if (User::query()->withTrashed()->where('email', $email)->exists()) {
            throw new ApiException(409, 'already_registered', 'هذا البريد مسجّل لحساب قائم.');
        }
        if (Invitation::query()->open()->where('email', $email)->exists()) {
            throw new ApiException(409, 'already_invited', 'توجد دعوة سارية لهذا البريد. استخدم «إعادة إرسال الدعوة».');
        }
        $token = Str::random(48);

        return $this->create($admin, [
            'role' => $role, 'name' => $name, 'email' => $email, 'token_hash' => hash('sha256', $token),
            'expires_at' => now()->addDays((int) config('dentlegal.invitations.dashboard_days')), 'meta' => [],
        ], $token);
    }

    /** @param array<string, mixed> $attributes */
    private function create(User $admin, array $attributes, string $secret): IssuedInvitation
    {
        try {
            $invitation = DB::transaction(function () use ($admin, $attributes): Invitation {
                $invitation = Invitation::query()->create([...$attributes, 'invited_by' => $admin->id]);
                $this->audit->record('invitation.created', $admin, $invitation, ['role' => $invitation->role->value]);

                return $invitation;
            });
        } catch (UniqueConstraintViolationException) {
            throw new ApiException(409, 'already_invited', 'توجد دعوة سارية لهذا الرقم. استخدم «إعادة إرسال الدعوة».');
        }
        ($this->send)($invitation, $secret);

        return new IssuedInvitation($invitation, $secret);
    }
}
