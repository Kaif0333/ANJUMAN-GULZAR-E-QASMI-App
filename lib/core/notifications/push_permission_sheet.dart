/// `NPM` — RETIRED by ADR-0021 D5.
///
/// The custom pre-permission sheet ("a form before the form") is gone: the
/// client wants the conventional prompt, and the system dialog is now the
/// only one the app shows — once, from [PushHost], the first time a signed-in
/// member reaches the shell.
///
/// This file survives as a no-op so the two call sites in
/// `features/shell/presentation/app_shell.dart` (the Majalis tab and the
/// notification bell) keep compiling until the shell's owner removes them.
/// Nothing here shows anything, asks anything, or writes anything.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/ui.dart';

/// Kept for the shell's call sites only. Carries no behaviour.
enum PushMoment { majalis, decision, settings }

abstract final class PushPermissionSheet {
  /// Always false: nothing is shown. The one ask lives in [PushHost].
  static Future<bool> maybeShow(
    BuildContext context,
    WidgetRef ref, {
    required PushMoment moment,
  }) async => false;
}
