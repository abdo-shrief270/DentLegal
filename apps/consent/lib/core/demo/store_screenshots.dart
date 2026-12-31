/// `--dart-define=SCREENSHOTS=true` (store and site captures on fake data, never a release build): the fake back end
/// serves its synthetic demo templates as published and drops the «demo» markers from the synthetic names and
/// wording, so the captures look like a clinic's day-to-day use. The data stays synthetic.
const storeScreenshots = bool.fromEnvironment('SCREENSHOTS');

final _markers = RegExp(
  r' \((?:اسم تجريبي|تجريبية|عنوان تجريبي|نموذج تجريبي|demo|demo template)\)'
  r'|\*\*مسودة تجريبية غير معتمدة\.\*\*(?: نص مؤقت للعرض فقط، يُستبدل بالنص المعتمد بعد المراجعة\.)?\s*'
  r'|\*\*Synthetic draft, not approved\.\*\*(?: Placeholder text for demonstration only, to be replaced by the reviewed text\.)?\s*',
);

/// [text] without its demo markers in [storeScreenshots] mode; unchanged otherwise.
String storeText(String text) => storeScreenshots ? text.replaceAll(_markers, '') : text;
