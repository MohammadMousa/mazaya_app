import 'package:flutter_test/flutter_test.dart';
import 'package:mazaya_app/ui.dart';

String _plain(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

void main() {
  test('writes dates in the chosen language', () {
    language.value = 'ar';
    expect(_plain(formatDate('2027-03-31')), '31 مارس 2027');
    language.value = 'en';
    expect(_plain(formatDate('2027-03-31')), '31 Mar 2027');
    expect(_plain(formatDate(null)), '—');
  });
}
