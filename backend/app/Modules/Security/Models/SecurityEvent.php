<?php

declare(strict_types=1);

namespace App\Modules\Security\Models;

use App\Modules\Identity\Models\User;
use App\Modules\Security\SecurityEventType;
use App\Modules\Security\Severity;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Append-only (a database trigger rejects UPDATE and DELETE, except retention after two years).
 *
 * @property int $id
 * @property SecurityEventType $type
 * @property Severity $severity
 * @property string|null $user_id
 * @property string|null $ip
 * @property array<string, mixed> $details
 * @property Carbon $created_at
 */
class SecurityEvent extends Model
{
    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return ['type' => SecurityEventType::class, 'severity' => Severity::class, 'details' => 'array', 'created_at' => 'datetime'];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class)->withTrashed();
    }
}
