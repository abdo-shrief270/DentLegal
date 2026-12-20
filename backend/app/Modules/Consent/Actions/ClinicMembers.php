<?php

declare(strict_types=1);

namespace App\Modules\Consent\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\ClinicStaffInvite;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Consent\Support\StaffAccessCode;
use App\Modules\Identity\Actions\PasswordLogin;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * Members of a clinic (docs/dental-consent-api.md §2): doctors and admins join by their DentLegal login, employees
 * by a one-time access code. Only an owner touches an owner's membership or makes someone owner, and the clinic always
 * keeps one active owner. Audit metadata carries ids, roles and states only.
 */
final class ClinicMembers
{
    public function __construct(private readonly AuditLogger $audit) {}

    /** An existing, active dentist joins as doctor or admin. */
    public function addDoctor(ClinicMembership $by, string $login, MembershipRole $role): ClinicMembership
    {
        $identifier = PasswordLogin::identifier($login);
        $user = $identifier === null ? null : User::query()
            ->where(str_contains($identifier, '@') ? 'email' : 'phone_e164', $identifier)->first();
        if ($user !== null && $user->isActive() && ! $user->hasRole(Role::Dentist->value)) {
            FieldErrors::fail('login', 'not_a_dentist', 'هذا الحساب ليس حساب طبيب؛ يُضاف الأطباء فقط بهذه الطريقة.');
        }
        if ($user === null || ! $user->isActive()) {
            FieldErrors::fail('login', 'not_found', 'لا يوجد طبيب فعّال بهذا الرقم أو البريد.');
        }
        $this->assertNotMember($by->clinic, $user, 'login');

        return DB::transaction(function () use ($by, $user, $role): ClinicMembership {
            $membership = ClinicMembership::query()->create([
                'clinic_id' => $by->clinic_id, 'user_id' => $user->id, 'role' => $role, 'status' => MembershipStatus::Active, 'invited_by' => $by->user_id,
            ]);
            $this->audit->record('dc.member.added', $by->user, $membership, ['clinic_id' => $by->clinic_id, 'role' => $role->value]);

            return $membership;
        });
    }

    /**
     * An employee is invited by name and phone. The user row is made now (status invited, role clinic_staff) because
     * a membership needs one; an employee who already works in another clinic keeps their account.
     *
     * @return array{membership: ClinicMembership, code: string, expires_at: Carbon}
     */
    public function inviteStaff(ClinicMembership $by, string $name, string $phone): array
    {
        $user = User::query()->withTrashed()->where('phone_e164', $phone)->first();
        if ($user !== null && ($user->trashed() || ! $user->hasRole(Role::ClinicStaff->value) || $user->roles()->count() > 1)) {
            // A DentLegal doctor joins by login as a doctor, never as an employee: one account, one kind of token.
            FieldErrors::fail('phone', 'belongs_to_other_account', 'هذا الرقم مسجّل بحساب آخر في المنصة؛ أضفه كطبيب أو استخدم رقمًا آخر.');
        }
        if ($user !== null) {
            $this->assertNotMember($by->clinic, $user, 'phone');
        }

        return DB::transaction(function () use ($by, $user, $name, $phone): array {
            if ($user === null) {
                $user = User::query()->create(['name' => $name, 'phone_e164' => $phone, 'status' => UserStatus::Invited]);
                $user->assignRole(Role::ClinicStaff->value);
            }
            $membership = ClinicMembership::query()->create([
                'clinic_id' => $by->clinic_id, 'user_id' => $user->id, 'role' => MembershipRole::Staff, 'status' => MembershipStatus::Pending, 'invited_by' => $by->user_id,
            ]);
            $this->audit->record('dc.member.invited', $by->user, $membership, ['clinic_id' => $by->clinic_id, 'role' => MembershipRole::Staff->value]);

            return ['membership' => $membership, ...$this->issueCode($by, $membership)];
        });
    }

    /**
     * A new access code for an employee; any code still open stops working.
     *
     * @return array{code: string, expires_at: Carbon}
     */
    public function reissueCode(ClinicMembership $by, ClinicMembership $member): array
    {
        if ($member->role !== MembershipRole::Staff) {
            throw ApiException::invalidState('رموز الدخول للموظفين فقط.');
        }

        return DB::transaction(fn (): array => $this->issueCode($by, $member));
    }

