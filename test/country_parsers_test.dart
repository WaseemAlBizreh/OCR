import 'package:flutter_test/flutter_test.dart';
import 'package:mrz/features/arabic_document_scan/data/parsers/parser_utils.dart';
import 'package:mrz/features/arabic_document_scan/data/parsers/sudan_id_front_parser.dart';
import 'package:mrz/features/arabic_document_scan/data/parsers/uae_id_parser.dart';
import 'package:mrz/features/arabic_document_scan/domain/document_type.dart';

void main() {
  group('ParserUtils', () {
    test('normalizeArabic strips tatweel and dash noise', () {
      expect(
        ParserUtils.normalizeArabic('الإســــم'),
        'الاسم',
      );
      expect(
        ParserUtils.normalizeArabic('الإس---م'),
        'الاسم',
      );
    });

    test('extractArabicColonValue returns multi-word Arabic after colon', () {
      const text = '??? : عبدالله ناصر عبدالله عمراني';

      final value = ParserUtils.extractArabicColonValue(text, minWords: 3);

      expect(value, contains('عبدالله'));
      expect(value, contains('عثمان'));
    });
  });

  group('SudanIdFrontParser', () {
    const sampleOcr = '''
جمهورية السودان
11901011990
بطاقة إثبات الشخصية ID CARD
الإسم : عبداللى ناصر عبداللى عمراني
تاريخ الميلاد : 1990/01/01
مكان الميلاد : الخرطوم - امدرمان
الرقم الوطني : 11901011990
فصيلة الدم : O+
المهنة : طالب
العنوان : كافورى والسفارات، بحرى، بحرى، الخرطوم
ت / 0910000014
''';

    test('extracts Sudan ID front fields', () {
      final result = SudanIdFrontParser().parse(
        sampleOcr,
        imagePath: '/tmp/sudan_front.jpg',
      );

      expect(result.documentType, DocumentType.arabicId);
      expect(result.countryCode, 'sd');
      expect(result.fields['arabicName'], contains('عبداللى'));
      expect(result.fields['nationalNumber'], '11901011990');
      expect(result.fields['dateOfBirth'], '1990/01/01');
      expect(result.fields['placeOfBirth'], contains('الخرطوم'));
      expect(result.fields['bloodType'], 'O+');
      expect(result.fields['profession'], 'طالب');
      expect(result.fields['phone'], isNotNull);
    });

    test('extracts arabic name when label contains kashida', () {
      const ocrText = '''
جمهورية السودان
بطاقة إثبات الشخصية ID CARD
الإســــم: عبدالله ناصر عبدالله عمراني
تاريخ الميلاد : 1990/01/01
الرقم الوطني : 11901011990
''';

      final result = SudanIdFrontParser().parse(
        ocrText,
        imagePath: '/tmp/sudan_front_kashida.jpg',
      );

      expect(result.fields['arabicName'], contains('عبدالله'));
      expect(result.fields['arabicName'], contains('عثمان'));
    });

    test('extracts arabic name when colon precedes kashida label', () {
      const ocrText = '''
جمهورية السودان
بطاقة إثبات الشخصية ID CARD
:الإســــم عبدالله ناصر عبدالله عمراني
تاريخ الميلاد : 1990/01/01
الرقم الوطني : 11901011990
''';

      final result = SudanIdFrontParser().parse(
        ocrText,
        imagePath: '/tmp/sudan_front_rtl_colon.jpg',
      );

      expect(result.fields['arabicName'], contains('عبدالله'));
      expect(result.fields['arabicName'], contains('عثمان'));
    });

    test('extracts arabic name when kashida is read as dashes', () {
      const ocrText = '''
جمهورية السودان
بطاقة إثبات الشخصية ID CARD
الإس---م: عبدالله ناصر عبدالله عمراني
تاريخ الميلاد : 1990/01/01
الرقم الوطني : 11901011990
''';

      final result = SudanIdFrontParser().parse(
        ocrText,
        imagePath: '/tmp/sudan_front_dash_noise.jpg',
      );

      expect(result.fields['arabicName'], contains('عبدالله'));
      expect(result.fields['arabicName'], contains('عثمان'));
    });

    test('extracts arabic name via colon fallback when label is garbled', () {
      const ocrText = '''
جمهورية السودان
بطاقة إثبات الشخصية ID CARD
??? : عبدالله ناصر عبدالله عمراني
تاريخ الميلاد : 1990/01/01
الرقم الوطني : 11901011990
''';

      final result = SudanIdFrontParser().parse(
        ocrText,
        imagePath: '/tmp/sudan_front_colon_fallback.jpg',
      );

      expect(result.fields['arabicName'], contains('عبدالله'));
      expect(result.fields['arabicName'], contains('عثمان'));
    });
  });

  group('UaeIdParser', () {
    const sampleOcr = '''
UNITED ARAB EMIRATES
Resident Identity Card
ID Number / رقم الهوية
784-1990-1234567-1
Name: Mohammed Adam Esmaeel Eshag
:الاسم محمد آدم اسماعيل اسحاق
Date of Birth : 18/08/1990
:تاريخ الميلاد
Nationality: Sudan
:الجنسية جمهورية السودان
Issuing Date / تاريخ الاصدار 09/05/2025
Expiry Date / تاريخ الانتهاء 12/05/2026
Sex: M
:الجنس ذكر
''';

    test('extracts UAE resident ID fields', () {
      final result = UaeIdParser().parse(
        sampleOcr,
        imagePath: '/tmp/uae_id.jpg',
      );

      expect(result.countryCode, 'ae');
      expect(result.fields['idNumber'], '784-1990-1234567-1');
      expect(result.fields['arabicName'], contains('محمد'));
      expect(result.fields['englishName'], contains('Mohammed'));
      expect(result.fields['dateOfBirth'], '18/08/1990');
      expect(result.fields['nationalityEnglish'], contains('Sudan'));
      expect(result.fields['issuingDate'], '09/05/2025');
      expect(result.fields['expiryDate'], '12/05/2026');
      expect(result.fields['sex'], 'M');
    });
  });
}
