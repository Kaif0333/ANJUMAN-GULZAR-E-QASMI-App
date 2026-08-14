import 'dart:ui' show Rect;

import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/bidi.dart';
import '../domain/majlis.dart';

/// The two platform hand-offs a majlis offers: Directions and Share.
///
/// They live in `data/` for the same reason Firestore does — a screen states
/// intent, this file owns the platform contract, and both can be exercised
/// without a device. Neither touches Firebase.
abstract final class MajlisLinks {
  /// FR-151. `mapUrl` is opened **verbatim** when present: the committee
  /// pastes a real Google Maps link and rewriting it would break the short
  /// links `maps.app.goo.gl` hands out. Otherwise a `geo:` URI is built from
  /// `geo`, with the venue name percent-encoded and bidi controls stripped —
  /// an unstripped U+2068 in a URI is a malformed URI, and bidi controls never
  /// leave the presentation layer (`06 §9.4`).
  ///
  /// Returns null when the majlis carries neither, in which case the button is
  /// **hidden**, never shown disabled.
  static Uri? directions(Majlis majlis, {required String venueName}) {
    final mapUrl = majlis.mapUrl;
    if (mapUrl != null && mapUrl.isNotEmpty) {
      final uri = Uri.tryParse(AgqBidi.strip(mapUrl));
      // https only (`04 §6`) — anything else in that field is a defect, and
      // handing an arbitrary scheme to the OS is how an app becomes a
      // redirector.
      if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
        return uri;
      }
    }
    final lat = majlis.latitude;
    final lng = majlis.longitude;
    if (lat == null || lng == null) return null;
    final label = Uri.encodeComponent(AgqBidi.strip(venueName).trim());
    return Uri.parse('geo:$lat,$lng?q=$lat,$lng($label)');
  }

  /// Hands the URI to the OS. `externalApplication` so a maps link opens the
  /// maps app rather than an in-app browser tab.
  ///
  /// Returns false rather than throwing: on a phone with no maps app the
  /// member gets a sentence explaining that, not a crash.
  static Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// FR-520 / FR-522 / §11. Text only — never text plus an image, because
  /// WhatsApp drops the text when an image is attached (FR-521).
  ///
  /// `sharePositionOrigin` is **required**: omitting it, or passing a zero
  /// rect, crashes on iOS 26 (`16 §H`). The caller computes it from the
  /// invoking widget, never from a hardcoded rectangle.
  ///
  /// The share payload in §11 ends with a deep link. **It is deliberately
  /// absent here.** Android App Links replaced Firebase Dynamic Links, the
  /// host is still `TODO` in `AndroidManifest.xml`, and `config/app` carries
  /// no link base — so any URL this file could emit would be invented and
  /// would arrive in somebody's WhatsApp as a dead link. The line returns the
  /// moment a real host exists.
  static Future<bool> share({
    required String text,
    required String subject,
    required Rect origin,
  }) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          // FR-522 / AC-SHR-3: no bidi control character ever leaves in a
          // shared string.
          text: AgqBidi.strip(text),
          subject: AgqBidi.strip(subject),
          sharePositionOrigin: origin,
        ),
      );
      return result.status != ShareResultStatus.unavailable;
    } catch (_) {
      return false;
    }
  }

  /// The §11 `MJD` payload, minus the deep-link line (see [share]).
  ///
  /// Composed in the SHARER's active language, so a member forwarding to their
  /// mohalla group sends the words they are reading.
  static String majlisShareText({
    required String title,
    required String? hijriLine,
    required String gregorianDate,
    required String timeRange,
    required String venueName,
    required String signature,
    String? cancelledNotice,
  }) {
    final when = hijriLine == null
        ? gregorianDate
        : '$hijriLine · $gregorianDate';
    return <String>[
      title,
      ?cancelledNotice,
      when,
      '$timeRange · $venueName',
      '',
      signature,
    ].join('\n');
  }
}