    /** @param array{role?: MembershipRole, status?: MembershipStatus} $changes */
    public function update(ClinicMembership $by, ClinicMembership $member, array $changes): ClinicMembership
    {
        $role = $changes['role'] ?? $member->role;
        $status = $changes['status'] ?? $member->status;
        $this->assertMayTouch($by, $member, $role);
        // The membership role must fit the account: employees stay staff, doctors never become staff.
        if (($member->role === MembershipRole::Staff) !== ($role === MembershipRole::Staff)) {
            FieldErrors::fail('role', 'role_change_not_allowed', 'لا يمكن تحويل موظف إلى طبيب أو العكس.');
        }
        if ($status === MembershipStatus::Pending && $member->status !== MembershipStatus::Pending) {
            FieldErrors::fail('status', 'invalid', 'حالة غير صحيحة.');
        }

        return DB::transaction(function () use ($by, $member, $role, $status): ClinicMembership {
            $this->lockClinic($member->clinic_id);
            if ($role !== MembershipRole::Owner || $status !== MembershipStatus::Active) {
                $this->assertNotLastOwner($member);
            }
            $from = ['role' => $member->role->value, 'status' => $member->status->value];
            $member->fill(['role' => $role, 'status' => $status]);
            if ($member->isDirty()) {
                $member->save();
                $this->audit->record('dc.member.updated', $by->user, $member, [
                    'clinic_id' => $member->clinic_id, 'from' => $from, 'to' => ['role' => $role->value, 'status' => $status->value],
                ]);
            }

            return $member;
        });
    }

    /** Removes a member and revokes every grant they hold or gave in this clinic. */
    public function remove(ClinicMembership $by, ClinicMembership $member): void
    {
        $this->assertMayTouch($by, $member, $member->role);

        DB::transaction(function () use ($by, $member): void {
            $this->lockClinic($member->clinic_id);
            $this->assertNotLastOwner($member);
            $revoked = StaffGrant::query()->where('clinic_id', $member->clinic_id)->whereNull('revoked_at')
                ->where(fn ($q) => $q->where('staff_user_id', $member->user_id)->orWhere('doctor_user_id', $member->user_id))
                ->update(['revoked_at' => now(), 'updated_at' => now()]);
            $member->delete();
            $this->audit->record('dc.member.removed', $by->user, $member, [
                'clinic_id' => $member->clinic_id, 'role' => $member->role->value, 'grants_revoked' => $revoked,
            ]);
        });
    }

    /** @return array{code: string, expires_at: Carbon} */
    private function issueCode(ClinicMembership $by, ClinicMembership $member): array
    {
        $phone = $member->user->phone_e164 ?? throw ApiException::invalidState('لا يوجد رقم جوال لهذا الموظف.');
        ClinicStaffInvite::query()->where('membership_id', $member->id)->whereNull('used_at')->whereNull('revoked_at')
            ->update(['revoked_at' => now()]);
        $code = StaffAccessCode::generate();
        $expires = now()->addHours(StaffAccessCode::TTL_HOURS);
        $invite = ClinicStaffInvite::query()->create([
            'membership_id' => $member->id, 'code_hash' => StaffAccessCode::hashFor($phone, $code), 'expires_at' => $expires, 'created_by' => $by->user_id,
        ]);
        $this->audit->record('dc.staff_code.issued', $by->user, $invite, ['clinic_id' => $member->clinic_id, 'membership_id' => $member->id]);

        return ['code' => $code, 'expires_at' => $expires];
    }

    /** An admin can't change or remove an owner, nor make anyone owner. */
    private function assertMayTouch(ClinicMembership $by, ClinicMembership $member, MembershipRole $newRole): void
    {
        $ownerInvolved = $member->role === MembershipRole::Owner || $newRole === MembershipRole::Owner;
        if ($ownerInvolved && $by->role !== MembershipRole::Owner) {
            throw ApiException::forbidden('clinic_role_required', 'هذه العملية مقصورة على مالك العيادة.');
        }
    }

    private function assertNotLastOwner(ClinicMembership $member): void
    {
        if ($member->role !== MembershipRole::Owner || $member->status !== MembershipStatus::Active) {
            return;
        }
        $others = ClinicMembership::query()->where('clinic_id', $member->clinic_id)->where('id', '<>', $member->id)
            ->where('role', MembershipRole::Owner->value)->where('status', MembershipStatus::Active->value)->exists();
        if (! $others) {
            throw new ApiException(409, 'last_owner', 'لا بد أن يبقى للعيادة مالك فعّال واحد على الأقل.');
        }
    }

    /** Serialises owner changes in one clinic, so two requests can't each remove "the other" owner. */
    private function lockClinic(string $clinicId): void
    {
        Clinic::query()->whereKey($clinicId)->lockForUpdate()->first();
    }

    private function assertNotMember(Clinic $clinic, User $user, string $field): void
    {
        if (ClinicMembership::query()->where('clinic_id', $clinic->id)->where('user_id', $user->id)->exists()) {
            FieldErrors::fail($field, 'already_member', 'هذا الشخص عضو في العيادة بالفعل.');
        }
    }
}
