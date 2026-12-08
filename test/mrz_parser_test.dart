import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/data/mrz/mrz_parser.dart';
import 'package:idlens/src/domain/mrz_data.dart';

void main() {
  final parser = MrzParser(clock: () => DateTime(2026, 10, 28));

  const sudanTd1 = [
    'IDSDN0001234679<<<<<<<<<<<<<<<',
    '9001011M2701079SDN<<<<<<<<<<<4',
    'OMARI<<ABDALLAH<NASIR<ABDALLAH',
  ];

  test('parses the Sudan TD1 sample with all check digits passing', () {
    final mrz = parser.parseLines(sudanTd1, MrzFormat.td1)!;
    expect(mrz.checks, {
      'documentNumber': true,
      'dateOfBirth': true,
      'expiryDate': true,
      'composite': true,
    });
    expect(mrz.documentNumber, '000123467');
    expect(mrz.dateOfBirth, '1990-01-01');
    expect(mrz.expiryDate, '2027-01-07');
    expect(mrz.sex, 'M');
    expect(mrz.nationality, 'SDN');
    expect(mrz.issuingCountry, 'SDN');
    expect(mrz.surname, 'OMARI');
    expect(mrz.givenNames, 'ABDALLAH NASIR ABDALLAH');
  });

  test('repairs letter/digit confusions in OCR text', () {
    final mrz = parser.parseText(
      'some header\n'
      'IDSDNOO01234679<<<<<<<<<<<<<<<\n'
      '9O01011M27O1079SDN<<<<<<<<<<<4\n'
      'OMARI<<ABDALLAH<NASIR<ABDALLAH\n',
    )!;
    expect(mrz.isValid, isTrue);
    expect(mrz.documentNumber, '000123467');
    expect(mrz.dateOfBirth, '1990-01-01');
  });

  test('tolerates spaces and a short line', () {
    final mrz = parser.parseText(
      'IDSDN 000123467 9<<<<<<<<<<<<<<<\n'
      '9001011M2701079SDN<<<<<<<<<<4\n'
      'OMARI<<ABDALLAH<NASIR<ABDALLAH\n',
    );
    expect(mrz, isNotNull);
    expect(mrz!.documentNumber, '000123467');
    // A dropped filler is a misread, not a cut.
    expect(mrz.cutOff, isFalse);
  });

  group('MRZ cut off by the photo', () {
    test('a complete MRZ is not cut', () {
      expect(parser.parseLines(sudanTd1, MrzFormat.td1)!.cutOff, isFalse);
    });

    test('a card past the right edge: name and check digit lost', () {
      // Read on a device: the last character of every line is outside the
      // photo, so ABDALLAH became ABDALLA with no check digit to catch it.
      final mrz = parser.parseText(
        'IDSDN0001234679<<<<<<<<<<<<<<\n'
        '9001011M2701079SDN<<<<<<<<<<<\n'
        'OMARI<<ABDALLAH<NASIR<ABDALLA\n',
      )!;
      expect(mrz.cutOff, isTrue);
    });

    test('only the name line cut is enough', () {
      expect(
        MrzParser.isCut([
          sudanTd1[0],
          sudanTd1[1],
          'OMARI<<ABDALLAH<NASIR<ABDALL',
        ], MrzFormat.td1),
        isTrue,
      );
    });

    // Read on a device (test/fixtures/scans/idBack/good/
    // 2026-11-10_back-d-mrz-misread): the card had 8-9% of room on every
    // side; ML Kit dropped the '<' between ABDALLAH and NASIR.
    test('one < dropped inside a name that fills the line is not a cut', () {
      final mrz = parser.parseText(
        'NAME: ABDALLAH NASIR ABDALLAH OMARI\n'
        'IDSDNO001234679<<<<<<<<<<<<<<<\n'
        '900101 1 M2701079SDN<<<<<<<<<<<4\n'
        '0MARI<<ABDALLAHNASIR<ABDALLAH\n',
      )!;
      expect(mrz.passedChecks, 4);
      expect(mrz.cutOff, isFalse);
    });

    test('the same name line one short with the other lines cut too is a '
        'cut', () {
      // Read on a device (idBack/cut/2026-11-10_back-side-cut): the card ran
      // past the right edge, so every line lost its end.
      final mrz = parser.parseText(
        'IDSDN0001234679<<<<<<<<<<<<<<\n'
        '9001011 M2701079SDN<<<<<<<<<<\n'
        '0MARI<<ABDALLAH<NASIR<ABDALLA\n',
      )!;
      expect(mrz.cutOff, isTrue);
    });

    test('a name line one short is a cut when the check digit is lost', () {
      expect(
        MrzParser.isCut([
          sudanTd1[0],
          '9001011M2701079SDN<<<<<<<<<<<<',
          'OMARI<<ABDALLAH<NASIR<ABDALLA',
        ], MrzFormat.td1),
        isTrue,
      );
    });

    test('a passport name line one short, other line whole, is not cut', () {
      expect(
        MrzParser.isCut([
          'P<UTOERIKSSON<<ANNA<MARIAMARIAMARIAMARIAMAR',
          'L898902C36UTO7408122F1204159ZE184226B<<<<<10',
        ], MrzFormat.td3),
        isFalse,
      );
    });

    test('a lost composite digit is a cut', () {
      expect(
        MrzParser.isCut([
          sudanTd1[0],
          '9001011M2701079SDN<<<<<<<<<<<',
          sudanTd1[2],
        ], MrzFormat.td1),
        isTrue,
      );
    });

    test('a card past the left edge loses the document code', () {
      expect(
        MrzParser.isCut([
          'SDN0001234679<<<<<<<<<<<<<<<',
          '09231M2701079SDN<<<<<<<<<<<4',
          'ARI<<ABDALLAH<NASIR<ABDALLAH',
        ], MrzFormat.td1),
        isTrue,
      );
    });

    test('a short name line ending in filler is a dropped filler', () {
      expect(
        MrzParser.isCut([
          sudanTd1[0],
          sudanTd1[1],
          'OMARI<<ABDALLAH<NASIR<<<<<<<',
        ], MrzFormat.td1),
        isFalse,
      );
    });

    test('a passport whose composite digit is lost is cut', () {
      expect(
        MrzParser.isCut([
          'P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<',
          'L898902C36UTO7408122F1204159ZE184226B<<<<<<',
        ], MrzFormat.td3),
        isTrue,
      );
    });

    test('a complete passport is not cut', () {
      expect(
        MrzParser.isCut([
          'P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<',
          'L898902C36UTO7408122F1204159ZE184226B<<<<<10',
        ], MrzFormat.td3),
        isFalse,
      );
    });
  });

  test('parses the ICAO TD3 specimen', () {
    final mrz = parser.parseText(
      'P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<\n'
      'L898902C36UTO7408122F1204159ZE184226B<<<<<10\n',
    )!;
    expect(mrz.format, MrzFormat.td3);
    expect(mrz.isValid, isTrue);
    expect(mrz.documentNumber, 'L898902C3');
    expect(mrz.dateOfBirth, '1974-08-12');
    expect(mrz.surname, 'ERIKSSON');
    expect(mrz.givenNames, 'ANNA MARIA');
  });

  test('returns null for text without an MRZ', () {
    expect(parser.parseText('الاسم: عثمان\nتاريخ الميلاد 1990/01/01'), isNull);
  });

  group('K misread as filler', () {
    const header =
        'IDSDN0001234679<<<<<<<<<<<<<<<\n9001011M2701079SDN<<<<<<<<<<<4\n';

    test('is removed from a trailing filler run, not left in the name', () {
      final mrz = parser.parseText('${header}SMITH<<MARK<<<K<K<<<<<<<<<<<<<')!;
      expect(mrz.givenNames, 'MARK');
      final khalid = parser.parseText(
        '${header}KARIM<<KHALID<K<<K<K<<<<<<<<<<',
      )!;
      expect(khalid.givenNames, 'KHALID');
    });

    test('is kept when it belongs to a name', () {
      final mrz = parser.parseText('${header}SMITH<<JOHN<K<DOE<<<<<<<<<<<<<')!;
      expect(mrz.givenNames, 'JOHN K DOE');
    });
  });

  group('an empty personal number read as noise', () {
    // A Sudan passport read on a device: ML Kit gave `<<<<<<<KKEKKK<<4` for
    // the personal number, its check digit and the composite digit.
    const name = 'PCSDNAYMAN<AHMED<ABBAS<IBRAHIM<<<<<<<<<<<<<<';
    const noisy = 'PO91282814SDNO112248M3203097<<<<<<<KKEKKK<<4';

    test('is read as empty when the composite digit then passes', () {
      final mrz = parser.parseText('$name\n$noisy')!;
      expect(mrz.isVerified, isTrue);
      expect(mrz.documentNumber, 'P09128281');
      expect(mrz.optionalData, isEmpty);
    });

    test('is left alone when the composite digit still fails', () {
      final mrz = parser.parseText(
        '$name\nPO91282814SDNO112248M3203097<<<<<<<KKEKKK<<7',
      )!;
      expect(mrz.isVerified, isFalse);
    });
  });

  group('a passport line that lost its first character', () {
    // Read on a device: the P of the document number was dropped, so line 2
    // was 43 characters and padding it shifted every field by one.
    const name = 'PCSDNNASIR<ABDALLAH<OMARI<<ABDALLAH<<<<<<<<<';
    const short = '246813678SDN9001011M3103256<<<<<<<<<<<<<<<2';

    test('is restored when the check digits then pass', () {
      final mrz = parser.parseText('$name\n$short')!;
      expect(mrz.isVerified, isTrue);
      expect(mrz.documentNumber, 'P24681367');
      expect(mrz.dateOfBirth, '1990-01-01');
      expect(mrz.expiryDate, '2031-03-25');
      expect(mrz.sex, 'M');
      expect(mrz.nationality, 'SDN');
    });

    test('is left alone when no first character makes the checks pass', () {
      final mrz = parser.parseText(
        '$name\n246813678SDN9001011M3103257<<<<<<<<<<<<<<<2',
      );
      expect(mrz?.isVerified ?? false, isFalse);
    });

    test('a whole line is never changed', () {
      final mrz = parser.parseText(
        '$name\nP246813678SDN9001011M3103256<<<<<<<<<<<<<<<2',
      )!;
      expect(mrz.isVerified, isTrue);
      expect(mrz.documentNumber, 'P24681367');
    });
  });
}
