/// Installs the push lifecycle for the whole app, once.
///
/// Sits above the navigator, so it survives every route change and every tab
/// switch. It never navigates: a tap is validated into a [PushIntent] and
/// offered on [pendingPushIntentProvider], and whoever owns navigation acts on
/// it. That split is what lets a tap that arrived while the app was TERMINATED
/// be honoured — the intent exists before the shell does.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/ui.dart';
import '../auth/auth_state.dart';
import 'push_controller.dart';
import 'push_intent.dart';

class PushHost extends ConsumerStatefulWidget {
  const PushHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushHost> createState() => _PushHostState();
}

class _PushHostState extends ConsumerState<PushHost>
    with WidgetsBindingObserver {
  StreamSubscription<PushIntent>? _opened;
  bool _initialChecked = false;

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
    unawaited(_opened?.cancel());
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
    final service = ref.read(pushTokenServiceProvider);
    service.start();
    unawaited(service.syncNow());

    // Backgrounded taps.
    _opened ??= ref.read(pushRepositoryProvider).openedIntents.listen(_offer);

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

  @override
  Widget build(BuildContext context) {
    // A message arriving while the app is OPEN is deliberately not surfaced
    // here. The Function has already written the feed row, the Home bell reads
    // `hasUnreadNotificationsProvider` and lights its dot, and that is the
    // whole response. A banner that takes over the page somebody is reading
    // during a majlis is exactly the disrespect docs/14 §6.2 is written about.
    //
    // Re-sync the registry whenever the tier changes: a member who has just
    // been approved should not wait 24 hours for their first heartbeat.
    ref.listen(authTierProvider, (previous, next) {
      if (previous != next && next != AppAuthState.unauthenticated) {
        unawaited(ref.read(pushTokenServiceProvider).syncNow(force: true));
      }
    });
    return widget.child;
  }
}
