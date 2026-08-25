/// Installs the push lifecycle for the whole app, once.
///
/// Sits above the navigator, so it survives every route change and every tab
/// switch. It never navigates: a tap is validated into a [PushIntent] and
/// offered on [pendingPushIntentProvider], and whoever owns navigation acts on
/// it. That split is what lets a tap that arrived while the app was TERMINATED
/// be honoured — the intent exists before the shell does.
///
/// Three further duties since ADR-0021 D5:
///
///  * **The one permission ask.** The first time a session becomes signed in
///    on this install, the SYSTEM dialog is shown — once, after the shell has
///    arrived, with no custom sheet in front of it. A refusal is remembered
///    and never re-asked; Settings shows the state from then on.
///  * **The foreground notice.** Neither platform draws a system notification
///    while the app is open, so a quiet in-app notice is drawn here instead —
///    the server's own title and body, tap to open, swipe up or wait to
///    dismiss. No sound, no haptic, no overshoot: a member reading during a
///    majlis is told, not interrupted.
///  * **The token heartbeat on every signed-in transition**, as before.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../theme/agq_tokens.dart';
import '../../theme/tokens/colors.dart';
import '../../theme/tokens/curves.dart';
import '../../theme/tokens/durations.dart';
import '../../theme/tokens/radii.dart';
import '../../theme/tokens/spacing.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';
import '../auth/auth_state.dart';
import '../motion/pressable_scale.dart';
import '../widgets/eyebrow.dart';
import 'push_controller.dart';
import 'local_notifier.dart';
import 'push_intent.dart';
import 'push_repository.dart';

/// How long a foreground notice stays before it withdraws on its own. The
/// ambient token is the one long duration the system defines; a notice that
/// outstays it has become a banner, which is exactly what this is not.
const Duration kForegroundNoticeDwell = AGQDur.ambient;

/// The pause between a session becoming signed in and the permission ask —
/// one route transition, so the shell is on screen and settled before the
/// system dialog rises over it rather than over the sign-in form it just
/// left. The conventional "you arrived, then the app asked" order.
const Duration kFirstEntryAskSettle = AGQDur.page;

/// Bumped by the shell's initState each time a member lands in it. The
/// value is a counter rather than a bool so a second arrival in one process
/// (sign out, sign in again) is observable.
class ShellArrival extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final shellArrivalProvider = NotifierProvider<ShellArrival, int>(
  ShellArrival.new,
);

class PushHost extends ConsumerStatefulWidget {
  const PushHost({super.key, required this.child, this.onPermissionGranted});

  final Widget child;

  /// Called once, right after the member grants the OS permission on first
  /// entry (ADR-0021 D5). The composition root records the
  /// `push_notifications` consent here — the OS dialog IS the affirmative
  /// act DPDP asks for, and the registration form no longer asks it.
  final Future<void> Function()? onPermissionGranted;

  @override
  ConsumerState<PushHost> createState() => _PushHostState();
}

