<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Request;
use LogicException;

/**
 * Who is calling a Dental Consent route, as `dc.scope` checked it (the role matches the token), without the acting
 * doctor or clinic. Clinic-management routes (`dc.scope:none`) take the clinic from the URL and rely on this alone.
 */
final class ConsentCaller
{
    private const ATTRIBUTE = 'dc.caller';

    public function __construct(public readonly User $user, public readonly Role $role) {}

    public static function from(Request $request): self
    {
        $caller = $request->attributes->get(self::ATTRIBUTE);
        if (! $caller instanceof self) {
            throw new LogicException('This route needs the dc.scope middleware.');
        }

        return $caller;
    }

    public function attachTo(Request $request): void
    {
        $request->attributes->set(self::ATTRIBUTE, $this);
    }

    public function isDoctor(): bool
    {
        return $this->role === Role::Dentist;
    }
}
