<?php

declare(strict_types=1);

namespace App\Modules\Credits\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

/**
 * Credits reserved for one AI request (a consultation answer, or a case's analysis + draft) before it runs.
 *
 * @property string $id
 * @property string $user_id
 * @property string $purpose
 * @property string $subject_type
 * @property string $subject_id
 * @property int $amount_micros
 * @property int $charged_micros
 * @property string $status
 */
class CreditHold extends Model
{
    use HasUuids;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['amount_micros' => 'integer', 'charged_micros' => 'integer'];
    }

    public function remaining(): int
    {
        return $this->status === 'active' ? $this->amount_micros - $this->charged_micros : 0;
    }

    public static function forSubject(Model $subject): ?self
    {
        return self::query()->where('subject_type', class_basename($subject))->where('subject_id', (string) $subject->getKey())
            ->latest('created_at')->first();
    }
}
