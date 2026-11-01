import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/data/ocr/paddle/paddle_sudan_card_parser.dart';

void main() {
  const parser = PaddleSudanCardParser();

  String? name(String text) => parser.parseFront(text).fields['arabicName'];

  test('the name label is dropped whatever letters of it OCR lost', () {
    for (final label in ['الاسم', 'لاسم', 'الإسم', 'الاسم:']) {
      expect(
        name(
          'بطاقة اثبات الشخصية\n$label عبداللى ناصر عبداللى عمراني\nتاريخ الميلاد',
        ),
        'عبداللى ناصر عبداللى عمراني',
        reason: label,
      );
    }
  });

  test('real capture: لاسم glued before the name', () {
    expect(
      name(
        '11901011990\nبطاقة اثبات الشخصية\nلاسم عبداللى ناصر عبداللى عمراني\nتاريخ الميلاد\n'
        'مكان الميلادالخرطوم امدرمان',
      ),
      'عبداللى ناصر عبداللى عمراني',
    );
  });
}
