<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Models\ClinicLogo;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\URL;

/** @mixin ClinicLogo */
final class LogoResource extends JsonResource
{
    /** Like the documents module's view links: 5 minutes, and the signature is the only check. */
    public const URL_TTL_MINUTES = 5;

    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'url' => self::url($this->resource),
            'width_px' => $this->width_px,
            'height_px' => $this->height_px,
            'original_mime' => $this->original_mime,
            'created_at' => $this->created_at->toIso8601ZuluString(),
        ];
    }

    public static function url(ClinicLogo $logo): string
    {
        return URL::temporarySignedRoute('dc.logos.file', now()->addMinutes(self::URL_TTL_MINUTES), ['logo' => $logo->id]);
    }
}
