import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/noha_repository.dart';
import '../data/saved_nohas.dart';
import '../data/seed_nohas.dart';

/// Folds away everything that must not decide a match (spec §9.2): case,
/// bidi control marks, Arabic diacritics, and the Arabic/Urdu letter pairs
/// members type interchangeably (ي↔ی, ك↔ک, ه↔ہ, ة↔ہ).
String _normalize(String s) {
  final buffer = StringBuffer();
  for (final rune in s.toLowerCase().runes) {
    // Bidi isolates/marks and the tashkeel block carry no search meaning.
    if (rune >= 0x2066 && rune <= 0x2069) continue;
    if (rune == 0x200E || rune == 0x200F || rune == 0x061C) continue;
    if (rune >= 0x064B && rune <= 0x0652) continue;
    buffer.writeCharCode(switch (rune) {
      0x064A || 0x0649 => 0x06CC, // ي, ى → ی
      0x0643 => 0x06A9, // ك → ک
      0x0647 || 0x0629 || 0x06C1 => 0x06C1, // ه, ة, ہ → ہ
      _ => rune,
    });
  }
  return buffer.toString().trim();
}

/// Picks the display title for the member's chosen language.
String _titleFor(Noha n, String localeName) => switch (localeName) {
  'ur' => n.titleUr,
  'ur_Latn' => n.titleUrLatn,
  _ => n.titleEn,
};

/// `NHL` — the Noha Library, one of the two tier-1 destinations a pending
/// member can always use (ADR-0001).
///
/// The mockup's anatomy, live: search filters as you type, the chip strip
/// narrows to Popular / New / Saved, hearts toggle optimistically (FR-161),
/// and every dev row is badged Sample until the committee's content lands.
class NohaLibraryScreen extends ConsumerStatefulWidget {
  const NohaLibraryScreen({super.key});

  @override
  ConsumerState<NohaLibraryScreen> createState() => _NohaLibraryScreenState();
}

