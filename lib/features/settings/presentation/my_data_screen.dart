import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/bidi.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../consent/data/privacy_failure.dart';
import '../../consent/presentation/privacy_message.dart';
import '../data/privacy_repository.dart';

/// The DPDP access right as a screen (docs/12 §5, open question 5).
///
/// `exportMyData` returns the member's own documents; this renders them as
/// they are stored, field name and all. That is deliberate: the right is to
/// see what is held, and a prettified summary invites the question of what
/// was left out. Field names are stored data, not app copy, so they are not
/// translated — the section headings around them are.
class MyDataScreen extends ConsumerWidget {
  const MyDataScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final export = ref.watch(myDataProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        opacity: 0.35,
        child: SafeArea(
          bottom: false,
          child: ListView(
            key: const PageStorageKey('my-data-list'),
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                top: AGQSpacing.xl + kToolbarHeight,
                bottom:
                    MediaQuery.paddingOf(context).bottom +
                    AGQSpacing.bottomClearance,
              ),
            ),
            children: [
              StaggerIn(
                child: Eyebrow(
                  text: l10n.appTitle,
                  color: AGQColors.accentOn(AGQColors.bg),
                ),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 1,
                child: ScriptTitle(
                  text: l10n.exportTitle,
                  latinStyle: AGQTypography.h1,
                  align: TextAlign.start,
                ),
              ),
              const SizedBox(height: AGQSpacing.lg),
              StaggerIn(
                index: 2,
                child: ScriptBody(
                  text: l10n.exportIntro,
                  latinStyle: AGQTypography.body.copyWith(height: 1.7),
                ),
              ),
              const SizedBox(height: AGQSpacing.xl),
              ...export.when(
                loading: () => const [_LoadingSections()],
                error: (error, _) => [
                  _ErrorCard(
                    message: error is PrivacyException
                        ? privacyFailureMessage(
                            l10n,
                            error.failure,
                            fallback: l10n.exportFailed,
                          )
                        : l10n.exportFailed,
                    retryLabel: l10n.actionRetry,
                    onRetry: () => ref.invalidate(myDataProvider),
                  ),
                ],
                data: (data) => _sections(context, l10n, data),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    AppLocalizations l10n,
    Map<String, Object?> data,
  ) {
    // Keys are fixed by functions/src/consent.ts — exportMyData returns
    // exactly these five, and a missing one means "we hold none of that".
    final blocks = <(String, Object?)>[
      (l10n.exportSectionUser, data['user']),
      (l10n.exportSectionApplication, data['application']),
      (l10n.exportSectionConsents, data['consents']),
      (l10n.exportSectionFavourites, data['favourites']),
      (l10n.exportSectionDevices, data['trustedDevices']),
    ].where((block) => _hasContent(block.$2)).toList(growable: false);

    if (blocks.isEmpty) {
      return [
        _ErrorCard(
          message: l10n.exportEmpty,
          retryLabel: l10n.actionRetry,
          onRetry: () {},
          showRetry: false,
        ),
      ];
    }

    final widgets = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final (title, value) = blocks[i];
      widgets
        ..add(
          StaggerIn(
            index: 4 + i,
            onceId: 'export-$i',
            child: _DataSection(title: title, value: value),
          ),
        )
        ..add(const SizedBox(height: AGQSpacing.lg));
    }
    widgets.add(
      AgqButton.secondary(
        label: l10n.exportCopyAction,
        onTap: () async {
          await Clipboard.setData(
            ClipboardData(
              text: const JsonEncoder.withIndent('  ').convert(data),
            ),
          );
          if (!context.mounted) return;
          showPrivacyMessage(context, l10n.actionCopied);
        },
      ),
    );
    return widgets;
  }

  static bool _hasContent(Object? value) {
    if (value == null) return false;
    if (value is Iterable) return value.isNotEmpty;
    if (value is Map) return value.isNotEmpty;
    return true;
  }
}

/// One collection or document, rendered as label/value pairs.
class _DataSection extends StatelessWidget {
  const _DataSection({required this.title, required this.value});

