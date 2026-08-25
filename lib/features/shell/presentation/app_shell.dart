import 'dart:async' show unawaited;
import 'dart:ui' show FragmentShader;

import 'package:animations/animations.dart'
    show FadeThroughTransition, PageTransitionSwitcher;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_restart.dart';
import '../../../core/auth/auth_state.dart';
import '../../../core/brand/brand_wordmark.dart';
import '../../../core/env/flavor.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../core/notifications/push_host.dart';
import '../../../core/prefs/prefs.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/notifications/push_controller.dart';
import '../../../core/notifications/push_intent.dart';
import '../../../core/notifications/push_permission_sheet.dart';
import '../../../core/shaders/shader_cache.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/atmosphere.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/locked_feature_sheet.dart';
import '../../../core/widgets/sanad_frame.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../../core/widgets/backdrops.dart';
import '../../about/presentation/about_screen.dart';
import '../../admin/presentation/admin_portal_screen.dart';
import '../../admin/data/admin_repository.dart';
import '../../admin/presentation/announcements_editor_screen.dart';
import '../../admin/presentation/applications_queue_screen.dart';
import '../../admin/presentation/committee_editor_screen.dart';
import '../../admin/presentation/gallery_editor_screen.dart';
import '../../admin/presentation/majalis_editor_screen.dart';
import '../../videos/presentation/videos_editor_screen.dart';
import '../../committee/presentation/committee_screen.dart';
import '../../donation/presentation/donation_screen.dart';
import '../../gallery/presentation/gallery_screen.dart';
import '../../majalis/data/majalis_repository.dart';
import '../../majalis/domain/majlis.dart';
import '../../majalis/presentation/majalis_screen.dart';
import '../../majalis/presentation/majlis_detail_screen.dart';
import '../../notifications/data/notifications_repository.dart';
import '../../nohas/presentation/noha_library_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../settings/presentation/language_sheet.dart';
import '../../videos/presentation/videos_screen.dart';
import 'approval_ceremony.dart';

