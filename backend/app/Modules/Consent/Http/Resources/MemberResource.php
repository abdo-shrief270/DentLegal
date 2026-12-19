<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Models\ClinicMembership;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * A clinic member. Only the last four digits of the phone and a masked email: enough to tell members apart, not
 * enough to contact them from the member list.
 *
 * @mixin ClinicMembership
 */
final class MemberResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        $user = $this->user;

        return [
            'id' => $this->id,
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'phone_last4' => $user->phone_e164 === null ? null : substr($user->phone_e164, -4),
                'email' => self::maskEmail($user->email),
            ],
            'role' => $this->role->value,
            'status' => $this->status->value,
            'invited_by' => $this->invited_by,
            'created_at' => $this->created_at?->toIso8601ZuluString(),
        ];
    }

    /** "someone@example.com" → "s***@example.com". */
    public static function maskEmail(?string $email): ?string
    {
        if ($email === null || ! str_contains($email, '@')) {
            return null;
        }
        [$local, $domain] = explode('@', $email, 2);

        return mb_substr($local, 0, 1).'***@'.$domain;
    }
}
