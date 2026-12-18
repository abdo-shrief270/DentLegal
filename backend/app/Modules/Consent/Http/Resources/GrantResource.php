<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Models\StaffGrant;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin StaffGrant */
final class GrantResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'doctor_user_id' => $this->doctor_user_id,
            'staff_user_id' => $this->staff_user_id,
            'permissions' => $this->permissions,
            'granted_by' => $this->granted_by,
            'created_at' => $this->created_at?->toIso8601ZuluString(),
        ];
    }
}
