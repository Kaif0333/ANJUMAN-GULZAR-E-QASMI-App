import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/seed_nohas.dart';

/// `NHL` — the Noha Library, one of the two tier-1 destinations a pending
/// member can always use (ADR-0001).
class NohaLibraryScreen extends StatelessWidget {
  const NohaLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nohas = seedNohas();

    return SafeArea(
      bottom: false, // content rides beneath the floating nav
      child: nohas.isEmpty
          ? _EmptyState(message: l10n.emptyContentSoon)
          : ListView.separated(
              key: const PageStorageKey('noha-list'),
              padding: AGQInsets.screen.add(
                EdgeInsetsDirectional.only(
                  top: AGQSpacing.lg,
                  bottom:
                      MediaQuery.paddingOf(context).bottom +
                      AGQSpacing.bottomClearance,
                ),
              ),
              // rows 0-1 are the search field and the filter strip.
              itemCount: nohas.length + 2,
              separatorBuilder: (_, _) => const SizedBox(height: AGQSpacing.md),
              itemBuilder: (context, i) {
                if (i == 0) return const _SearchField();
                if (i == 1) return const _FilterStrip();
                final n = i - 2;
                return StaggerIn(
                  index: n,
                  lazy: n > 7,
                  onceId: 'noha-$n',
                  child: _NohaCard(noha: nohas[n]),
                );
              },
            ),
    );
  }
}

class _NohaCard extends StatelessWidget {
  const _NohaCard({required this.noha});

  final Noha noha;

  @override
  Widget build(BuildContext context) {
    final tokens = AGQTokens.of(context);
    return PressableScale(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => NohaReaderScreen(noha: noha)),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
        padding: AGQInsets.card,
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          children: [
            // The mockup's play affordance: the crimson seal, circular.
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AGQColors.red500, AGQColors.red600],
                ),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: AGQColors.fg,
                size: 26,
              ),
            ),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Urdu title in its own direction, never ellipsised (RTL
                  // fade rule, 06 §9.3).
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      noha.titleUr,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: tokens.typography.urTitle.copyWith(
                        color: AGQColors.fg,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  Text(
                    noha.titleUrLatn,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: AGQTypography.bodySm.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AGQSpacing.md),
            const Icon(
              Icons.favorite_border,
              size: 20,
              color: AGQColors.fgTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// The mockup's search field — visual-first; live filtering arrives with
/// the backend search tokens.
class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AGQSpacing.lg),
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.pill),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 20, color: AGQColors.fgTertiary),
          const SizedBox(width: AGQSpacing.md),
          Text(
            l10n.searchHint,
            style: AGQTypography.body.copyWith(color: AGQColors.fgQuaternary),
          ),
        ],
      ),
    );
  }
}

class _FilterStrip extends StatefulWidget {
  const _FilterStrip();

  @override
  State<_FilterStrip> createState() => _FilterStripState();
}

class _FilterStripState extends State<_FilterStrip> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.filterAll,
      l10n.filterPopular,
      l10n.filterNew,
      l10n.filterSaved,
    ];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: AGQSpacing.sm),
        itemBuilder: (context, i) {
          final on = i == _selected;
          return PressableScale(
            onTap: () => setState(() => _selected = i),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AGQSpacing.lg,
              ),
              decoration: BoxDecoration(
                color: on ? AGQColors.redA18 : AGQColors.surface2,
                borderRadius: BorderRadius.circular(AGQRadii.pill),
                border: Border.all(
                  color: on ? AGQColors.hairlineStrong : AGQColors.hairline,
                ),
              ),
              child: Text(
                labels[i],
                style: AGQTypography.micro.copyWith(
                  color: on ? AGQColors.red300 : AGQColors.fgTertiary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// `NHR` — the reader. The Urdu ⇄ Roman switch cross-fades IN PLACE, never a
/// page swap, so the reader keeps their line (spec §2b signature moments).
class NohaReaderScreen extends StatefulWidget {
  const NohaReaderScreen({super.key, required this.noha});

  final Noha noha;

  @override
  State<NohaReaderScreen> createState() => _NohaReaderScreenState();
}

class _NohaReaderScreenState extends State<NohaReaderScreen> {
  bool _roman = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);
    final hasRoman = widget.noha.lyricsRoman != null;

    return Scaffold(
      appBar: AppBar(
        title: Directionality(
          textDirection: TextDirection.rtl,
          child: Text(
            widget.noha.titleUr,
            style: tokens.typography.urLabel.copyWith(
              color: AGQColors.fg,
              fontSize: 16,
            ),
          ),
        ),
        actions: [
          if (hasRoman)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AGQSpacing.md),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  side: const WidgetStatePropertyAll(
                    BorderSide(color: AGQColors.hairlineStrong),
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                        ? AGQColors.fg
                        : AGQColors.fgTertiary,
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                        ? AGQColors.redA18
                        : AGQColors.transparent,
                  ),
                ),
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.nohaScriptUrdu)),
                  ButtonSegment(value: true, label: Text(l10n.nohaScriptRoman)),
                ],
                selected: {_roman},
                onSelectionChanged: (s) => setState(() => _roman = s.first),
              ),
            ),
        ],
      ),
      body: SafeArea(
        // ONE scroll view outside the switcher: the reader keeps their line
        // when the script changes - only the text cross-fades (07 §5).
        child: SingleChildScrollView(
          key: const PageStorageKey('noha-reader'),
          padding: AGQInsets.screen.add(
            const EdgeInsetsDirectional.only(
              top: AGQSpacing.xl,
              bottom: AGQSpacing.huge,
            ),
          ),
          child: AnimatedSwitcher(
            duration: AGQDur.standard,
            switchInCurve: AGQCurve.sheet,
            switchOutCurve: AGQCurve.sheet,
            child: _roman
                ? Text(
                    widget.noha.lyricsRoman!,
                    key: const ValueKey('roman'),
                    textAlign: TextAlign.start,
                    style: AGQTypography.bodyLg.copyWith(
                      color: AGQColors.fg,
                      height: 2.0,
                      fontFamily: AGQFonts.gulzar,
                    ),
                  )
                : Directionality(
                    key: const ValueKey('urdu'),
                    textDirection: TextDirection.rtl,
                    child: Text(
                      // Sacred text: never animated per glyph, never
                      // ellipsised, never letter-spaced; TextAlign.start
                      // always (06 §9.3).
                      widget.noha.lyricsUrdu,
                      textAlign: TextAlign.start,
                      style: tokens.typography.urVerse.copyWith(
                        color: AGQColors.fg,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AGQInsets.cardHero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.menu_book_outlined,
              size: 40,
              color: AGQColors.fgQuaternary,
            ),
            const SizedBox(height: AGQSpacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AGQTypography.body.copyWith(color: AGQColors.fgSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