/// The tiered app shell — ADR-0001 made real.
///
/// Five destinations: Home · Majalis · Nohas · Gallery · More. Nohas and
/// Gallery earn permanent slots because they are the two things every member
/// can ALWAYS use. Locked destinations stay VISIBLE with a quiet lock glyph —
/// tapping one opens the respectful locked-feature sheet, never an error,
/// never a dead end (spec §2b).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void initState() {
    super.initState();
    // Tell PushHost the member has ARRIVED (ADR-0021 D5) — after this frame,
    // so the ask is never issued during the shell's own first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(shellArrivalProvider.notifier).bump();
    });
  }

  final _bucket = PageStorageBucket();
  int _index = 0;
  bool _ceremony = false;

  static const _gated = {1}; // Majalis; More rows gate individually.

  void _onDestination(int i) {
    final approved = ref.read(authTierProvider).isApproved;
    if (!approved && _gated.contains(i)) {
      _showLockedSheet();
      return; // the selection does not move
    }
    setState(() => _index = i);

    // FR-041 — the notification permission is asked at a moment of VALUE and
    // never at first launch. Opening Majalis is that moment: the member is
    // looking at the programme a notification would be about. Android 13+
    // shows the runtime dialog exactly once for the life of the install, so
    // where it is spent matters more than almost anything else here.
    if (i == 1) {
      unawaited(
        PushPermissionSheet.maybeShow(context, ref, moment: PushMoment.majalis),
      );
    }
  }

  /// A validated notification tap. The shell is the only place that knows both
  /// the tier and the navigator, so it owns every routing decision (FR-240).
  ///
  /// A gated target for a member who is not approved lands on Home and opens
  /// the locked sheet (FR-044) — never an error, never a dead end.
  void _actOnPushIntent(PushIntent intent) {
    ref.read(pendingPushIntentProvider.notifier).consume();
    final approved = ref.read(authTierProvider).isApproved;

    switch (intent.type) {
      case PushType.event:
        if (!approved) {
          setState(() => _index = 0);
          _showLockedSheet();
          return;
        }
        final id = intent.refId;
        if (id != null) _openMajlisFromNotification(context, id);
      case PushType.announcement:
        // Announcements surface on Home. There is no standalone announcement
        // route in Phase 1, and inventing one for a tap target would be a
        // screen nothing else in the app can reach.
        if (!approved) {
          setState(() => _index = 0);
          _showLockedSheet();
          return;
        }
        setState(() => _index = 0);
      case PushType.application:
        // The status card. Reachable by every tier, which is the point.
        setState(() => _index = 0);
      case PushType.system:
        // A feed-only message with no destination of its own — the feed is
        // where it can actually be read.
        setState(() => _index = 0);
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                NotificationsScreen(onOpenMajlis: _openMajlisFromNotification),
          ),
        );
    }
  }

  /// The one door every gated tap goes through — nav pills, More rows, Home
  /// quick rows, and a notification whose target this member cannot open yet.
  void _showLockedSheet() => showLockedFeatureSheet(context);

  /// FR-240 — a notification pointing at a majlis. Approved members get the
  /// detail screen; everyone else gets the locked sheet, never an error and
  /// never a blank push.
  void _openMajlisFromNotification(BuildContext origin, String majlisId) {
    if (!ref.read(authTierProvider).isApproved) {
      showLockedFeatureSheet(origin);
      return;
    }
    Navigator.of(origin).push(
      MaterialPageRoute<void>(
        builder: (_) => MajlisDetailScreen(majlisId: majlisId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final approved = ref.watch(authTierProvider).isApproved;

    // The approval moment: pending -> approved plays the silver wipe ONCE.
    ref.listen(authTierProvider, (prev, next) {
      if (prev != null && !prev.isApproved && next.isApproved && !_ceremony) {
        setState(() => _ceremony = true);
      }
    });

    // A notification tap. `PushHost` validates the payload and parks the
    // intent; the shell is what can actually navigate. Parking it rather than
    // calling straight through is what makes a tap from a TERMINATED app work
    // — the intent exists before this widget does, so it is read here as well
    // as listened for.
    ref.listen(pendingPushIntentProvider, (_, next) {
      if (next != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _actOnPushIntent(next);
        });
      }
    });
    final parked = ref.read(pendingPushIntentProvider);
    if (parked != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(pendingPushIntentProvider) != null) {
          _actOnPushIntent(parked);
        }
      });
    }

    final pages = [
      const _HomeTab(),
      const MajalisScreen(),
      const NohaLibraryScreen(),
      const GalleryScreen(),
      const _MoreTab(),
    ];

    NavigationDestination dest(
      IconData icon,
      IconData active,
      String label, {
      bool locked = false,
    }) {
      return NavigationDestination(
        icon: locked
            ? Badge(
                backgroundColor: AGQColors.transparent,
                label: const Icon(
                  Icons.lock,
                  size: 10,
                  color:
                      AGQColors.fgTertiary, // state carrier — must be legible
                ),
                child: Icon(icon),
              )
            : Icon(icon),
        selectedIcon: Icon(active),
        label: label,
      );
    }

    final scaffold = Scaffold(
      extendBody: true, // content breathes beneath the floating nav
      // Fade-through between destinations (07 §5 interaction map). The
      // switcher rebuilds the incoming tab, which also replays its entrance
      // choreography — arriving somewhere should feel like arriving.
      body: Atmosphere(
        dim: true,
        child: PageTransitionSwitcher(
          duration: AGQDur.standard,
          transitionBuilder: (child, primary, secondary) =>
              FadeThroughTransition(
                animation: primary,
                secondaryAnimation: secondary,
                fillColor: AGQColors.transparent,
                child: child,
              ),
          // PageStorageKey preserves each tab's scroll offset across the
          // fade-through rebuild; StaggerIn onceIds stop entrance replays.
          child: KeyedSubtree(
            key: ValueKey(_index),
            child: PageStorage(bucket: _bucket, child: pages[_index]),
          ),
        ),
      ),
      bottomNavigationBar: _FloatingNav(
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AGQColors.transparent,
            height: 64,
            indicatorColor: AGQColors.redA18,
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                color: states.contains(WidgetState.selected)
                    ? AGQColors.red400
                    : AGQColors.fgTertiary,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => AGQTypography.micro.copyWith(
                color: states.contains(WidgetState.selected)
                    ? AGQColors.fg
                    : AGQColors.fgTertiary,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _onDestination,
            destinations: [
              dest(Icons.home_outlined, Icons.home, l10n.navHome),
              dest(
                Icons.event_note_outlined,
                Icons.event_note,
                l10n.navMajalis,
                locked: !approved,
              ),
              dest(Icons.menu_book_outlined, Icons.menu_book, l10n.navNohas),
              dest(
                Icons.photo_library_outlined,
                Icons.photo_library,
                l10n.navGallery,
              ),
              dest(Icons.more_horiz, Icons.more_horiz, l10n.navMore),
            ],
          ),
        ),
      ),
    );

    if (!_ceremony) return scaffold;
    return Stack(
      children: [
        scaffold,
        ApprovalCeremony(onDone: () => setState(() => _ceremony = false)),
      ],
    );
  }
}

