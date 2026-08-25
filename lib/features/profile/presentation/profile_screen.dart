import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/agq_field.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/widgets/glass_sheet.dart';
import '../../../core/widgets/sanad_frame.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../gallery/data/gallery_photo_pipeline.dart';
import '../data/profile_repository.dart';

/// `PRF` — the member's own record (docs/02-SPECIFICATION.md §5.13).
///
/// Two things live here that live nowhere else in the app: what the committee
/// holds about this member, and the way out. **Sign out is on this screen
/// because there is no other door** — an app a member cannot leave is not a
/// respectful one, and on a shared or borrowed phone it is a real problem.
///
/// The split between editable and read-only is not a design choice, it is the
/// Security Rules made visible: `displayName`, `address` and `photoUrl` are
/// the member's, everything else belongs to the committee (docs/04 §3.1,
/// FR-230/234). Rows the member cannot change still SHOW, with one line
/// saying who to ask — hiding them would leave a member unable to check what
/// was recorded about them, which is the opposite of the DPDP posture the
/// rest of the app takes.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();

  bool _editing = false;
  bool _busy = false;

  /// Seeded once from the record, then left alone: re-seeding on every
  /// snapshot would wipe what the member is typing the moment their own
  /// write echoes back from the server.
  bool _seeded = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  void _seed(MemberProfile profile) {
    if (_seeded) return;
    _seeded = true;
    _name.text = profile.displayName ?? '';
    _address.text = profile.address ?? '';
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _message(AppLocalizations l10n, Object error) {
    if (error is! ProfileFailure) return l10n.profileErrUnknown;
    return switch (error.error) {
      ProfileError.offline => l10n.profileErrOffline,
      ProfileError.refused => l10n.profileErrRefused,
      ProfileError.tooLarge || ProfileError.unreadable => l10n.profileErrPhoto,
      ProfileError.unknown => l10n.profileErrUnknown,
    };
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .save(displayName: _name.text, address: _address.text);
      if (!mounted) return;
      setState(() => _editing = false);
      _say(l10n.profileSaved);
    } catch (e) {
      _say(_message(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    // The SYSTEM picker, same path the gallery uses — which is what keeps the
    // merged manifest free of any media permission (FR-325 / AC-ADG-2).
    final picked = await GalleryPhotoPipeline.pick();
    if (picked.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(profileRepositoryProvider).setPhoto(picked.first.path);
      if (!mounted) return;
      _say(l10n.profilePhotoUpdated);
    } catch (e) {
      _say(_message(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removePhoto() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(profileRepositoryProvider).removePhoto();
      if (!mounted) return;
      _say(l10n.profilePhotoRemoved);
    } catch (e) {
      _say(_message(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tier = ref.watch(authTierProvider);
    // Whether a session EXISTS is a different question from what tier it
    // resolves to, and only the first one may govern the way out.
    //
    // `authTierProvider` falls back to `unauthenticated` whenever the backend
    // cannot classify the member — which is correct for gating features and
    // catastrophic for gating sign-out: during the 2026-08-15 outage it would
    // have hidden the only exit from every member who still had a perfectly
    // good local session. `AuthSession.isSignedIn` is synchronous, offline-safe
    // and asks Firebase Auth's local state, so it answers even when nothing
    // else does. The watch on the stream is what makes this rebuild when the
    // session actually ends.
    ref.watch(authStateProvider);
    final signedIn = ref.watch(authSessionProvider).isSignedIn;
    final async = ref.watch(myProfileProvider);
    final profile = async.value;
    if (profile != null) _seed(profile);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        image: 'committee_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false,
          child: ListView(
            key: const PageStorageKey('profile'),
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
                onceId: 'profile-eyebrow',
                child: Eyebrow(
                  text: l10n.moreProfile,
                  color: AGQColors.accentOn(AGQColors.bg),
                ),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 1,
                onceId: 'profile-title',
                child: ScriptTitle(
                  text: l10n.profileTitle,
                  latinStyle: AGQTypography.h1,
                  align: TextAlign.start,
                ),
              ),
              const SizedBox(height: AGQSpacing.section),

              if (!signedIn)
                _Panel(
                  child: ScriptBody(
                    text: l10n.profileNotSignedIn,
                    color: AGQColors.fgSecondary,
                  ),
                )
              else ...[
                if (profile == null)
                  async.isLoading
                      ? const _CardSkeleton()
                      : _Panel(
                          child: ScriptBody(
                            text: l10n.profileUnavailable,
                            color: AGQColors.fgSecondary,
                          ),
                        )
                else ...[
                  StaggerIn(
                    index: 2,
                    onceId: 'profile-card',
                    child: _MemberCard(
                      profile: profile,
                      admin: tier.isAdmin,
                      busy: _busy,
                      onChangePhoto: _busy ? null : _pickPhoto,
                      onRemovePhoto: _busy || profile.photoUrl == null
                          ? null
                          : _removePhoto,
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.section),

                  StaggerIn(
                    index: 3,
                    onceId: 'profile-details',
                    child: Eyebrow(
                      text: l10n.profileSectionDetails,
                      color: AGQColors.fgTertiary,
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.md),

                  if (_editing)
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AgqField(
                            label: l10n.fieldFullName,
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            // The rule says str(displayName, 60); the form
                            // refuses before the server has to.
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(60),
                            ],
                            validator: (v) => (v ?? '').trim().length < 2
                                ? l10n.errRequired
                                : null,
                          ),
                          AgqField(
                            label: l10n.fieldAddress,
                            controller: _address,
                            minLines: 2,
                            maxLines: 4,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(300),
                            ],
                            textCapitalization: TextCapitalization.sentences,
                            validator: (v) => (v ?? '').trim().length < 5
                                ? l10n.errRequired
                                : null,
                          ),
                          AgqButton.primary(
                            label: l10n.profileSave,
                            onTap: _busy ? () {} : _save,
                          ),
                          const SizedBox(height: AGQSpacing.md),
                          _QuietAction(
                            label: l10n.actionClear,
                            onTap: () => setState(() {
                              _editing = false;
                              _name.text = profile.displayName ?? '';
                              _address.text = profile.address ?? '';
                            }),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _ReadRow(
                      icon: Icons.badge_outlined,
                      label: l10n.fieldFullName,
                      value: profile.displayName,
                    ),
                    _ReadRow(
                      icon: Icons.mail_outline,
                      label: l10n.fieldEmail,
                      value: profile.email,
                      // Technical run: an address is entered and read
                      // left-to-right in every one of the three languages.
                      ltr: true,
                      note: l10n.profileEmailLocked,
                    ),
                    _ReadRow(
                      icon: Icons.phone_outlined,
                      label: l10n.fieldPhone,
                      value: profile.phoneRaw ?? profile.phoneE164,
                      ltr: true,
                      note: l10n.profileFieldLocked,
                    ),
                    _ReadRow(
                      icon: Icons.home_outlined,
                      label: l10n.fieldAddress,
                      value: profile.address,
                    ),
                    _ReadRow(
                      icon: Icons.event_outlined,
                      label: l10n.fieldYearOfBirth,
                      value: profile.yearOfBirth?.toString(),
                      ltr: true,
                      note: l10n.profileFieldLocked,
                    ),
                    const SizedBox(height: AGQSpacing.md),
                    AgqButton.secondary(
                      label: l10n.profileEdit,
                      onTap: () => setState(() => _editing = true),
                    ),
                  ],
                ],
                const SizedBox(height: AGQSpacing.section),

                // The way out. Deliberately OUTSIDE the record-loaded branch:
                // a member whose profile document is slow, refused or absent
                // still has to be able to leave, and that was exactly the
                // dead end the navigation smoke test caught. Signing out is
                // routine, never dressed as a destructive action.
                StaggerIn(
                  index: 4,
                  onceId: 'profile-signout',
                  child: _SignOutRow(
                    onDone: () {
                      // Pop back to the shell; the auth listener takes the
                      // app the rest of the way to the welcome screen.
                      if (mounted) Navigator.of(context).maybePop();
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The identity plate: photograph, name, status, and when the application was
/// filed. The Sanad frame is the app's only ornament (docs/06), used here
/// because this card IS the member's standing in the Anjuman.
class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.profile,
    required this.admin,
    required this.busy,
    required this.onChangePhoto,
    required this.onRemovePhoto,
  });

  final MemberProfile profile;
  final bool admin;
  final bool busy;
  final VoidCallback? onChangePhoto;
  final VoidCallback? onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (statusText, statusFilled) = switch (profile.status) {
      'approved' => (l10n.profileStatusApproved, true),
      'rejected' => (l10n.profileStatusRejected, false),
      _ => (l10n.profileStatusPending, false),
    };

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        border: Border.all(color: AGQColors.hairline),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        border: const Border(top: BorderSide(color: AGQColors.hairlineStrong)),
      ),
      child: SanadFrame(
        emphasised: true,
        child: Padding(
          padding: AGQInsets.cardHero,
          child: Column(
            children: [
              _Avatar(profile: profile, busy: busy),
              const SizedBox(height: AGQSpacing.lg),
              ScriptTitle(
                text: profile.displayName ?? '',
                latinStyle: AGQTypography.h2,
                align: TextAlign.center,
              ),
              const SizedBox(height: AGQSpacing.md),
              _StatusChip(text: statusText, filled: statusFilled),
              if (admin) ...[
                const SizedBox(height: AGQSpacing.sm),
                Eyebrow(text: l10n.profileRoleAdmin, align: TextAlign.center),
              ],
              if (profile.createdAt != null) ...[
                const SizedBox(height: AGQSpacing.md),
                Text(
                  '${l10n.profileSince} ${_monthYear(profile.createdAt!)}',
                  textAlign: TextAlign.center,
                  style: AGQTypography.caption.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
              ],
              const SizedBox(height: AGQSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _QuietAction(
                    label: l10n.profilePhotoChange,
                    onTap: onChangePhoto,
                  ),
                  if (onRemovePhoto != null) ...[
                    const SizedBox(width: AGQSpacing.lg),
                    _QuietAction(
                      label: l10n.profilePhotoRemove,
                      onTap: onRemovePhoto,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Latin digits in every language (docs/03 — the app never renders
  /// Eastern-Arabic numerals), and the month named rather than numbered so
  /// there is no day/month ambiguity to resolve.
  static String _monthYear(DateTime d) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[d.month - 1]} ${d.year}';
  }
}

/// 88 dp, per the spec. A missing photograph draws initials on `surface4`
/// rather than a stock silhouette — a placeholder person on a member's own
/// profile reads as an error.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.profile, required this.busy});

  final MemberProfile profile;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final url = profile.photoUrl;
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipOval(
            child: Container(
              color: AGQColors.surface4,
              alignment: Alignment.center,
              child: url == null
                  ? Text(
                      profile.initials,
                      style: AGQTypography.h2.copyWith(
                        color: AGQColors.fgSecondary,
                      ),
                    )
                  : Image.network(
                      url,
                      fit: BoxFit.cover,
                      // A broken URL falls back to the initials rather than
                      // to Flutter's grey broken-image glyph.
                      errorBuilder: (_, _, _) => Text(
                        profile.initials,
                        style: AGQTypography.h2.copyWith(
                          color: AGQColors.fgSecondary,
                        ),
                      ),
                    ),
            ),
          ),
          if (busy)
            const ClipOval(
              child: ColoredBox(
                color: AGQColors.scrimModal,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AGQColors.silver,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.text, required this.filled});

  final String text;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.md,
        vertical: AGQSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: filled ? AGQColors.red500 : AGQColors.surface3,
        borderRadius: BorderRadius.circular(AGQRadii.chip),
        border: Border.all(
          color: filled ? AGQColors.red400 : AGQColors.hairlineStrong,
        ),
      ),
      child: Text(
        text,
        style: AGQTypography.micro.copyWith(
          color: filled ? AGQColors.fg : AGQColors.fgSecondary,
        ),
      ),
    );
  }
}

/// One held field. An empty value shows an em dash rather than collapsing:
/// "we hold nothing here" is information a member is entitled to see.
class _ReadRow extends StatelessWidget {
  const _ReadRow({
    required this.icon,
    required this.label,
    required this.value,
    this.ltr = false,
    this.note,
  });

  final IconData icon;
  final String label;
  final String? value;
  final bool ltr;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final shown = (value == null || value!.isEmpty) ? '—' : value!;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
      child: Container(
        padding: AGQInsets.card,
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AGQColors.fgTertiary),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AGQTypography.micro.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  if (ltr)
                    // Isolated, so an address or a number never reorders
                    // itself inside an Urdu paragraph (docs/03 bidi rules).
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        shown,
                        style: AGQTypography.body.copyWith(color: AGQColors.fg),
                      ),
                    )
                  else
                    ScriptBody(text: shown, compact: true),
                  if (note != null) ...[
                    const SizedBox(height: AGQSpacing.xs),
                    ScriptBody(
                      text: note!,
                      compact: true,
                      color: AGQColors.fgTertiary,
                      latinStyle: AGQTypography.caption,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A text-only action: used where a full button would shout. Disabled by
/// passing a null callback, which also drops it out of the tap tree.
class _QuietAction extends StatelessWidget {
  const _QuietAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final live = onTap != null;
    return PressableScale(
      semanticLabel: label,
      onTap: onTap ?? () {},
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: AGQSpacing.sm,
          horizontal: AGQSpacing.sm,
        ),
        child: Text(
          label,
          style: AGQTypography.bodySm.copyWith(
            color: live
                ? AGQColors.accentOn(AGQColors.bg)
                : AGQColors.fgQuaternary,
          ),
        ),
      ),
    );
  }
}

/// Sign out, behind one confirmation. Shared, because Settings offers the
/// same door and both must ask the same question.
///
/// The confirmation is not ceremony: on a phone handed round at a majlis, an
/// accidental sign-out costs somebody their password, and every member here
/// signed in once with a reset email that landed in Spam.
///
/// Returns true when the session actually ended.
Future<bool> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final go = await showGlassSheet<bool>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: AGQInsets.cardHero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScriptTitle(
              text: l10n.profileSignOutTitle,
              latinStyle: AGQTypography.h3,
              align: TextAlign.start,
            ),
            const SizedBox(height: AGQSpacing.md),
            ScriptBody(
              text: l10n.profileSignOutBody,
              color: AGQColors.fgSecondary,
            ),
            const SizedBox(height: AGQSpacing.xl),
            AgqButton.primary(
              label: l10n.profileSignOut,
              onTap: () => Navigator.of(sheet).pop(true),
            ),
            const SizedBox(height: AGQSpacing.md),
            AgqButton.secondary(
              label: l10n.profileStay,
              onTap: () => Navigator.of(sheet).pop(false),
            ),
          ],
        ),
      ),
    ),
  );
  if (go != true) return false;
  await ref.read(authRepositoryProvider).signOut();
  return true;
}

/// The row that opens it.
class _SignOutRow extends ConsumerWidget {
  const _SignOutRow({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PressableScale(
      semanticLabel: l10n.profileSignOut,
      onTap: () async {
        if (await confirmSignOut(context, ref)) onDone();
      },
      child: Container(
        padding: AGQInsets.card,
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          children: [
            const Icon(Icons.logout, size: 20, color: AGQColors.fgTertiary),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: ScriptBody(text: l10n.profileSignOut, compact: true),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AGQColors.fgTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: child,
    );
  }
}

/// The loading state keeps the card's height, so the screen does not jump
/// when the record arrives (docs/06 — skeletons pulse, never shimmer).
class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      decoration: BoxDecoration(
        color: AGQColors.surface1,
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        border: Border.all(color: AGQColors.hairline),
      ),
    );
  }
}
