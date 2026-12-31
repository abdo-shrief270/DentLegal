<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * One step in a consent's history. Insert-only; each row's hash covers the previous row's hash (§8.6).
 *
 * @property int $id
 * @property string $consent_id
 * @property Carbon $occurred_at
 * @property string|null $actor_id
 * @property string|null $actor_role
 * @property string $event
 * @property array<string, mixed> $metadata
 * @property string|null $prev_hash
 * @property string $hash
 */
class ConsentEvent extends Model
{
    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'occurred_at' => 'datetime',
            'metadata' => 'array',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }
}
