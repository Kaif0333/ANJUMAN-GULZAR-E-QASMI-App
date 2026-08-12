import '../../../core/env/flavor.dart';

/// A majlis as the UI consumes it — mirrors `events/{id}` in
/// docs/04-DATA-MODEL.md §6 so the backend swap is a data-source change.
class Majlis {
  const Majlis({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.titleUrLatn,
    required this.venueEn,
    required this.venueUr,
    required this.startAt,
    this.speakerEn,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String titleUrLatn;
  final String venueEn;
  final String venueUr;
  final DateTime startAt;
  final String? speakerEn;
}

/// Dev-only sample programme so the Majalis screens, the cover-flow and the
/// countdown are experienceable before the committee's real schedule
/// arrives. Every entry is explicitly a sample; production seeds empty and
/// shows the designed empty state (content discipline, contract §7).
List<Majlis> seedMajalis() {
  if (Env.flavor != Flavor.dev) return const [];
  final now = DateTime.now();
  Majlis m(int i, Duration fromNow) => Majlis(
    id: 'dev-majlis-$i',
    titleEn: 'Majlis-e-Aza — sample $i',
    titleUr: 'مجلسِ عزا — نمونہ $i',
    titleUrLatn: 'Majlis-e-Aza — namoona $i',
    venueEn: 'Imambargah (sample venue)',
    venueUr: 'امام بارگاہ (نمونہ)',
    startAt: now.add(fromNow),
    speakerEn: 'Sample Zakir',
  );
  return [
    m(1, const Duration(hours: 26, minutes: 14)),
    m(2, const Duration(days: 2, hours: 3)),
    m(3, const Duration(days: 3, hours: 20)),
    m(4, const Duration(days: 5, hours: 1)),
    m(5, const Duration(days: 6, hours: 22)),
  ];
}
