<?php

declare(strict_types=1);

namespace App\Modules\Partner;

use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use Illuminate\Database\Query\Builder;
use Illuminate\Support\Facades\DB;

/** All that Dental Consent is told about a doctor, read together with its version in one statement. */
final readonly class DoctorFacts
{
    public function __construct(
        public string $id,
        public int $version,
        public bool $active,
        public ?string $name,
        public ?string $licenceNo,
        public ?string $phone,
        public ?string $email,
    ) {}

    public static function query(): Builder
    {
        return DB::table('doctor_feed as f')->join('users as u', 'u.id', '=', 'f.user_id')
            ->leftJoin('dentist_profiles as p', 'p.user_id', '=', 'f.user_id')
            ->select(['f.user_id', 'f.version', 'u.name', 'u.phone_e164', 'u.email', 'p.scfhs_license_no'])
            ->selectRaw('(u.status = ? and u.deleted_at is null and exists (select 1 from model_has_roles m join roles r on r.id = m.role_id where m.model_id = f.user_id and r.name = ?)) as active',
                [UserStatus::Active->value, Role::Dentist->value]);
    }

    public static function fromRow(\stdClass $row): self
    {
        return new self((string) $row->user_id, (int) $row->version, (bool) $row->active, $row->name, $row->scfhs_license_no, $row->phone_e164, $row->email);
    }

    /** @return array{id: string, version: int, active: bool, name: string|null, licence_no: string|null, phone: string|null, email: string|null} */
    public function toArray(): array
    {
        return ['id' => $this->id, 'version' => $this->version, 'active' => $this->active, 'name' => $this->name,
            'licence_no' => $this->licenceNo, 'phone' => $this->phone, 'email' => $this->email];
    }
}