class _PushHostState extends ConsumerState<PushHost>
    with WidgetsBindingObserver {
  StreamSubscription<PushIntent>? _opened;
  StreamSubscription<PushNotice>? _foreground;
  bool _initialChecked = false;

  PushNotice? _notice;
  Timer? _noticeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After the first frame: `bootstrap` may still have Firebase in flight,
    // and a plugin channel call before the binding has settled is the classic
    // source of a black first frame on low-end Android.
    WidgetsBinding.instance.addPostFrameCallback((_) => _install());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    unawaited(_opened?.cancel());
    unawaited(_foreground?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the system settings screen is the one moment the
    // platform answer can change without us asking, so re-read it.
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(pushPermissionProvider.notifier).refresh());
      unawaited(ref.read(pushTokenServiceProvider).syncNow());
    }
  }

  void _install() {
    if (!mounted) return;
    final service = ref.read(pushTokenServiceProvider);
    service.start();
    unawaited(service.syncNow());

    final repo = ref.read(pushRepositoryProvider);
    // Backgrounded taps.
    _opened ??= repo.openedIntents.listen(_offer);
    // Messages while the app is open.
    _foreground ??= repo.foregroundNotices.listen(_show);
    unawaited(_local.init(onTap: _offer));

    unawaited(_checkInitial());
  }

  /// A tap that COLD-STARTED the app. Read exactly once — `getInitialMessage`
  /// keeps returning the same message, and re-reading it on a hot reload or a
  /// provider rebuild would re-navigate a member who has moved on.
  Future<void> _checkInitial() async {
    if (_initialChecked) return;
    _initialChecked = true;
    final intent = await ref.read(pushRepositoryProvider).initialIntent();
    if (intent != null) _offer(intent);
  }

  void _offer(PushIntent intent) {
    if (!mounted) return;
    ref.read(pendingPushIntentProvider.notifier).offer(intent);
  }

  // ── the foreground notice ─────────────────────────────────────────────────

  final LocalNotifier _local = LocalNotifier();

  void _show(PushNotice notice) {
    if (!mounted) return;
    // The system banner, in the server's channel — the app is open, so FCM
    // would otherwise show nothing on the phone at all.
    unawaited(_local.show(notice));
    _noticeTimer?.cancel();
    setState(() => _notice = notice);
    _noticeTimer = Timer(kForegroundNoticeDwell, _dismiss);
  }

  void _dismiss() {
    _noticeTimer?.cancel();
    _noticeTimer = null;
    if (!mounted || _notice == null) return;
    setState(() => _notice = null);
  }

  void _open() {
    final notice = _notice;
    if (notice == null) return;
    _dismiss();
    _offer(notice.intent);
  }

  // ── the one permission ask ────────────────────────────────────────────────

  /// ADR-0021 D5. Runs on the transition INTO a signed-in tier — a member who
  /// just registered or signed in, or a returning session resolving on a cold
  /// start — and spends the single automatic ask if it is still unspent.
  Future<void> _askOnFirstEntry() async {
    final controller = ref.read(pushPermissionProvider.notifier);
    if (!controller.firstEntryAskPending) return;
    await Future<void>.delayed(kFirstEntryAskSettle);
    if (!mounted) return;
    // The session may have ended during the pause (a rejected account whose
    // token was revoked as it signed in). No session, no ask — the flag is
    // still unspent, so the next genuine entry gets it.
    if (ref.read(authTierProvider) == AppAuthState.unauthenticated) return;
    final result = await controller.askOnceAtFirstEntry();
    if (result == PushPermission.granted ||
        result == PushPermission.provisional) {
      try {
        await widget.onPermissionGranted?.call();
      } catch (_) {
        // The consent record is reconciled from Settings if this write is
        // lost; the permission itself is already granted.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authTierProvider, (previous, next) {
      if (previous == next || next == AppAuthState.unauthenticated) return;
      // Re-sync the registry whenever the tier changes: a member who has just
      // been approved should not wait 24 hours for their first heartbeat.
      unawaited(ref.read(pushTokenServiceProvider).syncNow(force: true));
    });
    // The one ask (ADR-0021 D5) is keyed to ARRIVING IN THE SHELL, which the
    // shell announces from its initState — not to the tier flipping. The
    // tier flips while the registration form is still on screen (the
    // account exists before the application is filed) and on a cold start
    // before the gate has decided where the member belongs; either would
    // spend the once-per-install ask over the wrong screen.
    ref.listen(shellArrivalProvider, (previous, next) {
      if (next == previous) return;
      if (ref.read(authTierProvider) == AppAuthState.unauthenticated) return;
      unawaited(_askOnFirstEntry());
    });

    final notice = _notice;
    return Stack(
      children: [
        widget.child,
        // Above the navigator, below nothing: a notice is visible over every
        // route and every sheet, and withdraws on its own.
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: _NoticeSlot(
            notice: notice,
            onOpen: _open,
            onDismiss: _dismiss,
          ),
        ),
      ],
    );
  }
}

/// Animates the notice in and out. The slot is always in the tree so the
/// withdrawal can play; when there is no notice it lays out to nothing and
/// is transparent to hit-testing.
class _NoticeSlot extends StatefulWidget {
  const _NoticeSlot({
    required this.notice,
    required this.onOpen,
    required this.onDismiss,
  });

  final PushNotice? notice;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  State<_NoticeSlot> createState() => _NoticeSlotState();
}

