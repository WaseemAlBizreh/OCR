import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/data/front/sudan_card_parser.dart';

void main() {
  const parser = SudanCardParser();

  test('reads the 11-digit national number', () {
    final noisy = parser.parseFront('''
تاريخ الميلاد :1990/01/01 2 /
الرقم الوطني: 11901011990 \u200Eoy?\u200F 1
''');
    expect(noisy.fields['nationalNumber'], '11901011990');

    final unlabeled = parser.parseFront(
      'جمهورية السودان\n11901011990\nID CARD',
    );
    expect(unlabeled.fields['nationalNumber'], '11901011990');
  });

  group('back of the card dates', () {
    String? issue(String text) => parser.parseBack(text).fields['issueDate'];
    String? expiry(String text) => parser.parseBack(text).fields['expiryDate'];

    test(
      'uses the two most recent dates whatever order OCR returns them in',
      () {
        const text =
            '000123467\n2022/01/08 x\n2027/01/07 y\n1990/01/01\n'
            'IDSDNO001234679<<<<<<<<<<<<<<<';
        expect(issue(text), '2022/01/08');
        expect(expiry(text), '2027/01/07');
      },
    );

    test('fixes labels that contradict each other', () {
      const text = 'تاريخ الإصدار 2027/01/07\nتاريخ الإنتهاء 2022/01/08';
      expect(issue(text), '2022/01/08');
      expect(expiry(text), '2027/01/07');
    });

    test('trusts labels that agree, and ignores the date of birth', () {
      const text =
          'تاريخ الإصدار: 2022/01/08\nتاريخ الإنتهاء: 2027/01/07\n01/01/1990';
      expect(issue(text), '2022/01/08');
      expect(expiry(text), '2027/01/07');
    });

    test('never reports the issue date as the expiry date', () {
      expect(expiry('تاريخ الإصدار: 2022/01/08'), isNull);
      expect(issue('مكان الإصدار: مجمع بحرى'), isNull);
    });

    test('reads dd/mm/yyyy', () {
      const text = 'issued 08/01/2022 expires 07/01/2027';
      expect(issue(text), '2022/01/08');
      expect(expiry(text), '2027/01/07');
    });
  });

  group('phone number', () {
    String? phone(String text) => parser.parseFront(text).fields['phone'];

    test('is not taken from the 11-digit national number', () {
      expect(phone('الرقم الوطني: 11901011990\n11901011990'), isNull);
      expect(phone('الرقم الوطني: 10912345678'), isNull);
    });

    test('is read from Arabic digits on the address row as Latin digits', () {
      expect(
        phone('الرقم الوطني: 11901011990\nالعنوان: ت/٠٩١٠٠٠٠٠١٤'),
        '0910000014',
      );
      expect(
        phone('العنوان: ت/۰۹۱۰۰۰۰۰۱۴'),
        '0910000014',
      ); // Eastern Arabic digits
    });

    test('survives digits split by spaces or dots and a zero read as O', () {
      expect(phone('العنوان: ت/ ٠٩١٠ ٠٠٠ ٠١٤'), '0910000014');
      expect(phone('ت/٠٩١٠.٠٠٠.٠١٤'), '0910000014');
      expect(phone('العنوان: ت/O910000014'), '0910000014');
    });

    test('only a real 10-digit mobile number is accepted', () {
      expect(phone('ت/٠٩١٠٠٠٠٠١'), isNull); // 9 digits
      expect(phone('ت/٠٩١٠٠٠٠٠١٤٥'), isNull); // 11 digits
      expect(phone('ت/0124201374'), '0124201374');
    });
  });
}
