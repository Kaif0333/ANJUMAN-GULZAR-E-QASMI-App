import '../../../core/env/flavor.dart';

/// Which script a noha was actually GIVEN to the Anjuman in. The reader
/// always opens on this one, whatever the app's language is set to — the
/// other scripts exist so a member can choose them, not so the app can
/// choose for them (client direction, 2026-08-13).
enum NohaScriptSource { urdu, roman, english }

/// A noha as the UI consumes it. Mirrors the `nohas` + `nohaBodies` split in
/// docs/04-DATA-MODEL.md §7.1 so the backend swap is a data-source change,
/// not a screen change.
class Noha {
  const Noha({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.titleUrLatn,
    this.reciter,
    this.poet,
    this.lyricsUrdu,
    this.lyricsRoman,
    this.lyricsEn,
    this.urduIsDraft = false,
    this.originalScript = NohaScriptSource.urdu,
    this.popular = false,
    this.recent = false,
    this.sample = false,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String titleUrLatn;

  /// Who recites it — the mockup row's second line.
  final String? reciter;
  final String? poet;

  /// Sacred verse arrives from the committee; null renders the reader's
  /// respectful pending panel, never invented text (contract §7).
  final String? lyricsUrdu;
  final String? lyricsRoman;
  final String? lyricsEn;

  /// True when [lyricsUrdu] is a script transcription of [lyricsRoman] that
  /// the committee has not yet verified. The reader says so plainly rather
  /// than presenting unchecked script as the Anjuman's own text — docs/15 §7
  /// permits transliteration as an admin draft ONLY.
  final bool urduIsDraft;

  /// The script this noha's authoritative text is written in — the one the
  /// reader opens on. See [NohaScriptSource].
  final NohaScriptSource originalScript;

  /// Filter-strip metadata — backend fields later, seeded until then.
  final bool popular;
  final bool recent;

  /// True on every dev seed row — rendered as the Sample badge.
  final bool sample;
}

/// PRODUCTION SEED IS EMPTY — deliberately.
///
/// Noha lyrics are sacred verse. They are never invented, never
/// machine-translated, and never placeholder-ed with lookalike content
/// (contract §7): the committee supplies them and admins enter them. Until
/// then the library shows its designed empty state.
///
/// The dev flavour carries the client-approved demo list: real, famous noha
/// titles with their reciters (the pairings come from the client's own
/// mockup sheet), every row badged Sample. Their bodies are deliberately
/// null — the reader shows the pending panel instead of fake verse. One
/// final entry carries clearly-labelled neutral text in all three scripts
/// so the reader and its script toggle stay testable.
List<Noha> seedNohas() {
  if (Env.flavor != Flavor.dev) return const [];
  return const [
    Noha(
      id: 'dev-noha-01',
      titleEn: 'Ali Akbar (a.s.)',
      titleUr: 'علی اکبر علیہ السلام',
      titleUrLatn: 'Ali Akbar (a.s.)',
      reciter: 'Farhan Ali Waris',
      popular: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-02',
      titleEn: 'Abbas Alamdar (a.s.)',
      titleUr: 'عباس علمدار علیہ السلام',
      titleUrLatn: 'Abbas Alamdar (a.s.)',
      reciter: 'Nadeem Sarwar',
      popular: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-03',
      titleEn: 'Chalo Chalein Karbala',
      titleUr: 'چلو چلیں کربلا',
      titleUrLatn: 'Chalo Chalein Karbala',
      reciter: 'Mir Hasan Mir',
      popular: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-04',
      titleEn: 'Yeh Shan Hai',
      titleUr: 'یہ شان ہے',
      titleUrLatn: 'Yeh Shan Hai',
      reciter: 'Anjuman Nohay',
      sample: true,
    ),
    Noha(
      id: 'dev-noha-05',
      titleEn: 'Shahadat Imam Hussain (a.s.)',
      titleUr: 'شہادت امام حسین علیہ السلام',
      titleUrLatn: 'Shahadat Imam Hussain (a.s.)',
      reciter: 'Irfan Haider',
      popular: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-06',
      titleEn: 'Ya Hussain (a.s.)',
      titleUr: 'یا حسین علیہ السلام',
      titleUrLatn: 'Ya Hussain (a.s.)',
      reciter: 'Anjuman Nohay',
      recent: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-07',
      titleEn: 'Salaam-e-Aakhir',
      titleUr: 'سلامِ آخر',
      titleUrLatn: 'Salaam-e-Aakhir',
      reciter: 'Anjuman Nohay',
      recent: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-08',
      titleEn: 'Alvida Shah-e-Karbala',
      titleUr: 'الوداع شاہِ کربلا',
      titleUrLatn: 'Alvida Shah-e-Karbala',
      reciter: 'Anjuman Nohay',
      recent: true,
      sample: true,
    ),
    Noha(
      id: 'dev-noha-09',
      titleEn: 'Karbala Ka Manzar',
      titleUr: 'کربلا کا منظر',
      titleUrLatn: 'Karbala Ka Manzar',
      reciter: 'Anjuman Nohay',
      sample: true,
    ),
    Noha(
      id: 'dev-sample-1',
      titleEn: '[Sample entry — dev build only]',
      titleUr: '[نمونہ اندراج — صرف ڈیو بلڈ]',
      titleUrLatn: '[Sample entry — sirf dev build]',
      reciter: '—',
      sample: true,
      lyricsUrdu:
          'یہ نمونہ متن ہے۔\nاصل نوحہ کمیٹی فراہم کرے گی۔\nیہ سطر صرف ترتیب جانچنے کے لیے ہے۔',
      lyricsRoman:
          'Yeh namoona matn hai.\nAsl noha committee faraham karegi.\nYeh satr sirf tarteeb jaanchne ke liye hai.',
      lyricsEn:
          'This is sample text.\nThe committee will provide the real noha.\nThis line only tests the layout.',
    ),
  ];
}
