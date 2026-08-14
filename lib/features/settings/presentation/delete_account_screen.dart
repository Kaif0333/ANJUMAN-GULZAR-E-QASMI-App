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

/// `DEL` — account deletion (docs/02 §5.15, docs/12 §5).
///
/// Three things this screen owes the member, in this order: that it is
/// immediate and cannot be undone; exactly what is destroyed; and exactly
/// what survives and why. Only then the confirmation.
///
/// The confirmation is typing the signed-in email address. It is the one
/// string every member can reproduce on any keyboard in any of the three
/// languages — a translated confirmation word would need an Urdu keyboard,
/// and a hold-to-confirm cannot be typed at all.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _typed = TextEditingController();
  bool _deleting = false;
  bool _mismatch = false;

  @override
  void initState() {
    super.initState();
    _typed.addListener(() {
      if (_mismatch) setState(() => _mismatch = false);
    });
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  bool _matches(String? email) =>
      email != null &&
      _typed.text.trim().toLowerCase() == email.trim().toLowerCase();

  Future<void> _delete(String? email) async {
    final l10n = AppLocalizations.of(context);
    if (!_matches(email)) {
      setState(() => _mismatch = true);
      return;
    }
    // Captured before the pop: the messenger lives above the routes, but
    // looking it up from this element after it is deactivated throws.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _deleting = true);
    try {
      await ref.read(privacyRepositoryProvider).deleteAccount();
      if (!mounted) return;
      setState(() => _deleting = false);
      // The session is already signed out by the repository. Unwind to the
      // first route so nothing behind this screen can query as a member.
      Navigator.of(context).popUntil((route) => route.isFirst);
      showPrivacyMessageOn(messenger, l10n.deleteDone);
    } on PrivacyException catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showPrivacyMessage(
        context,
        privacyFailureMessage(l10n, error.failure, fallback: l10n.deleteFailed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final email = ref.read(privacyRepositoryProvider).currentEmail;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        opacity: 0.35,
        child: SafeArea(
          bottom: false,
          child: AbsorbPointer(
            absorbing: _deleting,
            child: ListView(
              key: const PageStorageKey('delete-account-list'),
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
                    text: l10n.deleteTitle,
                    latinStyle: AGQTypography.h1,
                    align: TextAlign.start,
                  ),
                ),
                const SizedBox(height: AGQSpacing.lg),
                StaggerIn(
                  index: 2,
                  child: ScriptBody(
                    text: l10n.deleteIntro,
                    latinStyle: AGQTypography.body.copyWith(height: 1.7),
                  ),
                ),
                const SizedBox(height: AGQSpacing.xl),
                StaggerIn(
                  index: 4,
                  child: _Plate(
                    title: l10n.deleteWhatGoesTitle,
                    body: l10n.deleteWhatGoesBody,
                  ),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 5,
                  child: _Plate(
                    title: l10n.deleteWhatStaysTitle,
                    body: l10n.deleteWhatStaysBody,
                  ),
                ),
                const SizedBox(height: AGQSpacing.section),
                if (email == null)
                  ScriptBody(
                    text: l10n.errSignedOut,
                    latinStyle: AGQTypography.bodySm,
                  )
                else ...[
                  StaggerIn(
                    index: 6,
                    child: ScriptBody(
                      // The address is a technical run inside translated
                      // copy — isolated so RTL cannot reorder it.
                      text: l10n.deleteConfirmPrompt(AgqBidi.isolate(email)),
                      latinStyle: AGQTypography.bodySm,
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.md),
                  Directionality(
                    // Email addresses are always LTR, in every locale.
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _typed,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: AGQTypography.body.copyWith(color: AGQColors.fg),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.fieldEmail,
                        labelStyle: AGQTypography.bodySm.copyWith(
                          color: AGQColors.fgTertiary,
                        ),
                        filled: true,
                        fillColor: AGQColors.surface2,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AGQRadii.chip),
                          borderSide: const BorderSide(
                            color: AGQColors.hairline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AGQRadii.chip),
                          borderSide: const BorderSide(color: AGQColors.red400),
                        ),
                      ),
                    ),
                  ),
                  if (_mismatch) ...[
                    const SizedBox(height: AGQSpacing.sm),
                    ScriptBody(
                      text: l10n.deleteConfirmMismatch,
                      latinStyle: AGQTypography.caption,
                      color: AGQColors.errorFg,
                    ),
                  ],
                  const SizedBox(height: AGQSpacing.xl),
                  if (_deleting)
                    const _DeletingBar()
                  else if (_matches(email))
                    AgqButton.primary(
                      label: l10n.deleteAction,
                      onTap: () => _delete(email),
                    )
                  else
                    _DisabledAction(label: l10n.deleteAction),
                  const SizedBox(height: AGQSpacing.md),
                  AgqButton.secondary(
                    label: l10n.deleteCancelAction,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Plate extends StatelessWidget {
  const _Plate({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(text: title, color: AGQColors.fgTertiary),
          const SizedBox(height: AGQSpacing.md),
          ScriptBody(
            text: body,
            latinStyle: AGQTypography.bodySm.copyWith(height: 1.65),
          ),
        ],
      ),
    );
  }
}

/// The action before the confirmation matches. Present and legible, so the
/// member can see what they are working towards — never hidden, never a
/// button that looks live and silently refuses.
class _DisabledAction extends StatelessWidget {
  const _DisabledAction({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: false,
      label: label,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 54),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AGQRadii.button),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Text(
          label,
          style: AGQTypography.h3.copyWith(color: AGQColors.fgTertiary),
        ),
      ),
    );
  }
}

class _DeletingBar extends StatelessWidget {
  const _DeletingBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 54),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.button),
        border: Border.all(color: AGQColors.hairlineStrong),
      ),
      child: const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AGQColors.fgTertiary,
        ),
      ),
    );
  }
}
