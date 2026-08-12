import '../../../core/env/flavor.dart';

/// A noha as the UI consumes it. Mirrors the `nohas` + `nohaBodies` split in
/// docs/04-DATA-MODEL.md §7.1 so the backend swap is a data-source change,
/// not a screen change.
class Noha {
  const Noha({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.titleUrLatn,
    this.poet,
    required this.lyricsUrdu,
    this.lyricsRoman,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String titleUrLatn;
  final String? poet;
  final String lyricsUrdu;
  final String? lyricsRoman;
}

/// PRODUCTION SEED IS EMPTY — deliberately.
///
/// Noha lyrics are sacred verse. They are never invented, never
/// machine-translated, and never placeholder-ed with lookalike content
/// (contract §7): the committee supplies them and admins enter them. Until
/// then the library shows its designed empty state.
///
/// The dev flavour carries ONE clearly-labelled sample whose body is neutral
/// text, so the list, reader and script toggle are testable without touching
/// sacred content.
List<Noha> seedNohas() {
  if (Env.flavor != Flavor.dev) return const [];
  return const [
    Noha(
      id: 'dev-sample-1',
      titleEn: '[Sample entry — dev build only]',
      titleUr: '[نمونہ اندراج — صرف ڈیو بلڈ]',
      titleUrLatn: '[Sample entry — sirf dev build]',
      poet: '—',
      lyricsUrdu:
          'یہ نمونہ متن ہے۔\nاصل نوحہ کمیٹی فراہم کرے گی۔\nیہ سطر صرف ترتیب جانچنے کے لیے ہے۔',
      lyricsRoman:
          'Yeh namoona matn hai.\nAsl noha committee faraham karegi.\nYeh satr sirf tarteeb jaanchne ke liye hai.',
    ),
  ];
}
