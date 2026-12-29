import 'package:flutter_test/flutter_test.dart';
import 'package:study_app/services/shop_logic.dart';

void main() {
  test('egyptian mobile validation', () {
    expect(isValidEgMobile('01012345678'), true);
    expect(isValidEgMobile('01512345678'), true);
    expect(isValidEgMobile('01312345678'), false);
    expect(isValidEgMobile('0101234567'), false);
    expect(isValidEgMobile('abc'), false);
  });
  test('arabic digits normalized', () => expect(normalizeDigits('٠١٠١٢٣٤٥٦٧٨'), '01012345678'));
  test('price format', () {
    expect(fmtPrice('100.00'), '100');
    expect(fmtPrice(99.5), '99.50');
  });
}
