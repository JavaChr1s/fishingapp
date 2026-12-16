import 'package:fangfuchs/services/review_access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Prüfer-Code: falsche Codes werden abgelehnt', () {
    expect(ReviewAccess.isValid(''), isFalse);
    expect(ReviewAccess.isValid('FUCHS-0000-0000'), isFalse);
    expect(ReviewAccess.isValid('a78e6f3a57aa2612aa96eb0b48c52cf58eaf49bab5c1969cf66fbeaeb1612da7'), isFalse);
  });

  test('Prüfer-Code: Eingabe wird normalisiert', () {
    expect(ReviewAccess.normalize(' fuchs – ab12 - cd34 '), 'FUCHS-AB12-CD34');
  });

}
