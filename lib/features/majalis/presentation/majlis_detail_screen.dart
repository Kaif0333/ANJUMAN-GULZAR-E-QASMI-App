import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/bidi.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/widgets/sanad_frame.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/majalis_repository.dart';
import '../data/majlis_links.dart';
import '../domain/majlis.dart';
import 'majlis_format.dart';

/// `MJD` — the majlis detail (spec §5.3).
///
/// Everything needed to attend: when, where, who, how to get there, and a way
/// to pass it on. The document is **listened to**, not read once, so a
/// cancellation entered by the committee while a member has this screen open
/// appears immediately — which is the entire reason a cancelled majlis stays
/// visible instead of vanishing (FR-142).
///
/// Deliberately NOT built: **Remind me** (FR-150). It needs a local-
/// notification scheduler and the `timezone` package to fire at
/// `startAt − 60 min` in the VENUE zone; neither is installed. A button that
/// looked like it set a reminder and did not would be worse than no button, so
/// there is no button. The server-side 24 h reminder still runs.
class MajlisDetailScreen extends ConsumerWidget {
  const MajlisDetailScreen({super.key, required this.majlisId, this.initial});

  final String majlisId;

  /// Handed through from the list so the title never skeletons for content the
  /// member is already looking at.
  final Majlis? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(majlisProvider(majlisId));
    // A real answer of `null` means the document is GONE — deleted while this
    // screen was open. That must not fall back to the list's copy, or a
    // deleted majlis would keep advertising a venue nobody will be at.
    final deleted = async.hasValue && async.value == null;
    final majlis = deleted ? null : (async.value ?? initial);

    if (majlis == null) {
      return Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: AGQInsets.cardHero,
              child: async.isLoading
                  // Nothing to say yet. A spinner over a screen the member
                  // just tapped into reads as breakage; the app's own black
                  // reads as a screen still arriving.
                  ? const SizedBox.shrink()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_busy_outlined,
                          size: 40,
                          color: AGQColors.fgQuaternary,
                        ),
                        const SizedBox(height: AGQSpacing.lg),
                        ScriptBody(
                          text: async.hasError
                              ? _errorMessage(l10n, async.error)
                              : l10n.majlisNotFound,
                          align: TextAlign.center,
                        ),
                        const SizedBox(height: AGQSpacing.xl),
                        AgqButton.secondary(
                          label: l10n.actionRetry,
                          onTap: () => ref.invalidate(majlisProvider(majlisId)),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      );
    }

    return _MajlisDetailBody(majlis: majlis, fromCache: async.isLoading);
  }
}

String _errorMessage(AppLocalizations l10n, Object? error) => switch (error) {
  MajalisFailure(kind: MajalisFailureKind.offline) => l10n.errOffline,
  MajalisFailure(kind: MajalisFailureKind.permissionDenied) =>
    l10n.errAccessRevoked,
  _ => l10n.majalisLoadFailed,
};

class _MajlisDetailBody extends StatefulWidget {
  const _MajlisDetailBody({required this.majlis, required this.fromCache});

  final Majlis majlis;
  final bool fromCache;

  @override
  State<_MajlisDetailBody> createState() => _MajlisDetailBodyState();
}

class _MajlisDetailBodyState extends State<_MajlisDetailBody> {
  /// The share sheet's anchor. `sharePositionOrigin` is required and a zero
  /// rect crashes on iOS 26 (`16 §H`), so the rect comes from the real button.
  final _shareKey = GlobalKey();

  Majlis get _majlis => widget.majlis;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = contentLanguageOf(context);

