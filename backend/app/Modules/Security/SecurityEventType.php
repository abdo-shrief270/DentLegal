<?php

declare(strict_types=1);

namespace App\Modules\Security;

/**
 * What a `security_events` row records (docs/runbook.md «تنبيهات الأمان»). The default severity is what most events of
 * the type get; a few raise it (a third lock-out in a day, a spike at twice the threshold, a new device of an admin).
 */
enum SecurityEventType: string
{
    case LoginFailuresIp = 'login_failures_ip';
    case AccountLocked = 'account_locked';
    case TwoFactorFailures = 'two_factor_failures';
    case RecoveryCodeUsed = 'recovery_code_used';
    case CodeBruteForce = 'code_brute_force';
    case AccessDeniedBurst = 'access_denied_burst';
    case NewDevice = 'new_device';
    case PasswordReset = 'password_reset';
    case AdminRoleChanged = 'admin_role_changed';
    case AiSettingsChanged = 'ai_settings_changed';
    case ContentPublished = 'content_published';
    case AiUsageSpike = 'ai_usage_spike';

    public function label(): string
    {
        return match ($this) {
            self::LoginFailuresIp => 'محاولات دخول خاطئة متكررة من عنوان واحد',
            self::AccountLocked => 'إيقاف مؤقت لحساب بعد محاولات خاطئة',
            self::TwoFactorFailures => 'رموز تحقق ثنائي خاطئة متكررة',
            self::RecoveryCodeUsed => 'استخدام رمز استرداد للتحقق الثنائي',
            self::CodeBruteForce => 'تخمين رموز التفعيل أو التحقق',
            self::AccessDeniedBurst => 'طلبات مرفوضة كثيرة (401/403)',
            self::NewDevice => 'دخول إلى البوابة من جهاز جديد',
            self::PasswordReset => 'إعادة تعيين كلمة مرور',
            self::AdminRoleChanged => 'تغيير على حسابات الإدارة أو صلاحياتها',
            self::AiSettingsChanged => 'تغيير إعدادات الذكاء الاصطناعي',
            self::ContentPublished => 'نشر محتوى (اتفاقية، قاعدة معرفة، قالب)',
            self::AiUsageSpike => 'استخدام غير معتاد للذكاء الاصطناعي',
        };
    }

    public function defaultSeverity(): Severity
    {
        return match ($this) {
            self::LoginFailuresIp, self::TwoFactorFailures, self::CodeBruteForce, self::AdminRoleChanged => Severity::High,
            self::AccountLocked, self::RecoveryCodeUsed, self::AccessDeniedBurst, self::NewDevice, self::AiSettingsChanged, self::AiUsageSpike => Severity::Medium,
            self::PasswordReset, self::ContentPublished => Severity::Low,
        };
    }
}
