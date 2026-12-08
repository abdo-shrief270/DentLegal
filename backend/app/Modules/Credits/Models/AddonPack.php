<?php

declare(strict_types=1);

namespace App\Modules\Credits\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

/**
 * An add-on an admin can grant (payment happens outside the app; the price is for reference).
 *
 * @property string $id
 * @property string $name
 * @property int $credits
 * @property string|null $price_sar
 * @property string|null $description
 * @property bool $active
 */
class AddonPack extends Model
{
    use HasUuids;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['credits' => 'integer', 'active' => 'boolean'];
    }

    /** @return array<string, mixed> */
    public function toApi(): array
    {
        return [
            'id' => $this->id, 'name' => $this->name, 'credits' => $this->credits,
            'price_sar' => $this->price_sar !== null ? (float) $this->price_sar : null,
            'description' => $this->description, 'active' => $this->active,
        ];
    }
}
