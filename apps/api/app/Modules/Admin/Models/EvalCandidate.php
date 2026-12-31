<?php

declare(strict_types=1);

namespace App\Modules\Admin\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;

/**
 * A synthetic eval question an admin wrote from a poorly rated answer (tests/eval/datasets format). Never the dentist's
 * own text: the admin rewrites it so the eval sets stay free of real patient data.
 *
 * @property string $id
 * @property string|null $rating_id
 * @property string $topic
 * @property string $question
 * @property bool $answerable
 * @property list<array{source: string, article?: int, paragraph?: string}> $gold
 * @property string|null $notes
 * @property Carbon $created_at
 */
class EvalCandidate extends Model
{
    use HasUuids;

    protected $fillable = ['rating_id', 'topic', 'question', 'answerable', 'gold', 'notes', 'created_by'];

    protected function casts(): array
    {
        return ['answerable' => 'boolean', 'gold' => 'array'];
    }
}
