<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Docgen\OcrFields;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Models\OcrJob;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * An OCR job as the contract shows it (docs/dental-consent-api.md §7). `fields` come from the encrypted cache and are
 * only shown while the job is `completed`; the row itself never holds them.
 *
 * @mixin OcrJob
 */
final class OcrJobResource extends JsonResource
{
    public function __construct(OcrJob $job, private readonly ?OcrFields $fields = null)
    {
        parent::__construct($job);
    }

    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        $fields = $this->status === OcrJobStatus::Completed ? $this->fields?->toArray()['fields'] : null;

        return [
            'id' => $this->id,
            'status' => $this->status->value,
            'image' => $this->image_width === null ? null : ['width' => $this->image_width, 'height' => $this->image_height],
            'fields' => $fields,
            'error_code' => $this->error_code,
            'created_at' => $this->created_at->toIso8601ZuluString(),
        ];
    }
}
