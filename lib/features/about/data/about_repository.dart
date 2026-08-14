import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/localized_text.dart';

/// The committee's own words about the Anjuman, for the About screen.
///
/// Reads **only** `config/app`, deliberately. The admin settings bundle also
/// loads `config/donation` and `config/calendar`, and both of those require
/// tier 2 — so reusing it here would make About fail with permission-denied
/// for exactly the members most likely to open it: the ones still waiting to
/// be approved. `config/app` is the one document the rules make readable to
/// everyone, because the force-update gate has to work before sign-in.
class AboutText {
  const AboutText({required this.story, required this.contact});

  final LocalizedText story;
  final LocalizedText contact;

  static const empty = AboutText(
    story: LocalizedText.empty,
    contact: LocalizedText.empty,
  );
}

/// Null rather than throwing when the committee has not written anything yet,
/// or when there is no backend at all — About must still introduce the
/// organisation from what ships inside the app.
final aboutTextProvider = FutureProvider<AboutText>((ref) async {
  try {
    Firebase.app();
  } catch (_) {
    return AboutText.empty;
  }
  try {
    final snap = await FirebaseFirestore.instance.doc('config/app').get();
    final d = snap.data();
    if (d == null) return AboutText.empty;
    return AboutText(
      story: LocalizedText.fromMap(d['aboutUs']),
      contact: LocalizedText.fromMap(d['contact']),
    );
  } catch (_) {
    return AboutText.empty;
  }
});
