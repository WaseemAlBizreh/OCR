import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/data/ocr/paddle/passport/passport_field_cleaner.dart';

void main() {
  group('validIso', () {
    test('keeps a real date', () {
      expect(PassportFieldCleaner.validIso('1990-01-01'), '1990-01-01');
    });

    test('drops garbage from a shifted MRZ line', () {
      expect(PassportFieldCleaner.validIso('209231'), isNull);
      expect(PassportFieldCleaner.validIso('2031-13-26'), isNull);
      expect(PassportFieldCleaner.validIso('2031-02-30'), isNull);
      expect(PassportFieldCleaner.validIso(null), isNull);
    });
  });

  group('name', () {
    const printed = 'ABDALLAH NASIR ABDALLAH OMARI';

    test('removes the K of a misread filler before a printed word', () {
      expect(
        PassportFieldCleaner.name('NASIR ABDALLAH OMARI KABDALLAH', printed),
        'NASIR ABDALLAH OMARI ABDALLAH',
      );
    });

    test('drops short words that are not printed', () {
      expect(
        PassportFieldCleaner.name(
          'NASIR ABDALLAH OMARI K ABDALLAH TC',
          printed,
        ),
        'NASIR ABDALLAH OMARI ABDALLAH',
      );
    });

    test('keeps a K that belongs to a printed name', () {
      expect(
        PassportFieldCleaner.name('KHALID KARIM', 'KARIM KHALID'),
        'KHALID KARIM',
      );
      expect(
        PassportFieldCleaner.name('NASIR OMARI', 'OMARI NASIR'),
        'NASIR OMARI',
      );
    });

    test('keeps a word it cannot judge', () {
      expect(
        PassportFieldCleaner.name('NASIR ZAINAB OMARI', printed),
        'NASIR ZAINAB OMARI',
      );
    });

    test('changes nothing without a printed name of two words', () {
      expect(PassportFieldCleaner.name('A KB', null), 'A KB');
      expect(PassportFieldCleaner.name('A KB', 'KB'), 'A KB');
      expect(PassportFieldCleaner.name(null, printed), isNull);
    });
  });
}
