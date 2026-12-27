import 'package:flutter_test/flutter_test.dart';
import 'package:nlpa2/utils/size_formatter.dart';

void main() {
  test('sizes in Russian', () {
    String ru(String s) => SizeFormatter.russian(s).replaceAll('\u00a0', ' ');
    expect(ru('416.7 KB'), '416,7 КБ');
    expect(ru('46.4 KB'), '46,4 КБ');
    expect(ru('1.0 MB'), '1 МБ');
    expect(ru('1,234,567 B'), '1 234 567 Б');
    expect(ru('~12 KB'), '~12 КБ');
    expect(ru('Unknown'), 'Unknown');
  });
}
