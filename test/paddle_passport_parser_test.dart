import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/data/mrz/mrz_parser.dart';
import 'package:idlens/src/data/ocr/paddle/passport/paddle_passport_parser.dart';
import 'package:idlens/src/data/ocr/paddle/passport/passport_line.dart';
import 'package:idlens/src/domain/mrz_data.dart';

PassportLine at(
  String text,
  double x,
  double y, [
  double width = 140,
  List<String> alts = const [],
]) => PassportLine(text, x, y, x + width, y + 20, alts: alts);

String cd(String v) => MrzParser.checkDigit(v).toString();

/// A valid TD3 MRZ for [country], built with real check digits.
({MrzData mrz, List<PassportLine> lines}) buildMrz(
  String country, {
  String personal = '',
}) {
  const doc = 'P24681367', dob = '900101', exp = '270107';
  final personalField = personal.padRight(14, '<');
  final line1 = 'P<${country}OMARI<<ABDALLAH<NASIR'.padRight(44, '<');
  final composite = cd(
    '$doc${cd(doc)}$dob${cd(dob)}$exp${cd(exp)}$personalField${cd(personalField)}',
  );
  final line2 =
      '$doc${cd(doc)}$country$dob${cd(dob)}M$exp${cd(exp)}'
      '$personalField${cd(personalField)}$composite';
  final mrz = MrzParser(
    clock: () => DateTime(2026, 10, 28),
  ).parseLines([line1, line2], MrzFormat.td3)!;
  return (mrz: mrz, lines: [at(line1, 0, 600, 600), at(line2, 0, 630, 600)]);
}

