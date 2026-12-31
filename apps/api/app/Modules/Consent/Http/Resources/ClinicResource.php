<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Models\Clinic;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Clinic */
final class ClinicResource extends JsonResource
{
    /** `$myRole` is the caller's membership role in this clinic. */
    public function __construct(Clinic $clinic, private readonly MembershipRole $myRole)
    {
        parent::__construct($clinic);
    }

    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        $logo = $this->activeLogo;

        return [
            'id' => $this->id,
            'name_ar' => $this->name_ar,
            'name_en' => $this->name_en,
            'city' => $this->city,
            'address' => $this->address,
            'phone' => $this->phone,
            'licence_no' => $this->licence_no,
            'status' => $this->status->value,
            'is_demo' => $this->is_demo,
            'logo_max_height_mm' => $this->logo_max_height_mm,
            'timezone' => $this->timezone ?? Clinic::DEFAULT_TIMEZONE,
            'active_logo' => $logo === null ? null : [
                'id' => $logo->id, 'url' => LogoResource::url($logo), 'width_px' => $logo->width_px, 'height_px' => $logo->height_px,
            ],
            'my_role' => $this->myRole->value,
            'created_at' => $this->created_at?->toIso8601ZuluString(),
        ];
    }
}
