import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'core_config.g.dart';

/// What differs between the apps built on dl_core: the prefix of the keys it stores on the device, the app's name in
/// the lock screen and the system biometric prompt, and the core's own UI strings.
///
/// The defaults are DentLegal's. Another app overrides [coreConfigProvider] in its root `ProviderScope`/container.
class CoreConfig {
  const CoreConfig({this.keyPrefix = 'dentlegal', this.appName = 'DentLegal', this.strings = const CoreStrings()});

  /// Secure storage and preference keys are `<keyPrefix>.api_token`, `<keyPrefix>.biometric_lock` and
  /// `<keyPrefix>.theme_mode`.
  final String keyPrefix;

  /// Shown in the lock screen's title and the system biometric prompt (`افتح <appName>`).
  final String appName;

  final CoreStrings strings;

  String key(String name) => '$keyPrefix.$name';
}

/// The core's user-facing text. Arabic by default; an app with its own localizations passes translated strings.
class CoreStrings {
  const CoreStrings({
    this.lockTitle = _lockTitle,
    this.unlockReason = _unlockReason,
    this.lockBody = 'استخدم البصمة أو الوجه للمتابعة.',
    this.unlockButton = 'فتح',
    this.signInInstead = 'تسجيل الدخول بكلمة المرور',
    this.enableLockReason = 'تفعيل الدخول بالبصمة',
    this.offline = 'لا يوجد اتصال بالإنترنت. ما كتبته محفوظ، وتستطيع الإرسال عند عودة الاتصال.',
    this.idleSignedOut = 'سُجّل خروجك تلقائيًا بعد ٣٠ دقيقة دون نشاط، حفاظًا على سرية ملفاتك.',
  });

  /// The lock screen's title, given the app name.
  final String Function(String appName) lockTitle;

  /// The system biometric prompt when unlocking, given the app name.
  final String Function(String appName) unlockReason;
  final String lockBody;
  final String unlockButton;
  final String signInInstead;
  final String enableLockReason;
  final String offline;
  final String idleSignedOut;

  static String _lockTitle(String appName) => '$appName مقفل';
  static String _unlockReason(String appName) => 'افتح $appName';
}

@Riverpod(keepAlive: true)
CoreConfig coreConfig(Ref ref) => const CoreConfig();