/// The nav as a floating jewel: a pill lifted off the bottom edge, hairline
/// ring, lit top edge — elevation by light (06 §2), not by shadow.
class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      // Symmetric — direction-agnostic, so plain EdgeInsets is correct here
      // (SafeArea.minimum takes EdgeInsets).
      minimum: const EdgeInsets.only(
        left: AGQSpacing.md,
        right: AGQSpacing.md,
        bottom: AGQSpacing.md,
      ),
      // Liquid glass: the ONE full-width live blur a screen carries, so
      // the content is seen through the bar as it scrolls beneath
      // (`extendBody: true`). Tier-gated inside the material — real blur
      // on tier A, tint and rim on B, the flat scrim on C and under reduce
      // motion. The lit top edge and the hairline ring ARE the glass rim;
      // the plate is never tinted red — the selected tab carries the
      // accent alone. The inner clip keeps the destinations' ink inside
      // the pill on the flat tier, where the material draws no clip.
      child: GlassSurface(
        radius: AGQRadii.sheet,
        sigma: 14,
        tint: 0.06,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AGQRadii.sheet),
          child: child,
        ),
      ),
    );
  }
}

/// Home for the pending tier: the application status card — the screen that
/// decides whether this app succeeds (spec §2b). No spinner, no percentage,
/// no fake ETA. The ember behind it is the product's ONE infinite animation.
class _HomeTab extends ConsumerWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.watch(authTierProvider);
    final approved = auth.isApproved;
    return SceneBand(
      kind: BackdropKind.flags,
      image: 'home_band.jpg',
      opacity: 0.5,
      // The shrine, filling everything below the countdown down to the
      // navigation bar — the client asked for it to run the full height
      // rather than sit in a panel behind the event cards.
      //
      // Bottom-anchored and sized from the viewport rather than from the
      // content, so it reaches the bar whether the programme holds five
      // majalis or none. Its own top edge fades out, so it meets the
      // countdown plate without a seam. The exposure lift is baked into the
      // asset; at this size a per-frame ColorFiltered layer would be paid on
      // every scroll frame on a ₹8,000 phone.
      child: SceneBand(
        kind: BackdropKind.skyline,
        image: 'home_events_bg.jpg',
        bottom: true,
        height: MediaQuery.sizeOf(context).height * 0.62,
        opacity: 0.85,
        child: SafeArea(
          bottom: false,
          child: ListView(
            // Home is the tab members return to most; without this its scroll
            // offset resets on every tab switch (the other four keep theirs).
            key: const PageStorageKey('home-list'),
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                bottom:
                    MediaQuery.paddingOf(context).bottom +
                    AGQSpacing.bottomClearance,
              ),
            ),
            children: [
              const SizedBox(height: AGQSpacing.xl),
              // The masthead (ADR-0021 D8): the wordmark as a lockup with the
              // two action plates at the far end — reachable without a trip
              // through More. "Gulzar E Qasimi" in the brand's own face and
              // silver; the word Anjuman is dropped here and nowhere else.
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(
                    child: StaggerIn(
                      onceId: 'home-wordmark',
                      child: BrandWordmark.short(),
                    ),
                  ),
                  const SizedBox(width: AGQSpacing.md),
                  StaggerIn(
                    index: 1,
                    onceId: 'home-actions',
                    child: const _HomeActions(),
                  ),
                ],
              ),
              const SizedBox(height: AGQSpacing.lg),
              // The greeting, then the member's own name beneath it (D7) —
              // the organisation's Urdu line is gone from here: the logo and
              // the masthead already say who we are; this line says who the
              // member is.
              StaggerIn(
                index: 1,
                onceId: 'home-greeting',
                child: _Greeting(text: l10n.greeting),
              ),
              const SizedBox(height: AGQSpacing.xs),
              const StaggerIn(
                index: 2,
                onceId: 'home-signature',
                child: _GreetingName(),
              ),
              const SizedBox(height: AGQSpacing.section),
              // ADMIN QUICK ACTIONS, above everything else on Home.
              //
              // The committee adds a majlis on the day it is announced, often
              // minutes before it matters, sometimes standing in a hall. Making
              // that four taps deep through More → Admin portal → Content →
              // Majalis is the wrong shape for the one job that is always
              // urgent. Renders only for admins, and like every other admin
              // affordance it is presentation: the rules and the callables are
              // the boundary (docs/05 §2 rule 3).
              if (auth.isAdmin) ...[
                StaggerIn(
                  index: 3,
                  onceId: 'home-admin-actions',
                  child: const _AdminQuickActions(),
                ),
                const SizedBox(height: AGQSpacing.section),
              ],
              StaggerIn(
                index: 4,
                rise: 24,
                duration: AGQDur.emphasised,
                onceId: 'home-status',
                child: approved
                    ? const _NextMajlisCard()
                    : _EmberStatusCard(rejected: auth == AppAuthState.rejected),
              ),
              if (!approved) ...[
                const SizedBox(height: AGQSpacing.section),
                StaggerIn(
                  index: 6,
                  onceId: 'home-banner',
                  child: const _BannerCard(),
                ),
              ],
              // Blocks 3-6 of the approved composition and blocks 3-5 of the
              // pending one are the SAME two blocks: what is open to you now,
              // and the two things members reach for between majalis. They
              // render for every tier and each row carries its own gate, so a
              // member always sees what membership brings (FR-260) and an
              // approved member is never sent through More for a donation QR.
              const SizedBox(height: AGQSpacing.section),
              StaggerIn(
                index: 7,
                onceId: 'home-resources-title',
                child: Text(
                  l10n.freeResources,
                  style: AGQTypography.h2.copyWith(color: AGQColors.fg),
                ),
              ),
              const SizedBox(height: AGQSpacing.lg),
              StaggerIn(
                index: 8,
                onceId: 'home-tiles',
                child: const _ResourceTiles(),
              ),
              const SizedBox(height: AGQSpacing.section),
              StaggerIn(
                index: 9,
                onceId: 'home-quick',
                child: const _QuickRows(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Assalamu Alaikum", large. Display type for Latin; for the Urdu locale
/// the greeting arrives in Arabic script and goes to Nastaliq at a matching
/// size — never Inter with display tracking, which severs the joins.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    if (isArabicScript(text)) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          textAlign: TextAlign.start,
          style: AGQTokens.of(
            context,
          ).typography.urTitle.copyWith(fontSize: 30, color: AGQColors.fg),
        ),
      );
    }
    return Text(
      text,
      style: AGQTypography.display.copyWith(color: AGQColors.fg),
    );
  }
}

