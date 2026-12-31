<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ClinicStatus;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * A clinic. Demo clinics may use unapproved template versions, always watermarked (§6.6).
 *
 * @property string $id
 * @property string $name_ar
 * @property string|null $name_en
 * @property string|null $city
 * @property string|null $address
 * @property string|null $phone
 * @property string|null $licence_no
 * @property string|null $active_logo_id
 * @property int $logo_max_height_mm
 * @property bool $is_demo
 * @property string $timezone IANA zone event times are shown in
 * @property string $created_by
 * @property ClinicStatus $status
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read ClinicLogo|null $activeLogo
 */
class Clinic extends Model
{
    use HasUuids;

    protected $guarded = [];

    /** @var array<string, mixed> */
    protected $attributes = ['timezone' => self::DEFAULT_TIMEZONE];

    public const DEFAULT_TIMEZONE = 'Asia/Riyadh';

    protected function casts(): array
    {
        return [
            'status' => ClinicStatus::class,
            'is_demo' => 'boolean',
            'logo_max_height_mm' => 'integer',
        ];
    }

    /** @return HasMany<ClinicMembership, $this> */
    public function memberships(): HasMany
    {
        return $this->hasMany(ClinicMembership::class);
    }

    /** @return HasMany<ClinicLogo, $this> */
    public function logos(): HasMany
    {
        return $this->hasMany(ClinicLogo::class);
    }

    /** @return BelongsTo<ClinicLogo, $this> */
    public function activeLogo(): BelongsTo
    {
        return $this->belongsTo(ClinicLogo::class, 'active_logo_id');
    }

    /** @return HasMany<Patient, $this> */
    public function patients(): HasMany
    {
        return $this->hasMany(Patient::class);
    }

    /** @return BelongsTo<User, $this> */
    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }
}