class _NoticeSlotState extends State<_NoticeSlot> {
  /// The last notice shown, kept through the exit animation so the card does
  /// not blank before it has finished withdrawing.
  PushNotice? _shown;

  @override
  void didUpdateWidget(covariant _NoticeSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.notice != null) _shown = widget.notice;
  }

  @override
  void initState() {
    super.initState();
    _shown = widget.notice;
  }

  /// A swipe. The `Dismissible` has already taken its child off screen and
  /// must leave the tree in the same frame, so the card is dropped at once
  /// rather than held through the withdrawal animation.
  void _swiped() {
    setState(() => _shown = null);
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.notice != null;
    final shown = _shown;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, -1),
        duration: visible ? AGQDur.sheetIn : AGQDur.sheetOut,
        curve: visible ? AGQCurve.arrive : AGQCurve.depart,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: visible ? AGQDur.standard : AGQDur.sheetOut,
          curve: AGQCurve.standard,
          onEnd: () {
            if (!visible && mounted) setState(() => _shown = null);
          },
          child: shown == null
              ? const SizedBox.shrink()
              : _NoticeCard(
                  notice: shown,
                  onOpen: widget.onOpen,
                  onSwiped: _swiped,
                ),
        ),
      ),
    );
  }
}

/// The notice itself: a raised surface under the status bar, the category
/// glyph, the title and (when there is one) the body. Tap opens; swipe up
/// dismisses. Surface, hairline, radius and type are all tokens — this is a
/// card, not an alert.
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.notice,
    required this.onOpen,
    required this.onSwiped,
  });

  final PushNotice notice;
  final VoidCallback onOpen;
  final VoidCallback onSwiped;

  static IconData _glyph(PushType type) => switch (type) {
    PushType.event => Icons.event_note_outlined,
    PushType.announcement => Icons.campaign_outlined,
    PushType.application => Icons.how_to_reg_outlined,
    PushType.system => Icons.info_outline,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = notice.body;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AGQSpacing.gutter,
          AGQSpacing.sm,
          AGQSpacing.gutter,
          0,
        ),
        child: Dismissible(
          key: ValueKey(notice),
          direction: DismissDirection.up,
          onDismissed: (_) => onSwiped(),
          child: Semantics(
            container: true,
            liveRegion: true,
            label: '${l10n.pushNoticeSemantics} · ${notice.title}',
            hint: l10n.pushNoticeOpenHint,
            child: PressableScale(
              onTap: onOpen,
              child: Container(
                padding: AGQInsets.cardCompact,
                decoration: BoxDecoration(
                  color: AGQColors.surface4,
                  borderRadius: BorderRadius.circular(AGQRadii.card),
                  border: Border.all(color: AGQColors.hairlineStrong),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _glyph(notice.intent.type),
                      size: 22,
                      color: AGQColors.red400,
                    ),
                    const SizedBox(width: AGQSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ScriptBody(
                            text: notice.title,
                            latinStyle: AGQTypography.body,
                            color: AGQColors.fg,
                            align: TextAlign.start,
                          ),
                          if (body != null) ...[
                            const SizedBox(height: AGQSpacing.xxs),
                            _NoticeBody(text: body),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The body, bounded to two lines. Latin text ellipsises; Arabic script is
/// set in Naskh (the compact face — Nastaliq in a bounded box is the one
/// layout the design system forbids) and fades rather than being cut with an
/// invented mark. The full text is one tap away either way.
class _NoticeBody extends StatelessWidget {
  const _NoticeBody({required this.text});

  final String text;

  static const _maxLines = 2;

  @override
  Widget build(BuildContext context) {
    if (isArabicScript(text)) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          maxLines: _maxLines,
          overflow: TextOverflow.fade,
          textAlign: TextAlign.start,
          style: AGQTokens.of(
            context,
          ).typography.urLabel.copyWith(color: AGQColors.fgTertiary),
        ),
      );
    }
    return Text(
      text,
      maxLines: _maxLines,
      overflow: TextOverflow.fade,
      textAlign: TextAlign.start,
      style: AGQTypography.caption.copyWith(color: AGQColors.fgTertiary),
    );
  }
}
