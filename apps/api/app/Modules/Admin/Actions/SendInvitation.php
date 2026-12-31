<?php

declare(strict_types=1);

namespace App\Modules\Admin\Actions;

use App\Modules\Admin\Support\IssuedInvitation;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Sms\SmsGateway;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Delivers an invitation when a provider is configured: an SMS with the activation code for dentists (D13), an
 * email with the one-time link for lawyers and admins (D17). Without one (the log drivers), nothing is sent, so a
 * code or link never lands in the logs; the admin copies it from the portal and sends it by hand. A provider that
 * fails (SMTP down, bad credentials) is reported but never fails the invitation: the admin still gets the code or
 * link to send by hand.
 */
final class SendInvitation
{
    public function __construct(private readonly SmsGateway $sms) {}

    public function __invoke(Invitation $invitation, string $secret): void
    {
        try {
            $this->deliver($invitation, $secret);
        } catch (Throwable $e) {
            report($e);
        }
        $invitation->forceFill(['sent_count' => $invitation->sent_count + 1, 'last_sent_at' => now()])->save();
    }

    private function deliver(Invitation $invitation, string $secret): void
    {
        if ($invitation->role === Role::Dentist) {
            if (config('dentlegal.sms.driver') !== 'log') {
                $this->sms->send((string) $invitation->phone_e164, IssuedInvitation::dentistMessage((string) $invitation->name, $secret));
            }
        } elseif (config('mail.default') !== 'log') {
            $link = IssuedInvitation::dashboardUrl($secret);
            Mail::raw(
                "مرحبًا {$invitation->name}،\n\nتمت دعوتك إلى لوحة DentLegal. لتعيين كلمة المرور وتفعيل التحقق الثنائي افتح الرابط التالي (صالح ".
                config('dentlegal.invitations.dashboard_days')." أيام):\n{$link}\n\nإن لم تكن تتوقع هذه الرسالة فتجاهلها.",
                fn ($m) => $m->to((string) $invitation->email)->subject('دعوة إلى لوحة DentLegal'),
            );
        }
    }
}
