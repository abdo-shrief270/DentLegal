<?php

declare(strict_types=1);

namespace App\Modules\Credits\Models;

use App\Modules\Credits\Support\Credits;
use Illuminate\Database\Eloquent\Model;

/**
 * A dentist's AI credits in micro-USD. The allowance is granted once (admins can change it); add-ons are added on
 * top and used after the allowance runs out. `held_micros` is reserved by requests still running.
 *
 * @property string $user_id
 * @property int $allowance_micros
 * @property int $allowance_used_micros
 * @property int $addon_micros
 * @property int $addon_used_micros
 * @property int $held_micros
 */
class CreditAccount extends Model
{
    protected $primaryKey = 'user_id';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'allowance_micros' => 'integer', 'allowance_used_micros' => 'integer', 'addon_micros' => 'integer',
            'addon_used_micros' => 'integer', 'held_micros' => 'integer',
        ];
    }

    public function allowanceRemaining(): int
    {
        return max(0, $this->allowance_micros - $this->allowance_used_micros);
    }

    public function addonRemaining(): int
    {
        return max(0, $this->addon_micros - $this->addon_used_micros);
    }

    public function balance(): int
    {
        return $this->allowanceRemaining() + $this->addonRemaining();
    }

    public function available(): int
    {
        return max(0, $this->balance() - $this->held_micros);
    }

    /** @return array<string, float> credits, for the API */
    public function summary(): array
    {
        return [
            'allowance' => Credits::fromMicros($this->allowance_micros),
            'allowance_used' => Credits::fromMicros($this->allowance_used_micros),
            'allowance_remaining' => Credits::fromMicros($this->allowanceRemaining()),
            'addons' => Credits::fromMicros($this->addon_micros),
            'addons_used' => Credits::fromMicros($this->addon_used_micros),
            'addons_remaining' => Credits::fromMicros($this->addonRemaining()),
            'held' => Credits::fromMicros($this->held_micros),
            'balance' => Credits::fromMicros($this->balance()),
            'available' => Credits::fromMicros($this->available()),
            'used' => Credits::fromMicros($this->allowance_used_micros + $this->addon_used_micros),
        ];
    }
}
