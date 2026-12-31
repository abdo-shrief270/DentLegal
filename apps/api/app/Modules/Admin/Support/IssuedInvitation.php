<?php

declare(strict_types=1);

namespace App\Modules\Admin\Support;

use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\Invitation;

/**
 * An invitation with its secret, returned to the admin once (only a hash is stored): a dentist's activation code,
 * or the one-time link for a lawyer or admin. The admin sends it by hand (WhatsApp) when there is no SMS or email
 * provider.
 */
final readonly class IssuedInvitation
{
    public function __construct(public Invitation $invitation, public string $secret) {}

    /** @return array<string, string> */
    public function delivery(): array
    {
        return $this->invitation->role === Role::Dentist
            ? ['invite_code' => $this->secret, 'invite_message' => self::dentistMessage((string) $this->invitation->name, $this->secret)]
            : ['invite_url' => self::dashboardUrl($this->secret)];
    }

    public static function dashboardUrl(string $token): string
    {
        return rtrim((string) config('dentlegal.invitations.dashboard_url'), '/').'/invite/'.$token;
    }

    /** Ready to paste into WhatsApp. */
    public static function dentistMessage(string $name, string $code): string
    {
        return sprintf(
            "مرحبًا %s،\nتمت دعوتك إلى تطبيق DentLegal.\n1. حمّل التطبيق: %s\n2. اختر «لديّ رمز تفعيل» وأدخل رقم جوالك والرمز: %s\n3. اختر كلمة مرور.\nالرمز صالح %d يومًا ولمرة واحدة.",
            $name, config('dentlegal.invitations.app_download_url'), $code, (int) config('dentlegal.invitations.dentist_days'),
        );
    }
}
