import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/ui.dart' show rootBundle;
import 'seed_nohas.dart';

/// The Anjuman's own noha collection, read from the bundled asset.
///
/// This is REAL content the client supplied on 2026-08-13 — not sample data —
/// so it ships in every flavour and the library is full on first launch with
/// no network. It mirrors the `nohas` + `nohaBodies` shape in
/// docs/04-DATA-MODEL.md, so when the backend lands only this provider's
/// source changes; no screen moves.
///
/// The `roman` body is the client's text EXACTLY as supplied and is what the
/// reader opens on. `urdu` is a script transcription of that same text —
/// same words, Urdu script — carried as a DRAFT until the committee verifies
/// it (docs/15 §7 permits transliteration as an admin draft only). There is
/// no English body: rendering meaning is translation, which stays forbidden.
const _assetPath = 'assets/data/nohas.json';

Future<List<Noha>> loadNohas() async {
  final raw = await rootBundle.loadString(_assetPath);
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final list = decoded['nohas'] as List<dynamic>;
  return list
      .cast<Map<String, dynamic>>()
      .map(
        (n) => Noha(
          id: n['id'] as String,
          titleEn: n['titleRoman'] as String,
          titleUr: (n['titleUrdu'] as String?) ?? n['titleRoman'] as String,
          titleUrLatn: n['titleRoman'] as String,
          reciter: n['reciter'] as String?,
          poet: n['poet'] as String?,
          lyricsRoman: n['roman'] as String?,
          lyricsUrdu: n['urdu'] as String?,
          urduIsDraft: n['urdu'] != null,
          // Every noha in this collection came to us in Roman Urdu, so that
          // is what the reader opens on in all three app languages.
          originalScript: NohaScriptSource.roman,
          popular: (n['popular'] as bool?) ?? false,
          recent: (n['recent'] as bool?) ?? false,
        ),
      )
      .toList(growable: false);
}

/// Watched by the library and the reader. Keeps the async read off every
/// rebuild and gives both screens the same list identity.
final nohasProvider = FutureProvider<List<Noha>>((ref) => loadNohas());
