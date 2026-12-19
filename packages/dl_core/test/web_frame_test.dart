import 'package:dl_core/widgets/web_frame.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the phone-width column: only wider than a phone, at any width unless the app has wide layouts', () {
    expect(WebFrame.framed(390), isFalse);
    expect(WebFrame.framed(600), isFalse);
    expect(WebFrame.framed(601), isTrue);
    expect(WebFrame.framed(1180), isTrue, reason: 'unchanged for apps without wide layouts (DentLegal)');
    expect(WebFrame.framed(899, fullWindowFrom: 900), isTrue);
    expect(WebFrame.framed(900, fullWindowFrom: 900), isFalse);
    expect(WebFrame.framed(1180, fullWindowFrom: 900), isFalse);
    expect(WebFrame.framed(500, fullWindowFrom: 900), isFalse);
  });
}
