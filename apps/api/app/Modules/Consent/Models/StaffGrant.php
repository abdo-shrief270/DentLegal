<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Support\TextArray;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * A doctor's explicit permission for one clinic employee to work on the doctor's patients and consents in one clinic.
 *
 * @property string $id
 * @property string $clinic_id
 * @property string $staff_user_id
 * @property string $doctor_user_id
 * @property list<string> $permissions
 * @property string $granted_by
 * @property Carbon|null $revoked_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read User $doctor
 */
class StaffGrant extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'permissions' => TextArray::class,
            'revoked_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<Clinic, $this> */
    public function clinic(): BelongsTo
    {
        return $this->belongsTo(Clinic::class);
    }

    /** @return BelongsTo<User, $this> */
    public function staff(): BelongsTo
    {
        return $this->belongsTo(User::class, 'staff_user_id');
    }

    /** @return BelongsTo<User, $this> */
    public function doctor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'doctor_user_id');
    }

    /** @return list<StaffPermission> */
    public function grantedPermissions(): array
    {
        return array_values(array_filter(array_map(StaffPermission::tryFrom(...), $this->permissions)));
    }
}