/// The member's own name under the greeting (ADR-0021 D7), from
/// `users/{uid}` — and NOTHING while it is not yet known: no placeholder, no
/// "Member". The slot keeps a fixed minimum height either way so the list
/// does not jump when the record arrives; the name itself is never
/// height-constrained, so an Urdu name keeps its Nastaliq descenders.
class _GreetingName extends ConsumerWidget {
  const _GreetingName();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(myProfileProvider).value?.displayName?.trim();
    final urTitle = AGQTokens.of(context).typography.urTitle;
    // Metric-driven: the taller of the two scripts' single-line boxes.
    final latinLine = AGQTypography.h2.fontSize! * AGQTypography.h2.height!;
    final urduLine = urTitle.fontSize! * urTitle.height!;
    final slot = latinLine > urduLine ? latinLine : urduLine;

    return AnimatedSwitcher(
      duration: MotionScope.of(context).fade(AGQDur.standard),
      switchInCurve: AGQCurve.standard,
      switchOutCurve: AGQCurve.standard,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.topStart,
        children: [...previous, ?current],
      ),
      child: name == null || name.isEmpty
          ? SizedBox(key: const ValueKey('unknown'), height: slot)
          : ConstrainedBox(
              key: ValueKey(name),
              constraints: BoxConstraints(minHeight: slot),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ScriptTitle(
                  text: name,
                  align: TextAlign.start,
                  color: AGQColors.fgSecondary,
                ),
              ),
            ),
    );
  }
}

/// The mockup's banner: a cinematic plate carrying the monogram and the
/// Urdu name — the app's own artwork until the committee's banner images
/// arrive (which drop into the same frame).
class _BannerCard extends StatelessWidget {
  const _BannerCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      height: 148,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        border: Border.all(color: AGQColors.hairline),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        border: const Border(top: BorderSide(color: AGQColors.hairlineStrong)),
      ),
      child: Backdrop(
        kind: BackdropKind.flags,
        image: 'home_banner.jpg',
        // ADR-0021 D6: Urdu script only for a member who chose Urdu. The
        // Latin wordmark carries the same frame for everyone else.
        child: Center(
          child: contentLanguageOf(context) == AppLanguage.ur
              ? Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    l10n.brandNameUrdu,
                    style: AGQTokens.of(context).typography.urTitle.copyWith(
                      color: AGQColors.fg,
                      fontSize: 26,
                    ),
                  ),
                )
              : const BrandWordmark.full(align: TextAlign.center),
        ),
      ),
    );
  }
}

/// The mockup's Free Resources tiles: Library · Videos · Gallery.
class _ResourceTiles extends StatelessWidget {
  const _ResourceTiles();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shell = context.findAncestorStateOfType<_AppShellState>()!;
    Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: PressableScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          decoration: BoxDecoration(
            color: AGQColors.surface2,
            borderRadius: BorderRadius.circular(AGQRadii.card),
            border: Border.all(color: AGQColors.hairline),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 26, color: AGQColors.red300),
              const SizedBox(height: AGQSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AGQTypography.micro.copyWith(color: AGQColors.fg),
              ),
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        tile(
          Icons.menu_book_outlined,
          l10n.navNohas,
          () => shell._onDestination(2),
        ),
        const SizedBox(width: AGQSpacing.md),
        tile(
          Icons.play_circle_outline,
          l10n.moreVideos,
          () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const VideosScreen())),
        ),
        const SizedBox(width: AGQSpacing.md),
        tile(
          Icons.photo_library_outlined,
          l10n.navGallery,
          () => shell._onDestination(3),
        ),
      ],
    );
  }
}

