import 'package:flutter_test/flutter_test.dart';
import 'package:idlens/src/domain/image_quality.dart';
import 'package:idlens/src/domain/scan_issue.dart';
import 'package:idlens/src/domain/validation_limits.dart';

void main() {
  ImageQuality quality({
    double sharpness = 300,
    double brightness = 160,
    double glare = 0.02,
    double coverage = 0.9,
  }) => ImageQuality(
    sharpness: sharpness,
    brightness: brightness,
    glareShare: glare,
    documentCoverage: coverage,
  );

  test('a sharp, evenly lit band has no problem', () {
    expect(quality().problem, isNull);
  });

  test('low sharpness is not clear', () {
    expect(quality(sharpness: 10).problem, ScanIssue.imageNotClear);
  });

  group('with a verified MRZ', () {
    const limits = ValidationLimits.standard;

    test('sharpness between 45 and 60 is not a problem', () {
      expect(
        quality(sharpness: 50).problemWith(limits, mrzVerified: true),
        isNull,
      );
    });

    test('a very soft photo is still not clear', () {
      // An ID back with a verified MRZ that the user called not clear.
      expect(
        quality(
          sharpness: 36.6,
          brightness: 85.2,
        ).problemWith(limits, mrzVerified: true),
        ScanIssue.imageNotClear,
      );
    });

    test('without a verified MRZ the same photo is still not clear', () {
      expect(
        quality(sharpness: 40).problemWith(limits),
        ScanIssue.imageNotClear,
      );
    });

    test('low brightness alone is not a problem either', () {
      // The photo of a passport read with every check digit passing:
      // sharpness 51.3, brightness 86.9.
      expect(
        quality(
          sharpness: 51.3,
          brightness: 86.9,
          coverage: 0.77,
        ).problemWith(limits, mrzVerified: true),
        isNull,
      );
    });

    test('glare and a far document still count', () {
      expect(
        quality(glare: 0.4).problemWith(limits, mrzVerified: true),
        ScanIssue.imageNotClear,
      );
      expect(
        quality(
          sharpness: 50,
          coverage: 0.3,
        ).problemWith(limits, mrzVerified: true),
        ScanIssue.documentNotInFrame,
      );
    });
  });

  test('low brightness is not clear', () {
    expect(quality(brightness: 30).problem, ScanIssue.imageNotClear);
  });

  test('a large white share is not clear', () {
    expect(quality(glare: 0.4).problem, ScanIssue.imageNotClear);
  });

  test('a small document in a dark frame is not-in-frame, not too dark', () {
    // Measured on a device: passport far from the camera, MRZ still read.
    expect(
      quality(brightness: 105.3, sharpness: 616.6, coverage: 0.4).problem,
      ScanIssue.documentNotInFrame,
    );
  });

  group('distance, for a document filling a share of the box', () {
    // The photo is the box plus a 6% margin on every side.
    double coverageAt(double widthInBox) =>
        (widthInBox / 1.12) * (widthInBox / 1.12);

    // Since the 2026-11-10 calibration (limit 0.55): the labelled far scans
    // were 76-83% of the box, the good ones 90% or more.
    for (final width in [1.0, 0.95, 0.9]) {
      test('${(width * 100).round()}% of the box is accepted', () {
        expect(quality(coverage: coverageAt(width)).problem, isNull);
      });
    }

    for (final width in [0.8, 0.76, 0.6]) {
      test('${(width * 100).round()}% of the box is too far', () {
        expect(
          quality(coverage: coverageAt(width)).problem,
          ScanIssue.documentNotInFrame,
        );
      });
    }
  });

  test('the dim, unclear passport photo measured on a device is flagged', () {
    // sharpness 45.9, brightness 96.1, glare 0.00015
    expect(
      quality(sharpness: 45.9, brightness: 96.1, glare: 0.00015).problem,
      ScanIssue.imageNotClear,
    );
  });

  group('ScanIssueResolver', () {
    test('a cut-off document is documentNotInFrame even with an MRZ', () {
      expect(
        ScanIssueResolver.resolve(cutOff: true),
        ScanIssue.documentNotInFrame,
      );
    });

    test('a cut-off document wins over a dark photo', () {
      expect(
        ScanIssueResolver.resolve(
          imageIssue: ScanIssue.imageNotClear,
          cutOff: true,
        ),
        ScanIssue.documentNotInFrame,
      );
    });

    test('a far document wins even when the MRZ was read', () {
      expect(
        ScanIssueResolver.resolve(imageIssue: ScanIssue.documentNotInFrame),
        ScanIssue.documentNotInFrame,
      );
    });

    test('a readable page without an MRZ keeps the photo problem', () {
      expect(
        ScanIssueResolver.resolve(
          contentMissing: true,
          imageIssue: ScanIssue.imageNotClear,
        ),
        ScanIssue.imageNotClear,
      );
    });

    test('a found MRZ with a dark photo reports the photo', () {
      expect(
        ScanIssueResolver.resolve(imageIssue: ScanIssue.imageNotClear),
        ScanIssue.imageNotClear,
      );
    });

    test('a wrong document is never replaced', () {
      expect(
        ScanIssueResolver.resolve(wrongDocument: true),
        ScanIssue.wrongDocument,
      );
    });

    test('a document out of the frame beats a wrong document', () {
      expect(
        ScanIssueResolver.resolve(wrongDocument: true, cutOff: true),
        ScanIssue.documentNotInFrame,
      );
      expect(
        ScanIssueResolver.resolve(
          wrongDocument: true,
          imageIssue: ScanIssue.documentNotInFrame,
        ),
        ScanIssue.documentNotInFrame,
      );
    });

    test('an MRZ page reports the missing MRZ before an unclear photo', () {
      expect(
        ScanIssueResolver.resolve(
          mrzPage: true,
          contentMissing: true,
          imageIssue: ScanIssue.imageNotClear,
        ),
        ScanIssue.contentNotFound,
      );
    });

    test('an MRZ page with its MRZ read still reports an unclear photo', () {
      expect(
        ScanIssueResolver.resolve(
          mrzPage: true,
          imageIssue: ScanIssue.imageNotClear,
        ),
        ScanIssue.imageNotClear,
      );
    });

    test('an unread MRZ on a clear, framed photo is contentNotFound', () {
      expect(
        ScanIssueResolver.resolve(contentMissing: true),
        ScanIssue.contentNotFound,
      );
    });

    test('an unread MRZ on an unclear photo stays imageNotClear', () {
      expect(
        ScanIssueResolver.resolve(
          contentMissing: true,
          imageIssue: ScanIssue.imageNotClear,
        ),
        ScanIssue.imageNotClear,
      );
    });

    test('nothing wrong gives null', () {
      expect(ScanIssueResolver.resolve(), isNull);
    });
  });
}