class _NohaLibraryScreenState extends ConsumerState<NohaLibraryScreen> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  /// What the list actually filters on — the committed query, which trails
  /// the field by [_debounceDelay] (FR-163).
  String _query = '';
  int _filter = 0; // 0 all · 1 popular · 2 new · 3 saved

  static const _debounceDelay = Duration(milliseconds: 250);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String raw) {
    // The clear affordance must appear on the first keystroke, so the field's
    // own state rebuilds now; only the filtering waits.
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(_debounceDelay, () {
      if (!mounted) return;
      setState(() => _query = raw);
    });
  }

  void _clearQuery() {
    _debounce?.cancel();
    _search.clear();
    setState(() => _query = '');
  }

  List<Noha> _visible(List<Noha> all, Set<String> saved) {
    var list = switch (_filter) {
      1 => all.where((n) => n.popular),
      2 => all.where((n) => n.recent),
      3 => all.where((n) => saved.contains(n.id)),
      _ => all.whereType<Noha>(),
    }.toList();
    final q = _normalize(_query);
    if (q.isNotEmpty) {
      list = list
          .where(
            (n) =>
                _normalize(n.titleEn).contains(q) ||
                _normalize(n.titleUrLatn).contains(q) ||
                _normalize(n.titleUr).contains(q) ||
                _normalize(n.reciter ?? '').contains(q),
          )
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final saved = ref.watch(savedNohasProvider);
    // The collection is a bundled asset, so this resolves within a frame or
    // two of startup — no spinner. But "still reading" must never render as
    // "the Anjuman has no nohas": the empty state waits for a real answer.
    final async = ref.watch(nohasProvider);
    final all = async.value ?? const <Noha>[];
    final list = _visible(all, saved);

    return SceneBand(
      kind: BackdropKind.flames,
      image: 'slide_nohas.jpg',
      opacity: 0.35,
      child: SafeArea(
        bottom: false, // content rides beneath the floating nav
        child: all.isEmpty
            ? (async.hasValue || async.hasError
                  ? _EmptyState(message: l10n.emptyContentSoon)
                  : const SizedBox.shrink())
            : ListView.separated(
                key: const PageStorageKey('noha-list'),
                padding: AGQInsets.screen.add(
                  EdgeInsetsDirectional.only(
                    top: AGQSpacing.xl,
                    bottom:
                        MediaQuery.paddingOf(context).bottom +
                        AGQSpacing.bottomClearance,
                  ),
                ),
                // Items 0-2 are the header, search field and filter strip;
                // an empty result renders one explanatory panel instead of
                // rows.
                itemCount: 3 + (list.isEmpty ? 1 : list.length),
                separatorBuilder: (_, i) => SizedBox(
                  height: switch (i) {
                    0 => AGQSpacing.section,
                    1 => AGQSpacing.md,
                    2 => AGQSpacing.lg,
                    _ => AGQSpacing.md,
                  },
                ),
                itemBuilder: (context, i) {
                  if (i == 0) return const _Header();
                  // The header consumed stagger steps 0-1; the prelude takes
                  // 2-3 and rows continue after (the videos/notifications
                  // choreography convention).
                  if (i == 1) {
                    return StaggerIn(
                      index: 2,
                      onceId: 'noha-search',
                      child: _buildSearchField(l10n),
                    );
                  }
                  if (i == 2) {
                    return StaggerIn(
                      index: 3,
                      onceId: 'noha-filter',
                      child: _FilterStrip(
                        selected: _filter,
                        onSelect: (f) => setState(() => _filter = f),
                      ),
                    );
                  }
                  if (list.isEmpty) return _buildNoResults(l10n);
                  final n = i - 3;
                  return StaggerIn(
                    index: n + 4,
                    lazy: n > 7,
                    onceId: 'noha-$n',
                    child: _NohaCard(
                      noha: list[n],
                      saved: saved.contains(list[n].id),
                      onToggleSaved: () => ref
                          .read(savedNohasProvider.notifier)
                          .toggle(list[n].id),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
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
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: _onQueryChanged,
              cursorColor: AGQColors.red300,
              // letterSpacing 0: the member may type Urdu in ANY locale, and
              // tracking severs a joined script (06 §9.3).
              style: AGQTypography.body.copyWith(
                color: AGQColors.fg,
                letterSpacing: 0,
              ),
              decoration: InputDecoration.collapsed(
                hintText: l10n.searchHint,
                hintStyle: AGQTypography.body.copyWith(
                  color: AGQColors.fgQuaternary,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          if (_search.text.isNotEmpty)
            PressableScale(
              semanticLabel: l10n.actionClear,
              onTap: _clearQuery,
              child: const Icon(
                Icons.close,
                size: 18,
                color: AGQColors.fgTertiary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNoResults(AppLocalizations l10n) {
    final query = _query.trim();
    if (query.isNotEmpty) {
      // Spec §5.4 states: a filter with no results names the query and
      // offers one Clear action; the list frame stays.
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: AGQSpacing.section,
        ),
        child: Column(
          children: [
            ScriptBody(text: l10n.nohaNoMatch(query), align: TextAlign.center),
            const SizedBox(height: AGQSpacing.lg),
            PressableScale(
              onTap: _clearQuery,
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AGQSpacing.gutter,
                  vertical: AGQSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: AGQColors.redA18,
                  borderRadius: BorderRadius.circular(AGQRadii.pill),
                  border: Border.all(color: AGQColors.hairlineStrong),
                ),
                child: ScriptBody(
                  text: l10n.actionClear,
                  compact: true,
                  color: AGQColors.red300,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: AGQSpacing.section,
      ),
      child: ScriptBody(
        text: _filter == 3 ? l10n.nohaSavedEmpty : l10n.emptyContentSoon,
        align: TextAlign.center,
      ),
    );
  }
}

/// Editorial header inside the scroll: overline eyebrow, then the screen
/// title large (the Home header pattern).
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StaggerIn(
          onceId: 'noha-eyebrow',
          child: Eyebrow(text: l10n.navNohas),
        ),
        const SizedBox(height: AGQSpacing.md),
        StaggerIn(
          index: 1,
          onceId: 'noha-title',
          child: ScriptTitle(
            text: l10n.nohaLibraryTitle,
            latinStyle: AGQTypography.h1,
            align: TextAlign.start,
          ),
        ),
      ],
    );
  }
}

class _NohaCard extends StatelessWidget {
  const _NohaCard({
    required this.noha,
    required this.saved,
    required this.onToggleSaved,
  });

  final Noha noha;
  final bool saved;
  final VoidCallback onToggleSaved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);
    final urdu = l10n.localeName == 'ur';
    final title = _titleFor(noha, l10n.localeName);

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
                  // Urdu titles in their own direction, never ellipsised
                  // (RTL fade rule, 06 §9.3); Latin titles in the card
                  // style.
                  if (urdu)
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: tokens.typography.urTitle.copyWith(
                          color: AGQColors.fg,
                          fontSize: 18,
                        ),
                      ),
                    )
                  else
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: AGQTypography.h3.copyWith(color: AGQColors.fg),
                    ),
                  const SizedBox(height: AGQSpacing.xs),
                  // The mockup row's second line: the reciter, plus the
                  // honesty badge on dev seed content.
                  Row(
                    children: [
                      if (noha.reciter != null)
                        Flexible(
                          child: Text(
                            noha.reciter!,
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                            style: AGQTypography.bodySm.copyWith(
                              color: AGQColors.fgTertiary,
                            ),
                          ),
                        ),
                      if (noha.sample) ...[
                        const SizedBox(width: AGQSpacing.sm),
                        Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AGQSpacing.sm,
                            vertical: AGQSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AGQRadii.chip),
                            border: Border.all(color: AGQColors.hairline),
                          ),
                          child: ScriptBody(
                            text: l10n.sampleTag,
                            compact: true,
                            color: AGQColors.fgQuaternary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AGQSpacing.md),
            PressableScale(
              haptic: true,
              semanticLabel: l10n.filterSaved,
              // Announces the state, not just the control: without this a
              // reader says "Saved, button" on an unsaved noha.
              semanticToggled: saved,
              onTap: onToggleSaved,
              child: Icon(
                saved ? Icons.favorite : Icons.favorite_border,
                size: 20,
                color: saved ? AGQColors.red300 : AGQColors.fgTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterStrip extends StatelessWidget {
  const _FilterStrip({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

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
      // The tap-target floor, not the chip's visual height — the pill is
      // drawn by its own padding inside this rail (FR-057).
      height: AGQSpacing.tapTarget,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: AGQSpacing.sm),
        itemBuilder: (context, i) {
          final on = i == selected;
          return PressableScale(
            onTap: () => onSelect(i),
            child: Center(
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AGQSpacing.lg,
                  vertical: AGQSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: on ? AGQColors.redA18 : AGQColors.surface2,
                  borderRadius: BorderRadius.circular(AGQRadii.pill),
                  border: Border.all(
                    color: on ? AGQColors.hairlineStrong : AGQColors.hairline,
                  ),
                ),
                child: ScriptBody(
                  text: labels[i],
                  compact: true,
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

/// The reader's script — whichever of the three the noha carries.
enum _NohaScript { urdu, roman, english }

/// `NHR` — the reader. Script switching cross-fades IN PLACE, never a page
/// swap, so the reader keeps their line (spec §2b signature moments). A noha
/// whose text has not arrived yet shows the respectful pending panel —
/// sacred verse is never invented (contract §7).
class NohaReaderScreen extends StatefulWidget {
  const NohaReaderScreen({super.key, required this.noha});

  final Noha noha;

  @override
  State<NohaReaderScreen> createState() => _NohaReaderScreenState();
}

class _NohaReaderScreenState extends State<NohaReaderScreen> {
  _NohaScript? _script;

  List<_NohaScript> get _available => [
    if (widget.noha.lyricsUrdu != null) _NohaScript.urdu,
    if (widget.noha.lyricsRoman != null) _NohaScript.roman,
    if (widget.noha.lyricsEn != null) _NohaScript.english,
  ];

  /// A noha ALWAYS opens in the script it was given to us in, whatever the
  /// app's language is set to — the committee's own text is the text, and a
  /// transcription is only ever shown because the reader asked for it
  /// (client direction, 2026-08-13). The app language decides only which
  /// script to fall back to when the original is missing.
  _NohaScript? _defaultScript(String localeName, List<_NohaScript> available) {
    final original = switch (widget.noha.originalScript) {
      NohaScriptSource.urdu => _NohaScript.urdu,
      NohaScriptSource.roman => _NohaScript.roman,
      NohaScriptSource.english => _NohaScript.english,
    };
    if (available.contains(original)) return original;

    final preference = switch (localeName) {
      'ur' => const [_NohaScript.urdu, _NohaScript.roman, _NohaScript.english],
      'ur_Latn' => const [
        _NohaScript.roman,
        _NohaScript.english,
        _NohaScript.urdu,
      ],
      _ => const [_NohaScript.english, _NohaScript.roman, _NohaScript.urdu],
    };
    for (final s in preference) {
      if (available.contains(s)) return s;
    }
    return null;
  }

  String _segmentLabel(AppLocalizations l10n, _NohaScript s) => switch (s) {
    _NohaScript.urdu => l10n.nohaScriptUrdu,
    _NohaScript.roman => l10n.nohaScriptRoman,
    _NohaScript.english => l10n.nohaScriptEnglish,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);
    final available = _available;
    final script = _script ?? _defaultScript(l10n.localeName, available);
    final urduLocale = l10n.localeName == 'ur';
    final title = _titleFor(widget.noha, l10n.localeName);

    return Scaffold(
      appBar: AppBar(
        title: urduLocale
            ? Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  title,
                  style: tokens.typography.urLabel.copyWith(
                    color: AGQColors.fg,
                    fontSize: 16,
                  ),
                ),
              )
            : Text(
                title,
                style: AGQTypography.h3.copyWith(color: AGQColors.fg),
              ),
        actions: [
          if (available.length > 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AGQSpacing.md),
              child: SegmentedButton<_NohaScript>(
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
                  for (final s in available)
                    ButtonSegment(
                      value: s,
                      // «اردو» is Arabic script in every locale, so the
                      // label can never take the tracked Latin micro style
                      // the M3 theme would otherwise hand it.
                      label: ScriptBody(
                        text: _segmentLabel(l10n, s),
                        compact: true,
                        color: AGQColors.fg,
                      ),
                    ),
                ],
                selected: {script!},
                onSelectionChanged: (s) => setState(() => _script = s.first),
              ),
            ),
          // FR-171: the text must be takeable — a member copies a stanza to
          // send to family. Sacred verse is copied whole, never truncated.
          if (available.isNotEmpty)
            PressableScale(
              haptic: true,
              semanticLabel: l10n.actionCopy,
              onTap: () async {
                final text = switch (script!) {
                  _NohaScript.urdu => widget.noha.lyricsUrdu!,
                  _NohaScript.roman => widget.noha.lyricsRoman!,
                  _NohaScript.english => widget.noha.lyricsEn!,
                };
                await Clipboard.setData(ClipboardData(text: text));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: ScriptBody(
                      text: l10n.actionCopy,
                      color: AGQColors.fg,
                    ),
                    backgroundColor: AGQColors.surface3,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: const Icon(
                Icons.copy_outlined,
                size: 20,
                color: AGQColors.fgTertiary,
              ),
            ),
          const SizedBox(width: AGQSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: available.isEmpty
            ? _PendingLyrics(noha: widget.noha)
            // ONE scroll view outside the switcher: the reader keeps their
            // line when the script changes - only the text cross-fades
            // (07 §5).
            : SingleChildScrollView(
                key: const PageStorageKey('noha-reader'),
                padding: AGQInsets.screen.add(
                  const EdgeInsetsDirectional.only(
                    top: AGQSpacing.xl,
                    bottom: AGQSpacing.huge,
                  ),
                ),
                child: AnimatedSwitcher(
                  // Shared-axis-Y ±0.15 over 300 ms (02 §5.5, 07 row 20):
                  // the scripts trade places on the reading axis rather than
                  // dissolving, so the eye follows the line it was on.
                  duration: AGQDur.reveal,
                  switchInCurve: AGQCurve.sheet,
                  switchOutCurve: AGQCurve.sheet,
                  transitionBuilder: (child, animation) {
                    final reduced = MotionScope.of(context).reduced;
                    final fade = FadeTransition(
                      opacity: animation,
                      child: child,
                    );
                    if (reduced) return fade;
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.15),
                        end: Offset.zero,
                      ).animate(animation),
                      child: fade,
                    );
                  },
                  child: switch (script!) {
                    _NohaScript.urdu => Directionality(
                      key: const ValueKey('urdu'),
                      textDirection: TextDirection.rtl,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Says plainly that this script is not yet the
                          // committee's own. Unverified transcription of
                          // sacred verse must never pass for verified text
                          // (contract §7 / ADR-0017).
                          if (widget.noha.urduIsDraft) ...[
                            _DraftNotice(message: l10n.nohaUrduDraft),
                            const SizedBox(height: AGQSpacing.xl),
                          ],
                          Text(
                            // Sacred text: never animated per glyph, never
                            // ellipsised, never letter-spaced; TextAlign.start
                            // always (06 §9.3).
                            widget.noha.lyricsUrdu!,
                            textAlign: TextAlign.start,
                            style: tokens.typography.urVerse.copyWith(
                              color: AGQColors.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Latin verse is forced LTR: under the ur locale the
                    // ambient direction is RTL, which would right-align
                    // Roman/English lines and throw their end punctuation to
                    // the wrong side (CLAUDE.md §5).
                    _NohaScript.roman => Directionality(
                      key: const ValueKey('roman'),
                      textDirection: TextDirection.ltr,
                      child: Text(
                        widget.noha.lyricsRoman!,
                        textAlign: TextAlign.start,
                        style: AGQTypography.bodyLg.copyWith(
                          color: AGQColors.fg,
                          height: 2.0,
                          fontFamily: AGQFonts.gulzar,
                        ),
                      ),
                    ),
                    _NohaScript.english => Directionality(
                      key: const ValueKey('english'),
                      textDirection: TextDirection.ltr,
                      child: Text(
                        widget.noha.lyricsEn!,
                        textAlign: TextAlign.start,
                        style: AGQTypography.bodyLg.copyWith(
                          color: AGQColors.fg,
                          height: 1.8,
                        ),
                      ),
                    ),
                  },
                ),
              ),
      ),
    );
  }
}

/// A quiet, non-alarming note above the verse. Deliberately understated —
/// it informs, it does not scold, and it never competes with the text.
class _DraftNotice extends StatelessWidget {
  const _DraftNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.lg,
        vertical: AGQSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AGQColors.fgTertiary),
          const SizedBox(width: AGQSpacing.md),
          Expanded(
            child: ScriptBody(
              text: message,
              compact: true,
              color: AGQColors.fgTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

/// The respectful stand-in while a noha awaits its committee text: the
/// title with reverence, the reciter, and one quiet line of explanation.
class _PendingLyrics extends StatelessWidget {
  const _PendingLyrics({required this.noha});

  final Noha noha;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);
    final urdu = l10n.localeName == 'ur';
    final title = _titleFor(noha, l10n.localeName);

    // Scrollable, and centred only while it fits: at 200% text scale a
    // Nastaliq title plus this copy overflows a phone screen, and a member
    // who needs large type is exactly who must still read it.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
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
                  if (urdu)
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: tokens.typography.urTitle.copyWith(
                          color: AGQColors.fg,
                        ),
                      ),
                    )
                  else
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AGQTypography.h2.copyWith(color: AGQColors.fg),
                    ),
                  if (noha.reciter != null) ...[
                    const SizedBox(height: AGQSpacing.sm),
                    Text(
                      noha.reciter!,
                      textAlign: TextAlign.center,
                      style: AGQTypography.bodySm.copyWith(
                        color: AGQColors.fgTertiary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AGQSpacing.xl),
                  ScriptBody(
                    text: l10n.nohaLyricsPending,
                    align: TextAlign.center,
                  ),
                ],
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
            ScriptBody(text: message, align: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
