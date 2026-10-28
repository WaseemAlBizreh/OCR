import 'package:flutter_test/flutter_test.dart';
import 'package:mrz/features/identity_scan/data/mrz/mrz_parser.dart';
import 'package:mrz/features/identity_scan/domain/mrz_data.dart';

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
    const header = 'IDSDN0001234679<<<<<<<<<<<<<<<\n9001011M2701079SDN<<<<<<<<<<<4\n';

    test('is removed from a trailing filler run, not left in the name', () {
      final mrz = parser.parseText('${header}SMITH<<MARK<<<K<K<<<<<<<<<<<<<')!;
      expect(mrz.givenNames, 'MARK');
      final khalid = parser.parseText('${header}KARIM<<KHALID<K<<K<K<<<<<<<<<<')!;
      expect(khalid.givenNames, 'KHALID');
    });

    test('is kept when it belongs to a name', () {
      final mrz = parser.parseText('${header}SMITH<<JOHN<K<DOE<<<<<<<<<<<<<')!;
      expect(mrz.givenNames, 'JOHN K DOE');
    });
  });
}
