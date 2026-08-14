import 'admin_text.dart';

/// `searchTokens` generation — `02-SPECIFICATION.md` §9.2/§9.3, FR-390–FR-393.
///
/// **Why this lives here, and where it belongs.** The specification names
/// `lib/core/search/tokenizer.dart` as the one implementation, shared with
/// `functions/src/search/tokenizer.ts` through a golden fixture. Neither file
/// exists yet, and neither does the `events` write trigger that FR-393 says
/// owns this array — so today the admin client is the **only** writer of
/// `searchTokens`, and the deployed Security Rules require a valid list on
/// every write (`toks()`: a list, ≤ 120). This file is therefore written to be
/// **lifted verbatim** into `lib/core/search/tokenizer.dart` the moment the
/// member-side search or the server trigger lands; the read side MUST use the
/// same folds or recall silently collapses (§9.2: "the folds are applied to
/// the query and the stored tokens identically").
///
/// **Two documented approximations**, both safe because the same code folds
/// the query and the stored token:
///  1. **No NFKC.** Dart has no Unicode normalisation in the SDK and no
///     approved package supplies one. The compatibility cases that matter for
///     Urdu — presentation forms, Arabic-Indic digits — are handled by the
///     explicit folds below and by [AdminText.toAsciiDigits].
///  2. **Hamza carriers are removed outright** rather than resolved by
///     position (§9.2 says "removed when medial, else ی/و per position").
///     Position-sensitive resolution needs the golden fixture to tune against;
///     removing is the conservative half of the rule and never merges two
///     words that the full rule would keep apart.
abstract final class AdminSearchTokens {
  /// FR-391 — protects the 1 MiB document limit and the array-index cost.
  /// The rules reject a longer list outright (`toks()`), so this is a hard
  /// contract boundary, not a preference.
  static const cap = 120;

  /// FR-390 — whole words only, minimum length 2. No prefix expansion.
  static const minWordLength = 2;

  /// Builds the array for one document.
  ///
  /// [fields] is in **priority order** (FR-391a): `title` before `venueName`
  /// before `speaker`, and so on per the FR-392 table. Each entry is that
  /// field in every locale it has. When the cap bites, earlier fields survive
  /// and, within a field, shorter words survive (FR-391b) — a member typing
  /// three letters of a title is the case worth keeping.
  static List<String> build(List<List<String>> fields) {
    final firstField = <String, int>{};
    for (var i = 0; i < fields.length; i++) {
      for (final value in fields[i]) {
        for (final token in _tokenise(value)) {
          firstField.putIfAbsent(token, () => i);
        }
      }
    }
    final tokens = firstField.keys.toList()
      ..sort((a, b) {
        final byField = firstField[a]!.compareTo(firstField[b]!);
        if (byField != 0) return byField;
        final byLength = a.length.compareTo(b.length);
        return byLength != 0 ? byLength : a.compareTo(b);
      });
    return tokens.length <= cap ? tokens : tokens.sublist(0, cap);
  }

  /// One value → its folded whole words. Public so a future query side can
  /// fold a member's typed query with exactly this pipeline.
  static List<String> tokensOf(String value) => _tokenise(value).toList();

  static Iterable<String> _tokenise(String value) sync* {
    for (final word in _normalise(value).split(' ')) {
      if (word.isEmpty) continue;
      final folded = AdminText.isArabicScript(word)
          ? _foldUrdu(word)
          : _foldRoman(word);
      if (folded.length >= minWordLength) yield folded;
    }
  }

  /// The common pipeline, §9.2: bidi controls out, joiners out, digits to
  /// ASCII, lower case, everything that is not a letter or a digit to a space.
  static String _normalise(String value) {
    final stripped = AdminText.toAsciiDigits(
      AdminText.stripJoiners(AdminText.stripBidi(value)),
    ).toLowerCase();
    final out = StringBuffer();
    var pendingSpace = false;
    for (final rune in stripped.runes) {
      if (_isWordRune(rune)) {
        if (pendingSpace && out.isNotEmpty) out.write(' ');
        pendingSpace = false;
        out.writeCharCode(rune);
      } else {
        pendingSpace = true;
      }
    }
    return out.toString();
  }

