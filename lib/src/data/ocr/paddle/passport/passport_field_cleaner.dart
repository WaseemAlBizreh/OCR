/// Repairs of passport values that no check digit covers, each decided by
/// something else on the page, never by a guess.
class PassportFieldCleaner {
  PassportFieldCleaner._();

  /// [value] when it is a real `yyyy-mm-dd` date, else null. An MRZ date from
  /// a shifted or misread line can be garbage (`209231`).
  static String? validIso(String? value) {
    if (value == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return null;
    }
    final date = DateTime.tryParse(value);
    return date != null && date.toIso8601String().startsWith(value)
        ? value
        : null;
  }

  /// An MRZ [name] without the filler OCR left in it, judged against the
  /// [printed] Latin name on the same page (any word order).
  ///
  /// The MRZ name has no check digit, and OCR reads `<` as `K` or `TC`:
  /// `OMARI<KABDALLAH` for `OMARI<<ABDALLAH`. A word that is not printed is
  /// changed only when that is certain:
  /// - a word starting with `K` whose rest is a printed word loses the `K`;
  /// - a word of one or two letters that is not printed is dropped.
  /// A printed word, or any other word, is kept. Without a printed name of at
  /// least two words, [name] is returned as it is.
  static String? name(String? name, String? printed) {
    if (name == null || printed == null) return name;
    final printedWords = {
      for (final w in printed.toUpperCase().split(RegExp(r'[^A-Z]+')))
        if (w.isNotEmpty) w,
    };
    if (printedWords.length < 2) return name;
    final kept = <String>[];
    for (final word in name.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      if (printedWords.contains(word)) {
        kept.add(word);
      } else if (word.length > 1 &&
          word.startsWith('K') &&
          printedWords.contains(word.substring(1))) {
        kept.add(word.substring(1));
      } else if (word.length <= 2) {
        continue;
      } else {
        kept.add(word);
      }
    }
    return kept.join(' ');
  }
}
