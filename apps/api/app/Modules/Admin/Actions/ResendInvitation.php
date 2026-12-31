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
use Illuminate\Support\Str;

/** «إعادة إرسال الدعوة»: extends the expiry and issues a new code or link; the old one stops working. */
final class ResendInvitation
{
    public function __construct(private readonly SendInvitation $send, private readonly AuditLogger $audit) {}

    public function __invoke(User $admin, Invitation $invitation): IssuedInvitation
    {
        if ($invitation->accepted_at !== null || $invitation->revoked_at !== null) {
            throw ApiException::invalidState('هذه الدعوة لم تعد سارية.');
        }
        $cooldown = (int) config('dentlegal.invitations.resend_cooldown_s');
        if ($invitation->last_sent_at !== null && $invitation->last_sent_at->diffInSeconds(now()) < $cooldown) {
            throw ApiException::rateLimited($cooldown - (int) $invitation->last_sent_at->diffInSeconds(now()));
        }
        $dentist = $invitation->role === Role::Dentist;
        $secret = $dentist ? ActivationCode::generate() : Str::random(48);
        $invitation->forceFill([
            'expires_at' => now()->addDays((int) config($dentist ? 'dentlegal.invitations.dentist_days' : 'dentlegal.invitations.dashboard_days')),
            'token_hash' => $dentist ? ActivationCode::hashFor((string) $invitation->phone_e164, $secret) : hash('sha256', $secret),
        ])->save();
        ($this->send)($invitation, $secret);
        $this->audit->record('invitation.resent', $admin, $invitation);

        return new IssuedInvitation($invitation, $secret);
    }
}