/// The two quick actions on Home: notifications and donation, as a pair of
/// hairline-ringed glyph plates at the header's far end.
///
/// They are the two things a member reaches for between majalis, so they do
/// not live three taps deep in More. Donation obeys the same gate it has
/// everywhere else — a pending member gets the locked sheet, not a wall.
class _HomeActions extends ConsumerWidget {
  const _HomeActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locked = !ref.watch(authTierProvider).isApproved;
    // FR-243 — a single dot on the Home bell is the ONLY unread indicator in
    // the product. No count, anywhere.
    final unread = ref.watch(hasUnreadNotificationsProvider).value ?? false;

    // Glass plates over the shrine imagery — the one place on Home where a
    // blur has a photograph to work with. The material carries the press
    // response and the 48 dp floor; the dot stays the product's only unread
    // indicator (FR-243).
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassGlyph(
          icon: Icons.notifications_none,
          semanticLabel: l10n.notificationsTitle,
          badge: unread,
          onTap: () {
            final shell = context.findAncestorStateOfType<_AppShellState>()!;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NotificationsScreen(
                  // The shell is the only place that knows both the tier and
                  // the navigator, so it owns the routing decision (FR-240).
                  onOpenMajlis: shell._openMajlisFromNotification,
                ),
              ),
            );
            // FR-041, the second moment of value — and the one that matters
            // most to a member still waiting. A pending member cannot open
            // Majalis, so without this they would never be asked, and the one
            // notification they are actually waiting for — the committee
            // decision — could never reach their phone. Opening their own
            // notification history is exactly when the offer makes sense.
            unawaited(
              PushPermissionSheet.maybeShow(
                context,
                ref,
                moment: PushMoment.decision,
              ),
            );
          },
        ),
        const SizedBox(width: AGQSpacing.sm),
        GlassGlyph(
          icon: Icons.volunteer_activism_outlined,
          semanticLabel: l10n.moreDonation,
          // The lock reads in the glyph, not the plate: a dimmed icon on the
          // same glass, never a greyed-out disc.
          iconColor: locked ? AGQColors.fgTertiary : AGQColors.fg,
          onTap: () => locked
              ? context
                    .findAncestorStateOfType<_AppShellState>()!
                    ._showLockedSheet()
              : Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DonationScreen(),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Committee contact and donation quick rows (mockup home, blocks 4-5).
class _QuickRows extends ConsumerWidget {
  const _QuickRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locked = !ref.watch(authTierProvider).isApproved;
    Widget row(IconData icon, String label, Widget screen) => PressableScale(
      // These two destinations are approved-only (FR-003). The More tab
      // already gates them; a second unguarded door on Home would let a
      // pending member walk straight past the access model.
      onTap: () => locked
          ? context
                .findAncestorStateOfType<_AppShellState>()!
                ._showLockedSheet()
          : Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => screen)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AGQSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: locked ? AGQColors.fgQuaternary : AGQColors.fgTertiary,
            ),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: Text(
                label,
                style: AGQTypography.body.copyWith(
                  color: locked ? AGQColors.fgTertiary : AGQColors.fg,
                ),
              ),
            ),
            Icon(
              // Visible, not hidden: the member sees what membership brings.
              locked ? Icons.lock_outline : Icons.chevron_right,
              size: 20,
              color: AGQColors.fgQuaternary,
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        row(Icons.call_outlined, l10n.moreCommittee, const CommitteeScreen()),
        const SizedBox(height: AGQSpacing.md),
        row(Icons.qr_code_2, l10n.moreDonation, const DonationScreen()),
      ],
    );
  }
}

/// Approved home, block 2 and block 4: the next majlis leads — a
/// departure-board countdown against the committee's REAL `events.startAt` —
/// over the perspective cover-flow of the coming programme.
///
/// Falls back to the designed empty card while the committee has entered
/// nothing, which on launch day is the state this screen opens in. ZERO
/// infinite animations here — the countdown ticks, it does not loop (07 §1).
/// The committee's six most-used actions, one tap from launch.
///
/// A horizontal rail rather than a grid: it stays one row on a small phone,
/// it does not push the member's own Home content down the screen, and the
/// order is the order of urgency — applications first because nobody else
/// can use the app until those are decided, then a majlis, then the rest.
class _AdminQuickActions extends ConsumerWidget {
  const _AdminQuickActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final waiting = ref.watch(pendingApplicationsCountProvider).value ?? 0;

