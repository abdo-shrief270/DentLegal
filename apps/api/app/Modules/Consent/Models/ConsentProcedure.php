<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * A procedure covered by a consent, with the template version its text came from.
 *
 * @property string $id
 * @property string $consent_id
 * @property string $procedure_id
 * @property string $template_version_id
 * @property int $ordinal
 * @property array<string, string|null> $placeholders
 * @property array<string, mixed> $fields The doctor's answers to the template's fields (App\Modules\Consent\Library\TemplateFields).
 */
class ConsentProcedure extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'ordinal' => 'integer',
            'placeholders' => 'array',
            'fields' => 'array',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }

    /** @return BelongsTo<Procedure, $this> */
    public function procedure(): BelongsTo
    {
        return $this->belongsTo(Procedure::class);
    }

    /** @return BelongsTo<TemplateVersion, $this> */
    public function templateVersion(): BelongsTo
    {
        return $this->belongsTo(TemplateVersion::class, 'template_version_id');
    }
}