    final title = _majlis.title.resolve(language);
    final venue = _majlis.venueName.resolve(language);
    final speaker = _majlis.speaker.resolve(language);
    final description = _majlis.description.resolve(language);
    final occasion = _majlis.hijri.label.resolve(language);
    final hijriLine = MajlisFormat.hijri(l10n, _majlis.hijri);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _DetailHeroDelegate(
              topPadding: MediaQuery.paddingOf(context).top,
              majlis: _majlis,
              title: title,
              devicePixelWidth:
                  (MediaQuery.sizeOf(context).width *
                          MediaQuery.devicePixelRatioOf(context))
                      .round(),
            ),
          ),
          SliverPadding(
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                top: AGQSpacing.xl,
                bottom:
                    MediaQuery.paddingOf(context).bottom + AGQSpacing.section,
              ),
            ),
            sliver: SliverList.list(
              children: [
                if (_majlis.cancelled) ...[
                  StaggerIn(
                    onceId: 'mjd-cancelled-${_majlis.id}',
                    child: _CancelledNotice(
                      message: l10n.majlisCancelledNotice,
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.xl),
                ],
                if (occasion != null) ...[
                  StaggerIn(
                    index: 1,
                    onceId: 'mjd-occasion-${_majlis.id}',
                    child: Eyebrow(
                      text: occasion.value,
                      color: AGQColors.accentOn(AGQColors.bg),
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.md),
                ],
                // ── when ──────────────────────────────────────────────────
                StaggerIn(
                  index: 2,
                  onceId: 'mjd-when-${_majlis.id}',
                  child: _Block(
                    label: l10n.majlisWhenLabel,
                    children: [
                      if (hijriLine != null) ...[
                        ScriptBody(
                          text: hijriLine,
                          latinStyle: AGQTypography.bodyLg,
                          color: AGQColors.fg,
                        ),
                        const SizedBox(height: AGQSpacing.xs),
                      ],
                      ScriptBody(
                        text: MajlisFormat.gregorian(l10n, _majlis.startWall),
                        color: AGQColors.fgSecondary,
                      ),
                      const SizedBox(height: AGQSpacing.sm),
                      // Digits stay LTR whatever the paragraph does
                      // (`06 §9.4` rule 5).
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          MajlisFormat.timeRange(l10n, _majlis),
                          style: AGQTypography.numeralOrnament.copyWith(
                            fontSize: 20,
                            color: AGQColors.fg,
                          ),
                        ),
                      ),
                      if (_majlis.crossesMidnight) ...[
                        const SizedBox(height: AGQSpacing.xs),
                        ScriptBody(
                          text: l10n.majlisEndsNextMorning,
                          compact: true,
                          color: AGQColors.fgTertiary,
                        ),
                      ],
                      const SizedBox(height: AGQSpacing.sm),
                      ScriptBody(
                        text: l10n.majlisVenueTimeNote,
                        compact: true,
                        color: AGQColors.fgTertiary,
                      ),
                    ],
                  ),
                ),
                // ── who ───────────────────────────────────────────────────
                if (speaker != null) ...[
                  const SizedBox(height: AGQSpacing.section),
                  StaggerIn(
                    index: 3,
                    onceId: 'mjd-speaker-${_majlis.id}',
                    child: _Block(
                      label: l10n.majlisSpeakerLabel,
                      children: [
                        // A name is localised by SCRIPT, never translated.
                        ScriptTitle(
                          text: speaker.value,
                          latinStyle: AGQTypography.h3,
                          align: TextAlign.start,
                        ),
                      ],
                    ),
                  ),
                ],
                // ── where ─────────────────────────────────────────────────
                if (venue != null) ...[
                  const SizedBox(height: AGQSpacing.section),
                  StaggerIn(
                    index: 4,
                    onceId: 'mjd-venue-${_majlis.id}',
                    child: _Block(
                      label: l10n.majlisVenueLabel,
                      children: [
                        ScriptBody(
                          text: venue.value,
                          latinStyle: AGQTypography.bodyLg,
                          color: AGQColors.fg,
                        ),
                      ],
                    ),
                  ),
                ],
                // ── description ───────────────────────────────────────────
                if (description != null) ...[
                  const SizedBox(height: AGQSpacing.section),
                  StaggerIn(
                    index: 5,
                    onceId: 'mjd-about-${_majlis.id}',
                    child: _Block(
                      label: l10n.majlisAboutLabel,
                      children: [
                        ScriptBody(
                          text: description.value,
                          latinStyle: AGQTypography.body.copyWith(height: 1.7),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AGQSpacing.xxl),
                StaggerIn(
                  index: 6,
                  onceId: 'mjd-actions-${_majlis.id}',
                  child: Row(
                    children: [
                      // FR-151: no directions data means NO button, never a
                      // disabled one.
                      if (_majlis.hasDirections) ...[
                        Expanded(
                          child: AgqButton.primary(
                            label: l10n.majlisDirections,
                            onTap: () => _openDirections(
                              venue?.value ?? l10n.majlisVenueLabel,
                            ),
                          ),
                        ),
                        const SizedBox(width: AGQSpacing.md),
                      ],
                      Expanded(
                        child: KeyedSubtree(
                          key: _shareKey,
                          child: AgqButton.secondary(
                            label: l10n.majlisShare,
                            onTap: () => _share(
                              l10n,
                              title: title?.value,
                              hijriLine: hijriLine,
                              venue: venue?.value,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.fromCache) ...[
                  const SizedBox(height: AGQSpacing.xl),
                  ScriptBody(
                    text: l10n.offlineNotice,
                    compact: true,
                    align: TextAlign.center,
                    color: AGQColors.fgTertiary,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openDirections(String venueName) async {
    final l10n = AppLocalizations.of(context);
    final uri = MajlisLinks.directions(_majlis, venueName: venueName);
    if (uri == null) return;
    final opened = await MajlisLinks.open(uri);
    if (!opened && mounted) {
      _tell(l10n.majlisDirectionsFailed);
    }
  }

  Future<void> _share(
    AppLocalizations l10n, {
    required String? title,
    required String? hijriLine,
    required String? venue,
  }) async {
    final box = _shareKey.currentContext?.findRenderObject();
    // A zero rect crashes iOS 26. If the button has not been laid out there is
    // nothing safe to hand the platform, so nothing is handed to it.
    if (box is! RenderBox || !box.hasSize) {
      _tell(l10n.majlisShareFailed);
      return;
    }
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final text = MajlisLinks.majlisShareText(
      title: title ?? l10n.navMajalis,
      hijriLine: hijriLine,
      gregorianDate: MajlisFormat.gregorian(l10n, _majlis.startWall),
      // The same clock the screen shows, so a shared message never disagrees
      // with what the member was looking at — minus the bidi isolates, which
      // are a rendering aid and never leave the app (`04 §1`).
      timeRange: AgqBidi.strip(MajlisFormat.timeRange(l10n, _majlis)),
      venueName: venue ?? '',
      signature: l10n.appTitle,
      cancelledNotice: _majlis.cancelled ? l10n.majlisCancelledNotice : null,
    );
    final shared = await MajlisLinks.share(
      text: text,
      subject: title ?? l10n.navMajalis,
      origin: origin,
    );
    if (!shared && mounted) _tell(l10n.majlisShareFailed);
  }

  void _tell(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: ScriptBody(text: message, color: AGQColors.fg),
        backgroundColor: AGQColors.surface4,
      ),
    );
  }
}

/// The scroll-scrubbed hero (spec §5.3, `07 §9`): `shrinkOffset` IS the clock,
/// so the motion is glued to the finger and can never play at the wrong speed.
/// Image parallax, title 26 → 18 sp, and a crimson hairline that appears only
/// above t > 0.85. **No shader runs here** (FR-154) — gradient and parallax
/// only.
class _DetailHeroDelegate extends SliverPersistentHeaderDelegate {
  const _DetailHeroDelegate({
    required this.topPadding,
    required this.majlis,
    required this.title,
    required this.devicePixelWidth,
  });

  final double topPadding;
  final Majlis majlis;
  final ResolvedText? title;

  /// FR-153 — a 3000 × 2000 hero would otherwise hold 24 MB of decoded image.
  final int devicePixelWidth;

  @override
  double get maxExtent => 260 + topPadding;

  @override
  double get minExtent => kToolbarHeight + topPadding;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final reduced = MotionScope.of(context).reduced;
    final s = reduced ? (t < 0.5 ? 0.0 : 1.0) : t;
    final imageUrl = majlis.imageUrl;
    final resolved = title;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Transform.translate(
              // Parallax: the plate drifts up at 40 % of the scrub.
              offset: Offset(0, -40 * s),
              child: imageUrl == null
                  ? const ScenePaint(
                      kind: BackdropKind.skyline,
                      image: 'majalis_hero.jpg',
                    )
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      cacheWidth: devicePixelWidth,
                      // A photograph that will not load must not leave a hole
                      // where the committee's own imagery belongs.
                      errorBuilder: (_, _, _) => const ScenePaint(
                        kind: BackdropKind.skyline,
                        image: 'majalis_hero.jpg',
                      ),
                    ),
            ),
          ),
          // The Azadari scrim: solid for the first fifth, never a flat dim.
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AGQColors.bgMarketing,
                    AGQColors.scrimModal,
                    AGQColors.bg,
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 1 - s,
                child: SanadFrame(
                  inset: 12,
                  arm: 14,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          if (resolved != null)
            PositionedDirectional(
              start: AGQSpacing.gutter,
              end: AGQSpacing.gutter,
              bottom: AGQSpacing.gutter + (1 - s) * AGQSpacing.sm,
              child: Directionality(
                textDirection: resolved.direction,
                child: Text(
                  resolved.value,
                  maxLines: 2,
                  // Arabic script is never ellipsised — a severed Nastaliq
                  // word is not a shortened word (`06 §9.3`).
                  overflow: TextOverflow.fade,
                  softWrap: true,
                  style: TextStyle.lerp(
                    AGQTypography.h1.copyWith(color: AGQColors.fg),
                    AGQTypography.h3.copyWith(color: AGQColors.fg),
                    s,
                  ),
                ),
              ),
            ),
          if (s > 0.85)
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: Container(height: 1, color: AGQColors.red500),
            ),
          // The back affordance rides above everything: a pushed route without
          // one is a dead end (contract rule 8).
          PositionedDirectional(
            top: topPadding,
            start: AGQSpacing.xs,
            child: const BackButton(color: AGQColors.fg),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_DetailHeroDelegate old) =>
      old.majlis.id != majlis.id ||
      old.majlis.imageUrl != majlis.imageUrl ||
      old.title?.value != title?.value ||
      old.topPadding != topPadding;
}

/// A cancellation is stated plainly, once, at the top — somebody reading this
/// may already be on their way. Crimson is the BRAND, not the alarm (`06 §5`),
/// so this is a hairline-ringed plate in fgTertiary, not a red banner.
class _CancelledNotice extends StatelessWidget {
  const _CancelledNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairlineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.event_busy_outlined,
                size: 18,
                color: AGQColors.fgTertiary,
              ),
              const SizedBox(width: AGQSpacing.sm),
              Flexible(
                child: Eyebrow(
                  text: l10n.majlisCancelledChip,
                  color: AGQColors.fgTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AGQSpacing.md),
          ScriptBody(text: message, color: AGQColors.fgSecondary),
        ],
      ),
    );
  }
}

/// A labelled block: tracked overline, then content.
class _Block extends StatelessWidget {
  const _Block({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(text: label),
        const SizedBox(height: AGQSpacing.sm),
        ...children,
      ],
    );
  }
}