    final actions = <(IconData, String, Widget, int)>[
      (
        Icons.how_to_reg_outlined,
        l10n.adminApplicationsTitle,
        const ApplicationsQueueScreen(),
        waiting,
      ),
      (
        Icons.event_note_outlined,
        l10n.navMajalis,
        const MajalisEditorScreen(),
        0,
      ),
      (
        Icons.campaign_outlined,
        l10n.adminSectionAnnouncements,
        const AnnouncementsEditorScreen(),
        0,
      ),
      (
        Icons.photo_library_outlined,
        l10n.navGallery,
        const GalleryEditorScreen(),
        0,
      ),
      (
        Icons.play_circle_outline,
        l10n.moreVideos,
        const VideosEditorScreen(),
        0,
      ),
      (
        Icons.groups_outlined,
        l10n.moreCommittee,
        const CommitteeEditorScreen(),
        0,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(
          text: l10n.adminPortalTitle,
          color: AGQColors.accentOn(AGQColors.bg),
        ),
        const SizedBox(height: AGQSpacing.md),
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: actions.length,
            separatorBuilder: (_, _) => const SizedBox(width: AGQSpacing.md),
            itemBuilder: (context, i) {
              final (icon, label, screen, badge) = actions[i];
              return PressableScale(
                semanticLabel: label,
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => screen)),
                child: SizedBox(
                  width: 96,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AGQSpacing.sm,
                      vertical: AGQSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: AGQColors.surface2,
                      borderRadius: BorderRadius.circular(AGQRadii.card),
                      border: Border.all(color: AGQColors.hairline),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // The waiting count rides the glyph rather than
                        // sitting beside the label, so the row keeps one
                        // rhythm whether or not anybody is waiting.
                        Badge(
                          isLabelVisible: badge > 0,
                          backgroundColor: AGQColors.red500,
                          label: Text(
                            '$badge',
                            style: AGQTypography.micro.copyWith(
                              color: AGQColors.fg,
                            ),
                          ),
                          child: Icon(
                            icon,
                            size: 24,
                            color: AGQColors.fgSecondary,
                          ),
                        ),
                        const SizedBox(height: AGQSpacing.sm),
                        Expanded(
                          child: ScriptBody(
                            text: label,
                            compact: true,
                            color: AGQColors.fgSecondary,
                            align: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The shrine behind the coming programme on Home — the client's own image,
/// asked for by name. Declared once because it must be identical whether
/// there are majalis or not; the two paths drifting apart is exactly how it
/// disappeared from the empty state before.

/// The source averages 9/255 — a night photograph of a lit dome. Without the
/// lift it composites to a black rectangle behind the cards.

class _NextMajlisCard extends ConsumerWidget {
  const _NextMajlisCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = contentLanguageOf(context);
    final async = ref.watch(upcomingMajalisProvider);
    final majalis = async.value?.items ?? const <Majlis>[];

    if (majalis.isEmpty) {
      // THE SHRINE STAYS, even with nothing to show. It used to sit further
      // down, past this early return, so it only appeared once a majlis
      // existed — and the committee saw a plain grey card and thought the
      // backdrop had been removed. It is part of how Home looks, not a
      // by-product of having data.
      return Container(
        padding: AGQInsets.cardHero,
        decoration: BoxDecoration(
          color: AGQColors.surface2.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AGQRadii.cardLg),
          border: Border.all(color: AGQColors.hairline),
        ),
        // "Still loading" must never render as "the Anjuman has no majalis":
        // the empty copy waits for a real answer, and the card keeps its
        // geometry so nothing jumps when the programme lands. With no backend
        // on this host we cannot promise a notification either, so the copy
        // falls back to the generic line.
        child: Text(
          async.isLoading
              ? ''
              : (async.hasError || ref.watch(majalisRepositoryProvider) == null
                    ? l10n.emptyContentSoon
                    : l10n.majalisEmptyUpcoming),
          style: AGQTypography.body.copyWith(color: AGQColors.fgSecondary),
        ),
      );
    }

    final next = majalis.first;
    final title = next.title.resolve(language);
    final tokens = AGQTokens.of(context);

    void open(Majlis majlis) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MajlisDetailScreen(majlisId: majlis.id, initial: majlis),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PressableScale(
          onTap: () => open(next),
          child: Container(
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AGQColors.surface2,
              borderRadius: BorderRadius.circular(AGQRadii.cardLg),
              border: Border.all(color: AGQColors.hairline),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AGQRadii.cardLg),
              border: const Border(
                top: BorderSide(color: AGQColors.hairlineStrong),
              ),
            ),
            child: SanadFrame(
              emphasised: true,
              child: Padding(
                padding: AGQInsets.cardHero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A cancellation is stated on the card that leads Home —
                    // the member must not have to open the detail to learn it.
                    Eyebrow(
                      text: next.cancelled
                          ? l10n.majlisCancelledChip
                          : l10n.navMajalis,
                    ),
                    const SizedBox(height: AGQSpacing.md),
                    if (title != null)
                      Directionality(
                        textDirection: title.direction,
                        child: Text(
                          title.value,
                          maxLines: 2,
                          // Arabic script is never ellipsised (06 §9.3).
                          overflow: TextOverflow.fade,
                          style:
                              (title.direction == TextDirection.rtl
                                      ? tokens.typography.urTitle
                                      : AGQTypography.h2)
                                  .copyWith(color: AGQColors.fg),
                        ),
                      ),
                    const SizedBox(height: AGQSpacing.lg),
                    CountdownBoard(target: next.startAt),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.section),
        // The shrine is no longer a panel around this block: the whole lower
        // half of Home now carries it, from below the countdown to the
        // navigation bar (see the SceneBand in _HomeTab). Two shrine layers
        // over one another would double the exposure.
        // The same card the Events screen draws — date block, time, title,
        // venue, thumbnail — so Home shows the DATE of what is coming (client,
        // 2026-08-25) and the two screens read as one product. Spec HOM
        // block 4: the next five, not the whole programme.
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: AGQSpacing.xl,
          ),
          child: Column(
            children: [
              for (final m in majalis.take(5)) ...[
                EventCard(
                  majlis: m,
                  language: contentLanguageOf(context),
                  now: DateTime.now(),
                  onTap: () => open(m),
                ),
                const SizedBox(height: AGQSpacing.md),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _EmberStatusCard extends StatefulWidget {
  const _EmberStatusCard({this.rejected = false});

  /// A rejected member sees the same calm card with honest copy and a way
  /// forward — never a terminal screen (spec §2b).
  final bool rejected;

  @override
  State<_EmberStatusCard> createState() => _EmberStatusCardState();
}

class _EmberStatusCardState extends State<_EmberStatusCard>
    with TickerProviderStateMixin {
  // TickerProviderStateMixin (multi), NOT Single: ambientAllowed can toggle
  // (watchdog demotion, reduce-motion flip) and a Single provider throws on
  // the second controller it vends.
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final allowed = MotionScope.of(context).ambientAllowed;
    if (allowed && _c == null) {
      // 60 s = 10 breathe cycles per lap, so the non-periodic lobe seam
      // surfaces once a minute instead of every 6 s.
      _c = AnimationController(
        vsync: this,
        duration: const Duration(minutes: 1),
      )..repeat();
    } else if (!allowed) {
      _c?.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shader = ShaderCache.emberBloom;
    final controller = _c;

    final card = Container(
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusChip(
                label: widget.rejected
                    ? l10n.statusRejected
                    : l10n.statusPending,
              ),
              const SizedBox(height: AGQSpacing.xl),
              ScriptTitle(
                text: widget.rejected
                    ? l10n.applicationRejectedTitle
                    : l10n.applicationUnderReviewTitle,
                latinStyle: AGQTypography.h2,
                align: TextAlign.start,
              ),
              const SizedBox(height: AGQSpacing.md),
              ScriptBody(
                text: widget.rejected
                    ? l10n.applicationRejectedBody
                    : l10n.applicationUnderReviewBody,
                latinStyle: AGQTypography.body.copyWith(height: 1.7),
              ),
              if (widget.rejected) ...[
                const SizedBox(height: AGQSpacing.xl),
                // A rejection always names the way back (spec §2b): the
                // re-apply route opens with the registration form once the
                // backend lands.
                AgqButton.primary(
                  label: l10n.actionReapply,
                  onTap: () => context
                      .findAncestorStateOfType<_AppShellState>()!
                      ._showLockedSheet(),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    // Tier C / reduce-motion: a static crimson hairline at 30 % (07 §6) —
    // the state is still marked, nothing moves.
    if (controller == null || shader == null) {
      return Stack(
        children: [
          card,
          PositionedDirectional(
            bottom: 0,
            start: AGQSpacing.gutter,
            end: AGQSpacing.gutter,
            child: Container(
              height: 2,
              color: AGQColors.red500.withValues(alpha: 0.30),
            ),
          ),
        ],
      );
    }

    // The ember lives in its own bounded, repaint-isolated layer at the foot
    // of the card: the card's static content never re-rasters, and the
    // shaded area stays a strip, not the whole card (07 §8 budget).
    return Stack(
      children: [
        card,
        PositionedDirectional(
          start: 1,
          end: 1,
          bottom: 1,
          height: 120,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AGQRadii.cardLg),
                ),
                child: AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) => CustomPaint(
                    painter: _EmberPainter(
                      shader: shader,
                      time: controller.value * 60,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmberPainter extends CustomPainter {
  const _EmberPainter({required this.shader, required this.time});

  final FragmentShader shader;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, 0.5) // uCenter.x
      ..setFloat(4, 1.25) // uCenter.y — just below the strip's frame
      ..setFloat(5, 0.62) // uRadius
      ..setFloat(6, 0.16) // uIntensity
      ..setFloat(7, 0.784) // uColorCore #C8102E r
      ..setFloat(8, 0.063)
      ..setFloat(9, 0.180)
      ..setFloat(10, 0.902) // uColorEdge #E63946 r
      ..setFloat(11, 0.224)
      ..setFloat(12, 0.275);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_EmberPainter old) =>
      old.time != time || old.shader != shader;
}

/// More: profile/settings/about now; Videos, Committee, Donations gated.
class _MoreTab extends ConsumerWidget {
  const _MoreTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final approved = ref.watch(authTierProvider).isApproved;

    Widget row(
      IconData icon,
      String label, {
      bool locked = false,
      VoidCallback? onTap,
    }) {
      return InkWell(
        onTap: locked
            ? () => (context.findAncestorStateOfType<_AppShellState>()!)
                  ._showLockedSheet()
            : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AGQSpacing.rowMin),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AGQSpacing.gutter,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 24,
                color: locked ? AGQColors.fgQuaternary : AGQColors.fgTertiary,
              ),
              const SizedBox(width: AGQSpacing.lg),
              Expanded(
                child: Text(
                  label,
                  style: AGQTypography.body.copyWith(
                    color: locked ? AGQColors.fgTertiary : AGQColors.fg,
                  ),
                ),
              ),
              Icon(
                locked ? Icons.lock_outline : Icons.chevron_right,
                size: 20,
                color: AGQColors.fgQuaternary,
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsetsDirectional.only(top: AGQSpacing.lg),
        children: [
          // `PRF` — the member's own record, and the app's only sign-out.
          // Never gated: a member still under review has more reason to check
          // what the committee received than an approved one does.
          row(
            Icons.person_outline,
            l10n.moreProfile,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
            ),
          ),
          row(
            Icons.language,
            l10n.settingsLanguage,
            onTap: () => showLanguageSheet(context, ref),
          ),
          row(
            Icons.play_circle_outline,
            l10n.moreVideos,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const VideosScreen()),
            ),
          ),
          // Notifications and Donation are NOT listed here: they moved to
          // the Home header as glyph plates, one tap from launch. Listing
          // them twice would only make More longer without making either
          // easier to find.
          row(
            Icons.groups_outlined,
            l10n.moreCommittee,
            locked: !approved,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CommitteeScreen()),
            ),
          ),
          row(
            Icons.info_outline,
            l10n.moreAbout,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
              );
            },
          ),
          // The committee's own door. It draws NOTHING unless the tier is
          // `admin`, so this line is inert for every member — and the gate it
          // represents is cosmetic either way: `firestore.rules` and
          // `requireAdmin()` are the real boundary (docs/05 §2 rule 3).
          const AdminPortalEntry(),
          if (Env.flavor == Flavor.dev)
            row(
              Icons.science_outlined,
              'Demo controls', // dev-only tooling, never compiled into prod UI
              onTap: () => _showDemoSheet(context, ref),
            ),
        ],
      ),
    );
  }
}

/// DEV-ONLY demo panel: simulate the membership states and replay
/// onboarding. Guarded at the call site by the dev flavor; the backend's
/// real auth stream replaces the state writes at the Day-3 gate.
void _showDemoSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: AGQInsets.card,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Demo controls (dev build only)',
              style: AGQTypography.h3.copyWith(color: AGQColors.fg),
            ),
            const SizedBox(height: AGQSpacing.lg),
            for (final (state, label) in [
              (AppAuthState.applicationPending, 'Simulate: pending'),
              (AppAuthState.approved, 'Simulate: approved'),
              (AppAuthState.rejected, 'Simulate: rejected'),
            ])
              InkWell(
                onTap: () {
                  ref.read(devTierOverrideProvider.notifier).set(state);
                  Navigator.of(sheet).pop();
                },
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: AGQInsets.card,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    label,
                    style: AGQTypography.body.copyWith(color: AGQColors.fg),
                  ),
                ),
              ),
            Container(height: 1, color: AGQColors.hairline),
            InkWell(
              onTap: () {
                ref
                    .read(sharedPreferencesProvider)
                    .setBool('onboardingSeen', false);
                Navigator.of(sheet).pop();
                ref.read(appRestartProvider.notifier).bump();
              },
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 48),
                padding: AGQInsets.card,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Replay onboarding (from splash)',
                  style: AGQTypography.body.copyWith(
                    color: AGQColors.accentOn(AGQColors.surface4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
