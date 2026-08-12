import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bumping this rebuilds the app from the root (the MaterialApp is keyed on
/// it), which re-enters the splash → onboarding decision. Used by the
/// dev-only demo panel's "replay onboarding"; production code never writes it.
final appRestartProvider = NotifierProvider<AppRestart, int>(AppRestart.new);

class AppRestart extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}
