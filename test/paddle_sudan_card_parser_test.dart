import 'dart:convert';
import 'dart:io';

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

  group('warnings', () {
    const complete =
        '11901011990\nالاسم عبداللى ناصر عبداللى عمراني\n'
        'العنوان الخرطوم ت/ ٠٩١٢٣٤٥٦٧٨';

    test('a complete front has no warnings', () {
      final front = parser.parseFront(complete);
      expect(front.fields['phone'], '0912345678');
      expect(front.warnings, isEmpty);
    });

    test('a missing required field is reported', () {
      final front = parser.parseFront('العنوان الخرطوم ت/ ٠٩١٢٣٤٥٦٧٨');
      expect(front.warnings, [
        'Missing field: arabicName',
        'Missing field: nationalNumber',
      ]);
    });

    test('an incomplete phone is dropped without a warning', () {
      final front = parser.parseFront(
        '11901011990\nالاسم عبداللى ناصر عبداللى عمراني\n'
        'العنوان الخرطوم ت/ ٠٩١٢٣٤٥',
      );
      expect(front.fields['phone'], isNull);
      expect(front.warnings, isEmpty);
    });
  });

  group(
    'national number on a cut front (real device text)',
    skip: !Directory('test/fixtures/scans').existsSync()
        ? 'test/fixtures is local only (personal data)'
        : false,
    () {
      // The raw text is read from the fixture, which never ships to pub.dev.
      String rawFront(String name) {
        final json =
            jsonDecode(
                  File(
                    'test/fixtures/scans/idFront/cut/2026-11-10_$name.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        return (json['diagnostics']['rawText'] as Map)['front'] as String;
      }

      for (final name in ['front-side-cut', 'front-top-cut']) {
        test('$name: the phone on the address row is not the number', () {
          final fields = parser.parseFront(rawFront(name)).fields;
          // Was the phone plus a stray digit.
          expect(fields['nationalNumber'], '11901011990');
          expect(fields['phone'], isNotNull);
        });
      }

      test('an 11-digit number shaped like a phone is never taken', () {
        final front = parser.parseFront(
          'الاسم عبداللى ناصر عبداللى عمراني\nسوان ت٠٩١٢٣٤٥٦٧٨١',
        );
        expect(front.fields['nationalNumber'], isNull);
      });

      test('a number split by a space is joined', () {
        final front = parser.parseFront(
          'الاسم عبداللى ناصر عبداللى عمراني\n1190101 1990 :yibl',
        );
        expect(front.fields['nationalNumber'], '11901011990');
      });

      test('the labelled line still wins', () {
        final front = parser.parseFront(
          '12345678901\nالرقم الوطني 11901011990\nالاسم عبداللى ناصر عبداللى عمراني',
        );
        expect(front.fields['nationalNumber'], '11901011990');
      });
    },
  );
}
