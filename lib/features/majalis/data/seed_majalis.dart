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
  // DEMO DATA REMOVED (client direction, 2026-08-14): every screen ships
  // its designed empty state until admins enter the real thing. Sample rows
  // in a build the committee is about to hand round a hall are a liability —
  // somebody photographs a fake majlis or a fake office-holder and it
  // circulates as fact.
  return const [];
}
