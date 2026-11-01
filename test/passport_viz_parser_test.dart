import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/data/front/passport_viz_parser.dart';
import 'package:idlens/src/data/mrz/mrz_parser.dart';
import 'package:idlens/src/domain/mrz_data.dart';

void main() {
  const parser = PassportVizParser();

  String cd(String v) => MrzParser.checkDigit(v).toString();

  /// A valid TD3 MRZ, built with real check digits.
  late final MrzData mrz;
  late final String mrzLines;
  setUpAll(() {
    const doc = 'P24681367', dob = '900101', exp = '270107';
    final personal = '11901011990'.padRight(14, '<');
    final line1 = 'P<SDNOMARI<<ABDALLAH<NASIR<ABDALLAH'.padRight(44, '<');
    final composite = cd(
      '$doc${cd(doc)}$dob${cd(dob)}$exp${cd(exp)}$personal${cd(personal)}',
    );
    final line2 =
        '$doc${cd(doc)}SDN$dob${cd(dob)}M$exp${cd(exp)}'
        '$personal${cd(personal)}$composite';
    mrzLines = '$line1\n$line2';
    mrz = MrzParser(
      clock: () => DateTime(2026, 10, 28),
    ).parseLines([line1, line2], MrzFormat.td3)!;
  });

  const header = 'REPUBLIC OF THE SUDAN\nجمهورية السودان\n';

  test('the sample MRZ is valid and carries the national number', () {
    expect(mrz.isValid, isTrue);
    expect(mrz.optionalData, '11901011990');
  });

  test('reads English and Arabic labelled fields', () {
    final fields = parser.parse(
      '''${header}Passport Type P   Country Code SDN   Passport No P24681367
Full Name ABDALLAH NASIR ABDALLAH OMARI
الاسم الكامل عبدالله ناصر عبدالله عمراني
Nationality SUDANESE
National No 119-0101-1990
Date of Birth 01-01-1990   Sex M
Place of Birth OMDURMAN   مكان الميلاد امدرمان
Date of Issue 08-01-2022
Place of Issue KHARTOUM   مكان الإصدار الخرطوم
Date of Expiry 07-01-2027
$mrzLines''',
      mrz: mrz,
    ).fields;

    expect(fields['passportNumber'], 'P24681367');
    expect(fields['arabicName'], 'عبدالله ناصر عبدالله عمراني');
    expect(fields['nationalNumber'], '11901011990');
    expect(fields['nationalityText'], 'SUDANESE');
    expect(fields['placeOfBirth'], 'OMDURMAN');
    expect(fields['placeOfBirthArabic'], 'امدرمان');
    expect(fields['issueDate'], '2022/01/08');
    expect(fields['placeOfIssue'], 'KHARTOUM');
    expect(fields['placeOfIssueArabic'], 'الخرطوم');
    expect(fields['expiryDate'], '2027/01/07');
  });

  test('finds the issue date by elimination when its label is garbled', () {
    final fields = parser.parse('''${header}Date of Birth 01-01-1990
Dote of lssve 08-01-2022
Date of Expiry 07-01-2027
Place of lssue KHARTOUM
$mrzLines''', mrz: mrz).fields;
    expect(fields['issueDate'], '2022/01/08');
    expect(fields['placeOfIssue'], 'KHARTOUM');
  });

  test('reads month-name dates and values printed below their labels', () {
    final fields = parser.parse('''${header}01 JAN 1990
08 JAN 2022
07 JAN 2027
Place of Birth
Omdurman''', mrz: mrz).fields;
    expect(fields['issueDate'], '2022/01/08');
    expect(fields['placeOfBirth'], 'OMDURMAN');
  });

  test(
    'prefers the date that fits a whole-year validity among noise dates',
    () {
      final fields = parser.parse('''${header}01-01-1990
01-01-2015
08-01-2017
07-01-2027''', mrz: mrz).fields;
      expect(fields['issueDate'], '2017/01/08');
    },
  );

  test('without an MRZ, three dates are birth, issue, expiry in order', () {
    final fields = parser.parse('''${header}01-01-1990
08-01-2022
07-01-2027''').fields;
    expect(fields['dateOfBirth'], '1990/01/01');
    expect(fields['issueDate'], '2022/01/08');
    expect(fields['expiryDate'], '2027/01/07');
  });
}
