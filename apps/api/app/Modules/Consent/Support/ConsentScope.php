<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Request;
use LogicException;

/**
 * Who is calling a Dental Consent route and on whose data (DENTAL_CONSENT_PLAN.md §3.3). Built by the `dc.scope`
 * middleware and kept on the request; every consent query starts from `doctorId` and `clinicId`.
 */
final class ConsentScope
{
    private const ATTRIBUTE = 'dc.scope';

    private ?User $doctor = null;

    /** @param list<StaffPermission> $permissions */
    public function __construct(
        public readonly User $user,
        public readonly Role $role,
        public readonly string $doctorId,
        public readonly ?string $clinicId,
        public readonly array $permissions,
    ) {}

    public static function from(Request $request): self
    {
        return self::tryFrom($request) ?? throw new LogicException('This route needs the dc.scope middleware.');
    }

    /** Null on a `dc.scope:none` route called by an employee, who acts for no doctor there. */
    public static function tryFrom(Request $request): ?self
    {
        $scope = $request->attributes->get(self::ATTRIBUTE);

        return $scope instanceof self ? $scope : null;
    }

    public function attachTo(Request $request): void
    {
        $request->attributes->set(self::ATTRIBUTE, $this);
    }

    /** The caller is the doctor, not an employee acting for one. Only a doctor finalises. */
    public function isDoctor(): bool
    {
        return $this->role === Role::Dentist;
    }

    public function can(StaffPermission $permission): bool
    {
        return in_array($permission, $this->permissions, true);
    }

    public function doctor(): User
    {
        return $this->doctor ??= $this->isDoctor() ? $this->user : User::query()->findOrFail($this->doctorId);
    }
}
