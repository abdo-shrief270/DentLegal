<?php

declare(strict_types=1);

namespace App\Modules\Identity\Enums;

/**
 * Platform roles (spatie). The administration is split into five admin roles (docs/admin-guide-ar.md, «المشرفون
 * والصلاحيات»); code checks their permissions (AdminPermission), never the role names. The single `admin` role of
 * earlier releases became `super_admin` (AdminAccess::sync, run by a migration and by RoleSeeder).
 */
enum Role: string
{
    case Dentist = 'dentist';
    case Lawyer = 'lawyer';
    case SuperAdmin = 'super_admin';
    case ContentAdmin = 'content_admin';
    case SupportAdmin = 'support_admin';
    case FinanceAdmin = 'finance_admin';
    case Auditor = 'auditor';
    // Dental Consent: a clinic employee who works on behalf of doctors. Never reaches the DentLegal routes.
    case ClinicStaff = 'clinic_staff';

    /** The role every admin had before the split; it no longer exists once AdminAccess::sync has run. */
    public const LEGACY_ADMIN = 'admin';

    /** @return list<self> */
    public static function adminRoles(): array
    {
        return [self::SuperAdmin, self::ContentAdmin, self::SupportAdmin, self::FinanceAdmin, self::Auditor];
    }

    /** @return list<string> */
    public static function adminValues(): array
    {
        return array_map(fn (self $r): string => $r->value, self::adminRoles());
    }

    public function isAdmin(): bool
    {
        return in_array($this, self::adminRoles(), true);
    }

    public function label(): string
    {
        return match ($this) {
            self::Dentist => 'طبيب',
            self::Lawyer => 'محامٍ',
            self::SuperAdmin => 'مشرف عام',
            self::ContentAdmin => 'مشرف المحتوى',
            self::SupportAdmin => 'مشرف الدعم',
            self::FinanceAdmin => 'مشرف المالية',
            self::Auditor => 'مدقق (قراءة فقط)',
            self::ClinicStaff => 'موظف عيادة',
        };
    }
}