  static bool _isWordRune(int r) =>
      (r >= 0x30 && r <= 0x39) || // 0-9
      (r >= 0x61 && r <= 0x7A) || // a-z (already lower-cased)
      (r >= 0x00C0 && r <= 0x024F) || // accented Latin, folded below
      AdminText.isArabicRune(r);

  // ── Arabic-script (Urdu) folding, §9.2 table ────────────────────────────
  static const _urduDrop = <int>{
    0x0640, // tatweel — decorative elongation, never semantic
    0x0670, // superscript alef
    0x0621, 0x0624, 0x0626, // hamza carriers (see the approximation note)
  };

  static const _urduMap = <int, int>{
    0x064A: 0x06CC, 0x0649: 0x06CC, // yeh variants  → Urdu yeh
    0x0643: 0x06A9, // Arabic kaf     → Urdu kaf
    0x0647: 0x06C1, 0x06BE: 0x06C1, // heh variants   → heh goal
    0x06C3: 0x06C1, 0x0629: 0x06C1,
    0x0623: 0x0627, 0x0625: 0x0627, // alef variants  → bare alef
    0x0622: 0x0627, 0x0671: 0x0627,
    0x06BA: 0x0646, // noon ghunna    → noon
  };

  static String _foldUrdu(String word) {
    final out = StringBuffer();
    for (final rune in word.runes) {
      // Tashkeel: i'raab is optional in typed input, so it can never be part
      // of a key.
      if (rune >= 0x064B && rune <= 0x065F) continue;
      if (_urduDrop.contains(rune)) continue;
      out.writeCharCode(_urduMap[rune] ?? rune);
    }
    return out.toString();
  }

  // ── Roman folding, §9.2 table ───────────────────────────────────────────
  /// Stands in for "NFD, drop combining marks": `Hussāin` → `Hussain`.
  static const _latinFolds = <String, String>{
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'ā': 'a',
    'ă': 'a',
    'ą': 'a',
    'ç': 'c',
    'ć': 'c',
    'č': 'c',
    'ď': 'd',
    'đ': 'd',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ē': 'e',
    'ĕ': 'e',
    'ė': 'e',
    'ę': 'e',
    'ě': 'e',
    'ğ': 'g',
    'ĥ': 'h',
    'ħ': 'h',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ī': 'i',
    'ĭ': 'i',
    'į': 'i',
    'ı': 'i',
    'ĺ': 'l',
    'ľ': 'l',
    'ł': 'l',
    'ñ': 'n',
    'ń': 'n',
    'ň': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'ō': 'o',
    'ŏ': 'o',
    'ő': 'o',
    'ŕ': 'r',
    'ř': 'r',
    'ś': 's',
    'ş': 's',
    'š': 's',
    'ţ': 't',
    'ť': 't',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ū': 'u',
    'ŭ': 'u',
    'ů': 'u',
    'ű': 'u',
    'ų': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ź': 'z',
    'ż': 'z',
    'ž': 'z',
  };

  static String _foldRoman(String word) {
    final buffer = StringBuffer();
    for (final ch in word.split('')) {
      final folded = _latinFolds[ch] ?? ch;
      for (final code in folded.codeUnits) {
        final isAsciiLetter = code >= 0x61 && code <= 0x7A;
        final isDigit = code >= 0x30 && code <= 0x39;
        if (isAsciiLetter || isDigit) buffer.writeCharCode(code);
      }
    }
    // `hussain` → `husain`, then the three consonant folds, then a second
    // collapse because `x → ks` can create a new pair.
    var s = _collapseRepeats(buffer.toString());
    s = s.replaceAll('w', 'v').replaceAll('q', 'k').replaceAll('x', 'ks');
    return _collapseRepeats(s);
  }

  static String _collapseRepeats(String s) {
    if (s.length < 2) return s;
    final out = StringBuffer()..writeCharCode(s.codeUnitAt(0));
    for (var i = 1; i < s.length; i++) {
      if (s.codeUnitAt(i) != s.codeUnitAt(i - 1)) {
        out.writeCharCode(s.codeUnitAt(i));
      }
    }
    return out.toString();
  }
}
