import 'package:financial_wallet/ui/color_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseHexColor accepts 6-digit hex with or without #', () {
    expect(parseHexColor('0ea5e9'), 0xFF0EA5E9);
    expect(parseHexColor('#16725E'), 0xFF16725E);
    expect(parseHexColor('12345'), isNull);
    expect(parseHexColor('zzzzzz'), isNull);
  });

  test('hexOf drops alpha and pads', () {
    expect(hexOf(0xFF00000A), '00000A');
  });

  test('isTooLight flags near-white only', () {
    expect(isTooLight(0xFFFFFFFF), isTrue);
    expect(isTooLight(0xFF16725E), isFalse);
  });
}
