<?php

declare(strict_types=1);

namespace App\Modules\Identity\Enums;

/**
 * Admin portal permissions (spatie, guard `web`), one area each. Routes and policies check these, never role names;
 * which role holds which is AdminAccess::MATRIX (and the table in docs/admin-guide-ar.md).
 */
enum AdminPermission: string
{
    /** Opens the admin portal and its overview page: every admin role has it. */
    case Access = 'admin.access';
    /** «المشرفون والصلاحيات»: admin accounts, their roles and invitations. */
    case TeamManage = 'admin.team.manage';
    /** AI models, evals, load tests, system health. */
    case SettingsManage = 'admin.settings.manage';
    /** Security events (failed sign-ins and alerts). */
    case SecurityView = 'admin.security.view';
    /** Audit logs (the consent audit log and its chain checks). */
    case AuditView = 'admin.audit.view';
    /** «سجل AI»: the AI run log. */
    case AiLogView = 'admin.ai_log.view';
    case KnowledgeManage = 'admin.knowledge.manage';
    /** Consent library: specialties, procedures, templates, proposals, import. */
    case ConsentLibraryManage = 'admin.consent_library.manage';
    case NdaManage = 'admin.nda.manage';
    /** Dentist and lawyer accounts (lists, details). */
    case AccountsView = 'admin.accounts.view';
    /** Invite, resend, activation codes, edit, activate and deactivate dentists and lawyers. */
    case AccountsManage = 'admin.accounts.manage';
    /** Consent oversight: summary and clinics. */
    case ClinicsView = 'admin.clinics.view';
    case ClinicsManage = 'admin.clinics.manage';
    /** Ratings, feedback and review times. */
    case FeedbackView = 'admin.feedback.view';
    case FeedbackManage = 'admin.feedback.manage';
    /** Credit packs and a dentist's credit history. */
    case CreditsView = 'admin.credits.view';
    /** Allowances, granted packs and the pack catalogue. */
    case CreditsManage = 'admin.credits.manage';
    /** AI costs and the monthly spend limit. */
    case AiSpendView = 'admin.ai_spend.view';
    case AiSpendManage = 'admin.ai_spend.manage';

    public function label(): string
    {
        return match ($this) {
            self::Access => 'دخول لوحة الإدارة والنظرة العامة',
            self::TeamManage => 'إدارة المشرفين والصلاحيات',
            self::SettingsManage => 'إعدادات النظام ونماذج AI والـ Evals',
            self::SecurityView => 'عرض أحداث الأمان',
            self::AuditView => 'عرض سجلات التدقيق',
            self::AiLogView => 'عرض سجل AI',
            self::KnowledgeManage => 'إدارة قاعدة المعرفة',
            self::ConsentLibraryManage => 'إدارة مكتبة الإقرارات وقوالبها',
            self::NdaManage => 'إدارة اتفاقية عدم الإفصاح',
            self::AccountsView => 'عرض حسابات الأطباء والمحامين',
            self::AccountsManage => 'دعوة وتعديل وإيقاف حسابات الأطباء والمحامين',
            self::ClinicsView => 'عرض ملخص الإقرارات والعيادات',
            self::ClinicsManage => 'تعديل العيادات',
            self::FeedbackView => 'عرض التقييمات والملاحظات وزمن المراجعة',
            self::FeedbackManage => 'تحديث حالة الملاحظات',
            self::CreditsView => 'عرض النقاط والباقات',
            self::CreditsManage => 'إدارة الرصيد والباقات',
            self::AiSpendView => 'عرض تكاليف AI',
            self::AiSpendManage => 'تعديل حد إنفاق AI',
        };
    }

    /** The route middleware that requires this permission (spatie `permission:`). */
    public function middleware(): string
    {
        return 'permission:'.$this->value;
    }

    /** @return list<string> */
    public static function values(): array
    {
        return array_map(fn (self $p): string => $p->value, self::cases());
    }
}
