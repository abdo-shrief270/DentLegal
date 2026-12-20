/// The company and lawyer details Saudi rules require the apps and the website to show (shared by both apps).
/// Kept in one place so the website footer (web/site nuxt.config.ts) and the apps say the same thing.
abstract final class LegalInfo {
  /// The commercial registration holder and number, shown at the bottom of «حسابي» and of the website.
  static const crHolder = 'رصد الحدث';
  static const crNumber = '7054159871';

  /// The licensed lawyer who reviews and approves DentLegal's responses.
  static const lawyerName = 'عبدالرحمن الزهراني';
  static const lawyerLicence = '45891';

  static const privacyUrl = 'https://dent-legal.com/privacy';
  static const consentPrivacyUrl = 'https://dent-legal.com/privacy#dental-consent';
  static const termsUrl = 'https://dent-legal.com/terms';
}
