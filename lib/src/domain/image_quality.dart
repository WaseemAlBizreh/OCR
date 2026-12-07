import 'package:idlens/src/domain/scan_issue.dart';
import 'package:idlens/src/domain/validation_limits.dart';

/// Measurements of the MRZ band of a photo, and what they say about it.
class ImageQuality {
  const ImageQuality({
    required this.sharpness,
    required this.brightness,
    required this.glareShare,
    this.documentCoverage = 1,
  });

  /// Variance of the Laplacian on a band normalised to [bandWidth] pixels
  /// wide. Low means blurry.
  final double sharpness;

  /// Mean grey level, 0..255.
  final double brightness;

  /// Share (0..1) of nearly white pixels.
  final double glareShare;

  /// Share (0..1) of the frame taken by the document's bounding box. Low when
  /// the document is far from the camera or only partly in the frame.
  final double documentCoverage;

  // Tuned from one bad on-device photo (sharpness 45.9, brightness 96.1), so
  // provisional: check them against good photos (the measured values are in
  // toJson) before trusting them.
  static const bandWidth = 1000;
  static const minSharpness = 60.0;

  /// The sharpness floor for a page whose MRZ was read with every check digit
  /// passing (see [problemWith]): lower than [minSharpness], because the text
  /// was proved legible, but not zero, because a very soft photo can still
  /// give a lucky read and the rest of the page is then unreliable. Set from
  /// two device photos with a verified MRZ: a passport at 51.3 the user wants
  /// accepted, an ID back at 36.6 the user called not clear. Provisional: two
  /// samples; recalibrate when more are labelled.
  static const minSharpnessVerifiedMrz = 45.0;
  static const minBrightness = 110.0;
  static const maxGlareShare = 0.20;

  /// Below this share of the photo the document is too far away. The camera
  /// crops 6% wider than the box on every side, so a document as wide as a
  /// share `w` of the box covers about `(w / 1.12)²` of the photo:
  ///
  /// | Width in the box | Coverage | Result |
  /// |---|---|---|
  /// | 100% | 0.80 | accepted |
  /// | 90% | 0.65 | accepted |
  /// | 83% | 0.55 | the limit |
  /// | 80% | 0.51 | too far |
  /// | 60% | 0.29 | too far |
  ///
  /// Calibrated 2026-11-10 from the labelled scans in test/fixtures/scans
  /// (test/regression/calibrate_test.dart): far 0.255, 0.463, 0.514, 0.555;
  /// good 0.653 to 0.932 (16 scans). Every value from 0.56 to 0.64 separates
  /// them; 0.60 is the middle. It was 0.42, which accepted three of the four
  /// far scans. Provisional: 4 far samples, two photographed from a screen.
  static const minDocumentCoverage = 0.55;

  /// The most likely reason the document could not be read well (an issue
  /// code), or null when nothing stands out. A document far from the frame
  /// comes first, as its dark surroundings would otherwise read as a dark
  /// photo.
  ScanIssue? get problem => problemWith(ValidationLimits.standard);

  /// [problem] judged with other [limits] (regression calibration) and,
  /// optionally, with [mrzVerified]: the page's MRZ was read with every check
  /// digit passing and nothing cut off. That is proof the text was legible, so
  /// brightness is not judged, and sharpness only against the lower
  /// [ValidationLimits.minSharpnessVerifiedMrz] (a photo that reads correctly
  /// is not retaken for being a little dim or soft). Glare and a document
  /// too far from the frame still count: glare can hide the rest of the page,
  /// which the MRZ proves nothing about.
  ScanIssue? problemWith(ValidationLimits limits, {bool mrzVerified = false}) {
    if (documentCoverage < limits.minDocumentCoverage) {
      return ScanIssue.documentNotInFrame;
    }
    final notClear = mrzVerified
        ? glareShare > limits.maxGlareShare ||
              sharpness < limits.minSharpnessVerifiedMrz
        : brightness < limits.minBrightness ||
              glareShare > limits.maxGlareShare ||
              sharpness < limits.minSharpness;
    return notClear ? ScanIssue.imageNotClear : null;
  }

  Map<String, dynamic> toJson() => {
    'sharpness': sharpness,
    'brightness': brightness,
    'glareShare': glareShare,
    'documentCoverage': documentCoverage,
    'issue': problem?.name,
  };
}