void main() {
  const parser = PaddlePassportParser();
  final sudan = buildMrz('SDN', personal: '11901011990');

  test('the sample MRZ is valid', () {
    expect(sudan.mrz.isValid, isTrue);
  });

  test(
    'bilingual rows: English label, Latin value, Arabic value, Arabic label',
    () {
      final lines = [
        at('Passport No', 0, 20),
        at('P24681367', 160, 20),
        at('Full Name', 0, 60),
        at('ABDALLAH NASIR OMARI', 160, 60, 150),
        at('عبدالله ناصر عبدالله عمراني', 330, 60, 150),
        at('الاسم الكامل', 500, 60),
        at('National No', 0, 100),
        at('119-0101-1990', 160, 100),
        at('Nationality', 0, 140),
        at('SUDANESE', 160, 140),
        at('Date of Birth', 0, 180),
        at('01-01-1990', 160, 180),
        at('Place of Birth', 0, 220),
        at('OMDURMAN', 160, 220),
        at('امدرمان', 330, 220),
        at('مكان الميلاد', 500, 220),
        at('Date of Issue', 0, 260),
        at('08-01-2022', 160, 260),
        at('Place of Issue', 0, 300),
        at('KHARTOUM', 160, 300),
        at('الخرطوم', 330, 300),
        at('مكان الإصدار', 500, 300),
        at('Date of Expiry', 0, 340),
        at('07-01-2027', 160, 340),
        ...sudan.lines,
      ];
      final fields = parser.parse(lines, mrz: sudan.mrz).fields;

      expect(fields['passportNumber'], 'P24681367');
      expect(fields['arabicName'], 'عبدالله ناصر عبدالله عمراني');
      expect(fields['nationalNumber'], '11901011990');
      expect(fields['nationalityText'], 'SUDANESE');
      expect(fields['dateOfBirth'], '1990/01/01');
      expect(fields['placeOfBirth'], 'OMDURMAN');
      expect(fields['placeOfBirthArabic'], 'امدرمان');
      expect(fields['issueDate'], '2022/01/08');
      expect(fields['placeOfIssue'], 'KHARTOUM');
      expect(fields['placeOfIssueArabic'], 'الخرطوم');
      expect(fields['expiryDate'], '2027/01/07');
    },
  );

  test('column layout: values sit below their labels', () {
    final lines = [
      at('Place of Birth', 0, 100),
      at('Place of Issue', 200, 100),
      at('Date of Issue', 400, 100),
      at('Omdurman', 0, 125),
      at('Khartoum', 200, 125),
      at('08 JAN 2022', 400, 125),
      ...sudan.lines,
    ];
    final fields = parser.parse(lines, mrz: sudan.mrz).fields;
    expect(fields['placeOfBirth'], 'OMDURMAN');
    expect(fields['placeOfIssue'], 'KHARTOUM');
    expect(fields['issueDate'], '2022/01/08');
  });

  test('English-only passport from another country', () {
    final gbr = buildMrz('GBR');
    final lines = [
      at('Nationality', 0, 20),
      at('BRITISH CITIZEN', 160, 20),
      at('Date of birth', 0, 60),
      at('01 JAN 90', 160, 60),
      at('Place of birth', 0, 100),
      at('LONDON', 160, 100),
      at('Date of issue', 0, 140),
      at('08 JAN 2022', 160, 140),
      at('Authority', 0, 180),
      at('HMPO', 160, 180),
      at('Date of expiry', 0, 220),
      at('07 JAN 2027', 160, 220),
      ...gbr.lines,
    ];
    final fields = parser.parse(lines, mrz: gbr.mrz).fields;
    expect(fields['nationalityText'], 'BRITISH CITIZEN');
    expect(fields['placeOfBirth'], 'LONDON');
    expect(fields['placeOfBirthArabic'], isNull);
    expect(fields['placeOfIssue'], 'HMPO');
    expect(fields['issueDate'], '2022/01/08');
    expect(fields['arabicName'], isNull);
  });

  test('finds the issue date by elimination when its label is garbled', () {
    final lines = [
      at('Date of Birth', 0, 20),
      at('01-01-1990', 160, 20),
      at('Dote of lssve', 0, 60),
      at('08-01-2022', 160, 60),
      at('Date of Expiry', 0, 100),
      at('07-01-2027', 160, 100),
      ...sudan.lines,
    ];
    expect(
      parser.parse(lines, mrz: sudan.mrz).fields['issueDate'],
      '2022/01/08',
    );
  });

  test(
    'prefers the date that fits a whole-year validity among noise dates',
    () {
      final lines = [
        at('01-01-1990', 0, 20),
        at('01-01-2015', 0, 60),
        at('08-01-2017', 0, 100),
        at('07-01-2027', 0, 140),
      ];
      expect(
        parser.parse(lines, mrz: sudan.mrz).fields['issueDate'],
        '2017/01/08',
      );
    },
  );

  test('without an MRZ, three dates are birth, issue, expiry in order', () {
    final fields = parser.parse([
      at('01-01-1990', 0, 20),
      at('08-01-2022', 0, 60),
      at('07-01-2027', 0, 100),
    ]).fields;
    expect(fields['dateOfBirth'], '1990/01/01');
    expect(fields['issueDate'], '2022/01/08');
    expect(fields['expiryDate'], '2027/01/07');
  });

  test('a page with nothing readable gives null fields, not a crash', () {
    final result = parser.parse(sudan.lines, mrz: sudan.mrz);
    expect(result.fields.values.every((v) => v == null), isTrue);
    expect(parser.parse(const []).fields['issueDate'], isNull);
  });

  test('MRZ lines mixed into the page text are never read as values', () {
    final lines = [
      at('Place of Birth', 0, 20),
      ...sudan.lines.map(
        (l) => PassportLine(l.text, 160, 20, 600, 40),
      ), // same row, right side
    ];
    expect(parser.parse(lines, mrz: sudan.mrz).fields['placeOfBirth'], isNull);
  });

  group(
    'real capture: new Sudanese passport (labels row, values row below)',
    () {
      // Paddle's garbled bilingual titles carry ML Kit's English reading as an
      // alternative; the layout is right to left (first column on the right).
      final sdn = buildMrz('SDN');
      List<PassportLine> page() => [
        at('جمهورية السودان', 380, 0, 180),
        at('THE REPUBLIC OF THE SUDAN', 100, 0, 250),
        at('Passpon petal', 300, 40),
        at('جواز سفر', 400, 40),
        at('P09128281', 420, 70, 120),
        at('SDN', 260, 70),
        at('PC', 100, 70),
        at('الاسم الكامل', 400, 110),
        at('ايمن احمد عباس ابراهيم', 300, 140, 260),
        at('AYMAN AHMED ABBAS IBRAHIM', 300, 170, 260),
        at('الرقم الوطي N', 400, 210, 160, ['NatonalNo']),
        at('الجنمية ityىtiorوN', 200, 210, 160),
        at('241-0505-1985', 400, 240),
        at('السودانSDN', 200, 240),
        at('ناريح اB Da', 400, 290, 160, ['Date of Brthi']),
        at('كان الا', 200, 290, 160, ['Pace o Bthia']),
        at('24-12-2001', 400, 320),
        at('السعوديةK.S.A', 200, 320),
        at('فار ا D', 400, 370, 160, ['Dahe cf issue']),
        at('الجنس اxعS', 200, 370, 160),
        at('10-03-2022', 400, 400),
        at('دكرM', 200, 400),
        at('اتهاالة D', 400, 450, 160, ['Date of Expry']),
        at('اان الاصار ا', 200, 450, 160),
        at('09-03-2032', 400, 480),
        at('امدرمان', 200, 480),
        at('حوقيع امل ال', 300, 530),
        ...sdn.lines,
      ];

      test('reads every printed field the page carries', () {
        final fields = parser.parse(page(), mrz: sdn.mrz).fields;
        expect(fields['arabicName'], 'ايمن احمد عباس ابراهيم');
        expect(fields['englishName'], 'AYMAN AHMED ABBAS IBRAHIM');
        expect(fields['nationalNumber'], '24105051985');
        expect(
          fields['nationalityText'],
          'Sudan',
        ); // the page prints the code SDN
        expect(fields['nationalityTextArabic'], 'السودان');
        expect(fields['dateOfBirth'], '2001/12/24');
        expect(fields['placeOfBirth'], 'K.S.A');
        expect(fields['placeOfBirthArabic'], 'السعودية');
        expect(fields['issueDate'], '2022/03/10');
        expect(fields['placeOfIssueArabic'], 'امدرمان');
        expect(fields['expiryDate'], '2032/03/09');
      });

      test('headings and values are not mistaken for titles', () {
        final result = parser.parse(page(), mrz: sdn.mrz);
        expect(result.fields['placeOfBirth'], isNot(contains('REPUBLIC')));
        expect(result.fields['arabicName'], isNot(contains('السودان')));
      });
    },
  );

  group('real capture 2: same passport design, other holder', () {
    // Names, dates and garbled titles copied from a second device capture.
    // The place value is cut by Paddle (OMDURMA) and glued with a stray I by
    // ML Kit (OMDURMANI).
    final holder = buildMrz('SDN');
    List<PassportLine> page() => [
      at('جمهورية السودان', 380, 0, 180),
      at('THE REPUBLIC OF THE SUDAN', 100, 0, 250),
      at('نوع الجواز', 400, 40),
      at('جواز سفر', 300, 40),
      at('P24681367', 420, 70, 120),
      at('SDN', 260, 70),
      at('PC', 100, 70),
      at('الاسم الكامل', 400, 110),
      at('عبداللى ناصر عبداللى عمراني', 300, 140, 260),
      at('ABDALLAH NASIR ABDALLAH OMARI', 300, 170, 260),
      at('الرئم الوطي', 400, 210, 160, ['National No']),
      at('الجنة Nationaty', 200, 210, 160, ['Nalonaly']),
      at('119-0101-1990', 400, 240),
      at('السودان/SDN', 200, 240),
      at('ناريع الملا Df', 400, 290, 160, ['Date of Brthal']),
      at('مكتان الملاد', 200, 290, 160, ['Pace of Brth/e']),
      at('01-01-1990', 400, 320),
      at('امدرمان/OMDURMA', 200, 320, 160, ['OMDURMANI ole yaal']),
      at('ناريخ الادار', 400, 370, 160, ['Date of lnue gl']),
      at('الجنسx', 200, 370, 160, ['Sex fyal']),
      at('26-03-2021', 400, 400),
      at('دكرM', 200, 400),
      at('اها اللاة', 400, 450, 160, ['Date of Expiry/ ll']),
      at('مكان ااار', 200, 450, 160, ['Place of ssue/ gla']),
      at('25-03-2031', 400, 480),
      at('سنار /SENNAR', 200, 480, 160, ['SENNAR']),
      at('نوفيع املالار', 300, 530),
      ...holder.lines,
    ];

    test('a garbled title above the value is not taken for the place', () {
      final lines = page().toList()
        ..add(at('ارج B o Dto', 200, 312, 100))
        ..removeWhere((l) => l.text == 'امدرمان/OMDURMA')
        ..add(at('امدرمان CMDUMA', 200, 336, 160));
      final fields = parser.parse(lines, mrz: holder.mrz).fields;
      expect(fields['placeOfBirthArabic'], 'امدرمان');
      expect(fields['placeOfBirth'], 'CMDUMA');
    });

    test('reads every printed field the page carries', () {
      final fields = parser.parse(page(), mrz: holder.mrz).fields;
      expect(fields['arabicName'], 'عبداللى ناصر عبداللى عمراني');
      expect(fields['englishName'], 'ABDALLAH NASIR ABDALLAH OMARI');
      expect(fields['nationalNumber'], '11901011990');
      expect(fields['nationalityText'], 'Sudan');
      expect(fields['nationalityTextArabic'], 'السودان');
      expect(fields['placeOfBirthArabic'], 'امدرمان');
      expect(fields['placeOfBirth'], 'OMDURMAN');
      expect(fields['placeOfIssueArabic'], 'سنار');
      expect(fields['placeOfIssue'], 'SENNAR');
      expect(fields['issueDate'], '2021/03/26');
    });
  });

  test(
    'place of birth: Latin name taken from the other engine when Paddle read only the Arabic',
    () {
      final lines = [
        at('Place of Birth', 0, 220),
        at('امدرمان', 330, 220, 150, ['OMDURMAN/ le yael']),
        at('مكان الميلاد', 500, 220),
        ...sudan.lines,
      ];
      final fields = parser.parse(lines, mrz: sudan.mrz).fields;
      expect(fields['placeOfBirthArabic'], 'امدرمان');
      expect(fields['placeOfBirth'], 'OMDURMAN');
    },
  );

  group('an Arabic name whose label was not read', () {
    // Read on a device: `الاسم الكامل` came out as `السم ا`, so the name was
    // never looked up, though the Arabic name was read beside the Latin one.
    List<PassportLine> page({bool arabicName = true}) => [
      at('جمهورية السودان', 330, 0),
      at('THE REPUBLIC OF THE SUDAN', 160, 0),
      at('السم ا', 500, 60),
      at('ABDALLAH NASIR OMARI', 160, 60, 150),
      if (arabicName) at('عبداللى ناصر عبدالله عمراني', 330, 60, 150),
      at('Date of Birth', 0, 180),
      at('01-01-1990', 160, 180),
      ...sudan.lines,
    ];

    test('is the Arabic line beside the Latin name of the MRZ', () {
      final fields = parser.parse(page(), mrz: sudan.mrz).fields;
      expect(fields['arabicName'], 'عبداللى ناصر عبدالله عمراني');
    });

    test('the title row is not taken for the name', () {
      final fields = parser
          .parse(page(arabicName: false), mrz: sudan.mrz)
          .fields;
      expect(fields['arabicName'], isNull);
    });
  });

  group('a birth date the MRZ and its label both lost', () {
    // Read on a device: the MRZ birth date came out as `900011` (a digit lost,
    // so its check failed) and the `Date of Birth` label was garbled, but all
    // three printed dates were read.
    final broken = MrzParser(clock: () => DateTime(2026, 12, 8)).parseLines([
      'PCSDNNASIR<ABDALLAH<OMARI<<ABDALLAH<<<<<<<<<',
      'PP246813678SDN900011M3103256<<<<<<<<<<<<<<<2',
    ], MrzFormat.td3)!;

    List<PassportLine> page(List<String> dates) => [
      for (var i = 0; i < dates.length; i++) at(dates[i], 160, 100.0 + i * 40),
    ];

    test('is the earliest printed date, a year or more before the issue', () {
      final fields = parser
          .parse(page(['01-01-1990', '26-03-2021', '25-03-2031']), mrz: broken)
          .fields;
      expect(fields['dateOfBirth'], '1990/01/01');
      expect(fields['issueDate'], '2021/03/26');
    });

    test('is left empty when two dates could be it', () {
      final fields = parser
          .parse(
            page(['01-01-1990', '12-08-1993', '26-03-2021', '25-03-2031']),
            mrz: broken,
          )
          .fields;
      expect(fields['dateOfBirth'], isNull);
    });
  });

  group('a national number whose label was not read', () {
    // Read on a device: the label `الرقم الوطني` was not recognised, so the
    // number was never looked up. The page here has no label line at all.
    List<PassportLine> page(List<String> numbers) => [
      at('Passport No', 0, 20),
      at('P24681367', 160, 20),
      for (var i = 0; i < numbers.length; i++) at(numbers[i], 160, 60.0 + i),
      at('Date of Birth', 0, 180),
      at('01-01-1990', 160, 180),
      ...sudan.lines,
    ];

    test('is found on a line of its own', () {
      final fields = parser
          .parse(page(['119-0101-1990']), mrz: sudan.mrz)
          .fields;
      expect(fields['nationalNumber'], '11901011990');
    });

    test('a date is not taken for it', () {
      final fields = parser.parse(page([]), mrz: sudan.mrz).fields;
      expect(fields['nationalNumber'], isNull);
    });

    test('two different numbers cannot be told apart: none is returned', () {
      final fields = parser
          .parse(page(['119-0101-1990', '555-1234-0000']), mrz: sudan.mrz)
          .fields;
      expect(fields['nationalNumber'], isNull);
    });

    test('a date that lost its separator is not a second candidate', () {
      final fields = parser
          .parse(page(['119-0101-1990', '2603-2021']), mrz: sudan.mrz)
          .fields;
      expect(fields['nationalNumber'], '11901011990');
    });
  });

  group('issue date with a lost separator', () {
    List<PassportLine> page(String issue) => [
      at('Date of Birth', 0, 180),
      at('01-01-1990', 160, 180),
      at(issue, 160, 220),
      ...sudan.lines,
    ];

    for (final printed in ['2603-2021', '26-032021']) {
      test('$printed is read as 26-03-2021', () {
        final fields = parser.parse(page(printed), mrz: sudan.mrz).fields;
        expect(fields['issueDate'], '2021/03/26');
      });
    }

    test('an impossible month is not repaired', () {
      final fields = parser.parse(page('2619-2021'), mrz: sudan.mrz).fields;
      expect(fields['issueDate'], isNull);
    });
  });
}