  final String title;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(text: title, color: AGQColors.accentOn(AGQColors.surface2)),
          const SizedBox(height: AGQSpacing.md),
          ..._rows(value, 0),
        ],
      ),
    );
  }

  List<Widget> _rows(Object? value, int depth) {
    if (value is Map<String, Object?>) {
      return [
        for (final entry in value.entries)
          ..._entry(entry.key, entry.value, depth),
      ];
    }
    if (value is List) {
      return [
        for (var i = 0; i < value.length; i++)
          ..._entry('${i + 1}', value[i], depth),
      ];
    }
    return [_ValueLine(text: _format(value), depth: depth)];
  }

  List<Widget> _entry(String key, Object? value, int depth) {
    final timestamp = _timestamp(value);
    if (timestamp != null) {
      return [_KeyValue(label: key, value: timestamp, depth: depth)];
    }
    if (value is Map<String, Object?> || value is List) {
      return [
        _KeyValue(label: key, value: null, depth: depth),
        ..._rows(value, depth + 1),
      ];
    }
    return [_KeyValue(label: key, value: _format(value), depth: depth)];
  }

  /// Firestore timestamps cross the callable boundary as
  /// `{_seconds, _nanoseconds}` (docs/04 §7 shows this shape verbatim).
  /// Rendering that raw would be technically honest and humanly useless.
  static String? _timestamp(Object? value) {
    if (value is! Map) return null;
    final seconds = value['_seconds'];
    if (seconds is! num || !value.containsKey('_nanoseconds')) return null;
    final at = DateTime.fromMillisecondsSinceEpoch(
      (seconds * 1000).round(),
      isUtc: true,
    ).toLocal();
    final month = at.month.toString().padLeft(2, '0');
    final day = at.day.toString().padLeft(2, '0');
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '${at.year}-$month-$day $hour:$minute';
  }

  static String _format(Object? value) => value == null ? '—' : '$value';
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value, this.depth = 0});

  final String label;

  /// Null when the row is a heading for the nested rows beneath it.
  final String? value;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AGQSpacing.md * depth,
        bottom: AGQSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              // A stored field name, not app copy: shown exactly as it is
              // held, which is the point of an access request.
              AgqBidi.isolate(label),
              style: AGQTypography.caption.copyWith(
                color: AGQColors.fgTertiary,
              ),
            ),
          ),
          const SizedBox(width: AGQSpacing.md),
          Expanded(
            child: value == null
                ? const SizedBox.shrink()
                : Text(
                    AgqBidi.isolate(value!),
                    style: AGQTypography.bodySm.copyWith(color: AGQColors.fg),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ValueLine extends StatelessWidget {
  const _ValueLine({required this.text, this.depth = 0});

  final String text;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AGQSpacing.md * depth,
        bottom: AGQSpacing.sm,
      ),
      child: Text(
        AgqBidi.isolate(text),
        style: AGQTypography.bodySm.copyWith(color: AGQColors.fg),
      ),
    );
  }
}

/// The designed loading state: the section plates are already there, so the
/// screen has its shape before it has its content. No spinner, no pulse —
/// this app runs no ambient animation outside the pending status card.
class _LoadingSections extends StatelessWidget {
  const _LoadingSections();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Container(
            height: 96,
            decoration: BoxDecoration(
              color: AGQColors.surface1,
              borderRadius: BorderRadius.circular(AGQRadii.card),
              border: Border.all(color: AGQColors.hairline),
            ),
          ),
          const SizedBox(height: AGQSpacing.lg),
        ],
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    this.showRetry = true,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;
  final bool showRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScriptBody(text: message, latinStyle: AGQTypography.bodySm),
          if (showRetry) ...[
            const SizedBox(height: AGQSpacing.md),
            AgqButton.secondary(label: retryLabel, onTap: onRetry),
          ],
        ],
      ),
    );
  }
}
