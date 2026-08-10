# 03 — Architecture

> **Status:** Authoritative for code structure — the `lib/` tree, dependency rules, the repository
> boundary around Firebase, Riverpod organisation, the `go_router` table and redirect guard, flavors,
> the `Perf`/`Motion` scopes, error handling, offline and cache warming, the startup sequence and
> localisation. Screen behaviour is in `docs/02-SPECIFICATION.md`, fields in `docs/04-DATA-MODEL.md`,
> rules in `docs/05-SECURITY.md`. Where this file and `docs/16-RESEARCH-FINDINGS.md` disagree,
> research wins. Flutter **3.44.9** / Dart **3.12.2**, Impeller, `minSdk` 24 (inherited from
> `flutter.minSdkVersion`), `compileSdk`/`targetSdk` 36, iOS deployment target 15.0.

## 1. Layers and dependency rules

Feature-first, four layers per feature, one direction of travel:
`presentation → application → domain ← data`. `domain` holds models and repository interfaces in pure
Dart; `data` holds the Firebase implementations.

| Rule | Enforcement |
|---|---|
| `domain/` imports no `cloud_firestore` / `firebase_auth` / `firebase_storage` / `flutter/material` | `tool/check_layers.dart` **(Day 1)** |
| `presentation/` imports no Firebase SDK and no `data/` file | `tool/check_layers.dart` **(Day 1)** |
| A feature never imports another feature's `data/`, `application/` or `presentation/` | `tool/check_layers.dart` **(Day 1)** |
| Cross-feature reuse goes via `core/`, `shared/`, or the other feature's `domain/` | review |
| `core/` never imports `features/` | `tool/check_layers.dart` **(Day 1)** |
| Only `lib/ui/ui.dart` and `lib/theme/**` import `package:flutter/material.dart` | `tool/check_material_imports.dart` **(Day 1)** |
| No raw hex, `Duration`, `Curve` or `EdgeInsets` literal outside `lib/theme/` | `tool/check_tokens.dart` **(Day 1)** |

**(Day 1)** is literal: none of these files exists yet, so until they land the only Material check is the
inline grep in `.github/workflows/ci.yml`, and no document may claim otherwise. All three live in `tool/`,
are plain Dart (no shell, so they run identically on Windows and on Linux runners), and run in the same CI
job as `flutter analyze`. `tool/check_layers.dart` also enforces "no `snapshots()` without a `limit()`"
(`docs/10-EDGE-CASES.md` EC-077); `tool/check_material_imports.dart` allow-lists exactly `lib/ui/ui.dart`
and `lib/theme/**` (ADR-0010).

`tool/check_layers.dart` is a ~60-line import-line parser run in the same CI job as `flutter analyze`;
unchecked architecture decays within a week on an agent-built codebase. Layer-first was rejected: it
scatters the files one change touches and answers no import question mechanically. Each feature folder
is independently deletable.

## 2. The `lib/` tree

```
lib/
  main_dev.dart / main_prod.dart · bootstrap.dart (§8) · firebase_options_{dev,prod}.dart
  ui/ui.dart   THE BARREL — the only file importing package:flutter/material.dart (§3)
  theme/  tokens/{colors,spacing,radii,type,durations,curves,springs,gradients}.dart — AGQColors, AGQDur, …
          agq_tokens.dart (ThemeExtension<AGQTokens>) · app_theme.dart (dark only)
          nastaliq_metrics.dart — runtime TextPainter measure of the natural line-height ratio
  core/   env/{flavor,env}.dart · perf/{perf,device_tier,perf_watchdog}.dart (§7.2)
          motion/motion.dart (§7.3) · error/{failure,failure_mapper}.dart (§9) · log/app_log.dart
          time/{server_time,community_day,hijri_label}.dart — offset, localDayKey(04:00), hijri offset
          l10n/{app_language,remap_locale,agq_widgets_localizations,bidi,digits,localized_text}.dart (§11)
          firebase/{firebase_providers,firestore_refs}.dart — only files naming a Firebase singleton
          search/tokenizer.dart — shares a golden fixture with functions/src/search/tokenizer.ts (02 §9.2)
          network/connectivity.dart · prefs/prefs.dart · result/result.dart (Result<T> = Ok | Err)
  app/    app.dart (MaterialApp.router) · router/{routes,app_router,guards,transitions,deep_links}.dart
          shell/{app_shell,locked_feature_sheet}.dart · startup/{bootstrap_gate,shader_precache,cache_warmer}.dart
  shared/ widgets/ — AgqButton, AgqCard, SanadFrame, AgqSkeleton(pulse), OfflineChip, EmptyState,
          ErrorState, UrduText, LtrIsolate, AlamMark  ·  formatters/ — date/phone/UPI
  features/<name>/{domain,data,application,presentation}/ — onboarding · auth · home · events · nohas
          gallery · announcements · committee · donation · notifications · search · profile · settings
          about · legal · admin
  l10n/   app_en.arb · app_ur.arb · app_ur_Latn.arb · app_qps.arb (pseudo-locale, dev flavor only)
```

Root also holds `l10n.yaml`, `analysis_options.yaml`, `config/{dev,prod}.json`, `firestore.rules`,
`firestore.indexes.json`, `storage.rules`, `functions/` (TypeScript, Node 22),
`assets/seed/seed_v1.json`, `tool/`.

## 3. `lib/ui/` — the Material barrel

Material and Cupertino were **frozen in the SDK on 7 Apr 2026** and are moving to standalone
`material_ui`/`cupertino_ui` packages; `package:flutter/material.dart` already emits a deprecation
warning (research §B). One barrel makes that migration a one-file change.

```dart
// lib/ui/ui.dart — the only file allowed to import package:flutter/material.dart.
export 'package:flutter/material.dart' hide Card, Chip, ListTile, Divider, Colors, Theme;
export 'package:flutter/widgets.dart';
export 'package:flutter/services.dart'
    show Clipboard, ClipboardData, DeviceOrientation, FilteringTextInputFormatter, HapticFeedback,
         LengthLimitingTextInputFormatter, SystemChrome, SystemUiOverlayStyle, TextInputFormatter,
         appFlavor;                        // a reviewed superset, not an unbounded barrel (ADR-0010)
export '../theme/agq_tokens.dart'; export '../core/perf/perf.dart'; export '../core/motion/motion.dart';
```

The `hide` list does a second job: `Colors`/`Theme` go so nobody reaches for `Colors.red` (`AGQTokens`
is the only palette); `ListTile`/`Chip`/`Divider` go because they impose fixed heights — **Nastaliq
must never sit in a fixed-height box** (research §E).

## 4. The repository boundary — mandatory

**No widget, controller or provider touches `FirebaseFirestore.instance`, `FirebaseAuth.instance`,
`FirebaseStorage.instance` or `FirebaseFunctions.instance.`** The reason is testability:
`fake_cloud_firestore` and `firebase_auth_mocks` can only substitute an instance that was **injected**
— research §I calls this "the highest-leverage architectural decision for testability". Static access
makes every rules-adjacent behaviour untestable, and Rules are our only real authorization boundary.

```dart
// lib/core/firebase/firebase_providers.dart — the only file naming a Firebase singleton.
final firebaseAuthProvider = Provider<FirebaseAuth>((_) => FirebaseAuth.instance);
final firestoreProvider    = Provider<FirebaseFirestore>((_) => FirebaseFirestore.instance);
final functionsProvider =                               // storage likewise
    Provider<FirebaseFunctions>((_) => FirebaseFunctions.instanceFor(region: 'asia-south1'));

// features/nohas/domain/noha_repository.dart — pure Dart; no Firebase type in any signature.
abstract interface class NohaRepository {
  Stream<List<Noha>> watchNohas({String? query, bool featuredOnly = false, int limit = 200});
  Future<Result<NohaBody>> body(String nohaId);     // nohaBodies/{id}: lazy, never in the list query
  Stream<Set<String>> watchFavorites(String uid);   // users/{uid}/favorites/{nohaId}
  Future<Result<void>> setFavorite(String uid, String nohaId, {required bool value});
}
// features/nohas/application/noha_providers.dart — the impl in data/ is the only file that may name
// Query, DocumentSnapshot or FieldValue.
final nohaRepositoryProvider =
    Provider<NohaRepository>((ref) => NohaRepositoryFirebase(ref.watch(firestoreProvider)));
```

A test overrides one line —
`ProviderScope(overrides: [firestoreProvider.overrideWithValue(FakeFirebaseFirestore())])` — and the
same seam takes `MockFirebaseAuth`. **Every `snapshots()` carries a `limit()`**; an unbounded listener
is the documented bill-shock source (research §D). Search tokenisation
(`.where('searchTokens', arrayContains: toAsciiDigits(q)…)`) lives in the repository, never a widget.

## 5. Riverpod organisation and naming

`flutter_riverpod` only; `riverpod_generator`/`build_runner` are not approved, so providers are
hand-written.

| Suffix | Type | Lifetime | Example |
|---|---|---|---|
| `…RepositoryProvider` / `…ServiceProvider` | `Provider<T>` | keepAlive | `nohaRepositoryProvider` |
| `…Provider` (data) | `StreamProvider` / `FutureProvider` | `autoDispose` | `announcementsProvider` |
| `…ControllerProvider` | `NotifierProvider` / `AsyncNotifierProvider` | `autoDispose` | `registrationControllerProvider` |
| `…Provider(arg)` | `.family` | `autoDispose` | `nohaBodyProvider(nohaId)` |

Providers live only in `application/` or `core/`, never a widget file; widgets watch data and
controller providers, never a repository provider. `ref.watch` in `build`, `ref.read` in callbacks,
`ref.listen` for one-shot effects. `keepAlive` is explicit and rare — `authSessionProvider`,
`appConfigProvider`, `calendarConfigProvider`, `localePrefProvider`, `serverTimeProvider`; everything
else is `autoDispose`, which is also a Firestore cost control. Controllers expose `AsyncValue`, use
`AsyncValue.guard`, and never throw to the UI. The spine is one immutable value:

```dart
enum AuthPhase { booting, unauthenticated, otpPending, applicationPending, rejected, approved }
@immutable
class AuthSession {
  const AuthSession({required this.phase, required this.isAdmin, required this.uid,
                     required this.onboardingSeen, required this.updateRequired});
  final AuthPhase phase; final bool isAdmin; final String? uid;
  final bool onboardingSeen; final bool updateRequired;
}
```

`authStateChanges()` null → `unauthenticated`; `!user.emailVerified` → `otpPending` (`verifyOtp` sets
`emailVerified` server-side against `otp_verifications/{email}`); then `users/{uid}.status`
`pending|rejected|approved` gives the rest. A missing `users/{uid}` while verified resolves to
`applicationPending` — `submitRegistration` writes the doc before the OTP is sent, so that is only a
cold-cache race. `isAdmin` comes from the **ID-token claim**, never `users/{uid}.role`; `/roles/{uid}`
is the rules mirror and client-side `isAdmin` only decides what is drawn. Claims otherwise take up to
an hour to arrive (research §D), so `decideApplication` and `setAdminRole` write
`refreshTime: serverTimestamp()` to `users/{uid}/private/meta` last, and the client listens:

```dart
_sub = _db.doc('users/$uid/private/meta').snapshots().listen((snap) async {
  final ts = snap.data()?['refreshTime'];
  if (ts is! Timestamp || ts.millisecondsSinceEpoch <= _lastApplied) return;
  _lastApplied = ts.millisecondsSinceEpoch;
  await _auth.currentUser?.getIdToken(true);   // forces the new claim into this client
  await _auth.currentUser?.reload();
});
```

## 6. Routing — table and guard

Every path is a constant in `lib/app/router/routes.dart`; no route string appears elsewhere. The path
**strings** are owned by `docs/02-SPECIFICATION.md` §0.1 and reproduced here verbatim — this file owns the
guard that consumes them, never the string.

| Path | Minimum phase | Notes |
|---|---|---|
| `/` | booting | `SPL` — held until `bootstrap()` resolves |
| `/welcome` · `/welcome/language` · `/welcome/onboarding` · `/login` · `/login/forgot` · `/register` | unauthenticated | `WEL`/`LNG`/`ONB`/`LOG`/`FPW`/`REG` — language chooser + 3 slides; admin entry sits on login; registration **is** the application |
| `/register/verify` | otpPending | `OTP` — the only reachable route in that phase apart from `/legal/**` and `/update` |
| `/legal/privacy` · `/legal/notice` · `/update` | any | `LGP`/`LGN`/`FUG` — legal reachable unauthenticated (DPDP Rule 3); force-update absorbs everything when `minSupportedVersion` fails |
| `/home` · `/status` · `/more` · `/nohas`, `/nohas/:nohaId` · `/gallery`, `/gallery/:albumId`, `/gallery/:albumId/:itemId` · `/videos` · `/search` · `/notifications` · `/profile`, `/profile/edit` · `/settings`, `/settings/delete-account` · `/about` | applicationPending | identical for `rejected`. Status card on `/home`; locked rows stay visible with a lock glyph; `/search` runs at **reduced scope** (`nohas` and `gallery_albums` only) |
| `/majalis`, `/majalis/:eventId` · `/announcements`, `/announcements/:id` · `/donate` · `/committee` | approved | gated → `LFS` over the current route, never a navigation |
| `/admin`, `/admin/applications`, `/admin/events`, … | approved **+ admin claim** | |

Nohas, Gallery, Videos, Search, Notifications, Profile, Settings, About and deletion being open to
`applicationPending` is the product, not a concession: it is the tier that makes the install worth keeping.

```dart
// lib/app/router/routes.dart — 02 §0.1's paths, verbatim:
//   splash '/' · welcome '/welcome' · language '/welcome/language' · onboarding '/welcome/onboarding'
//   login '/login' · forgotPassword '/login/forgot' · register '/register' · verifyOtp '/register/verify'
//   status '/status' · forceUpdate '/update' · legal '/legal' (privacy '/legal/privacy', notice '/legal/notice')
// lib/app/router/guards.dart
const _publicPrefixes = [Routes.login, Routes.register, Routes.welcome, Routes.legal];
const _authPrefixes   = [Routes.login, Routes.register, Routes.welcome, Routes.verifyOtp];
const _pendingAllowed = [
  Routes.home, Routes.status, Routes.more, Routes.nohas, Routes.gallery, Routes.videos,
  Routes.search, Routes.notifications, Routes.profile, Routes.settings, Routes.about,
  Routes.legal, Routes.forceUpdate,
];
// nohas/gallery/profile/settings are prefixes, so detail and sub-routes are covered by startsWith.

/// Pure function of (session, location) — unit-tested with one assertion per (phase x route) cell of
/// the table above. No widget, no Firebase, no async.
String? appRedirect(AuthSession s, GoRouterState state) {
  final loc = state.matchedLocation;
  if (s.updateRequired && !loc.startsWith(Routes.legal)) {
    return loc == Routes.forceUpdate ? null : Routes.forceUpdate;
  }
  if (loc == Routes.forceUpdate && !s.updateRequired) return Routes.home;
  if (s.phase == AuthPhase.booting) return loc == Routes.splash ? null : Routes.splash;
  if (loc == Routes.splash) {
    return s.phase == AuthPhase.unauthenticated
        ? (s.onboardingSeen ? Routes.login : Routes.onboarding) : Routes.home;
  }
  switch (s.phase) {
    case AuthPhase.booting:
      return Routes.splash;                            // unreachable; keeps the switch exhaustive
    case AuthPhase.unauthenticated:
      if (!s.onboardingSeen && !loc.startsWith(Routes.onboarding)) return Routes.onboarding;
      return _publicPrefixes.any(loc.startsWith) ? null : Routes.login;
    case AuthPhase.otpPending:
      if (loc.startsWith(Routes.legal)) return null;   // the consent notice stays reachable
      return loc == Routes.verifyOtp ? null : Routes.verifyOtp;
    case AuthPhase.applicationPending:
    case AuthPhase.rejected:
      if (_authPrefixes.any(loc.startsWith) || loc.startsWith(Routes.admin)) return Routes.home;
      if (_pendingAllowed.any(loc.startsWith)) return null;
      // Deep link (push / App Link) into a gated feature: land on Home and let the shell raise the
      // locked-feature sheet exactly once. Never an error page, never a dead end.
      return '${Routes.home}?locked=${Uri.encodeComponent(featureIdOf(loc))}';
    case AuthPhase.approved:
      if (_authPrefixes.any(loc.startsWith)) return Routes.home;
      if (loc.startsWith(Routes.admin) && !s.isAdmin) return Routes.home;
      return null;
  }
}
// lib/app/router/app_router.dart — keeps the guard pure by feeding it a snapshot.
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ValueNotifier<AuthSession>(AuthSession.booting);
  ref.listen<AuthSession>(authSessionProvider, (_, n) => notifier.value = n, fireImmediately: true);
  ref.onDispose(notifier.dispose);
  return GoRouter(
    initialLocation: Routes.splash, refreshListenable: notifier, debugLogDiagnostics: Env.isDev,
    redirect: (context, state) => appRedirect(notifier.value, state),
    routes: $routes,               // StatefulShellRoute.indexedStack over the 5 nav branches
    errorBuilder: (c, s) => const NotFoundScreen());
});
```

`StatefulShellRoute.indexedStack` gives each nav branch its own `Navigator` and preserves per-tab
scroll position. Transitions come from `package:animations` at `AGQDur.page` = 380 ms, zeroed when
`Motion.of(context).reduced`. Deep links (App Links / Universal Links — Dynamic Links shut down
25 Aug 2025) parse into the same paths, so the guard covers them unchanged.

## 7. Flavors, `Perf` and `Motion`

### 7.1 Flavors

```
config/dev.json  {"AGQ_WEB_BASE_URL":"https://anjuman-gulzar-e-qasmi-dev.web.app","AGQ_USE_EMULATORS":false,"AGQ_EMULATOR_HOST":"10.0.2.2","AGQ_PSEUDO_LOCALE":false}
config/prod.json {"AGQ_WEB_BASE_URL":"https://anjuman-gulzar-e-qasmi.web.app","AGQ_USE_EMULATORS":false,"AGQ_EMULATOR_HOST":"localhost","AGQ_PSEUDO_LOCALE":false}
flutter build appbundle --release --flavor prod --target lib/main_prod.dart --obfuscate \
  --split-debug-info=build/symbols/$VERSION --dart-define-from-file=config/prod.json
```

Two Firebase projects, two entrypoints, no conditionals inside features. Android
`productFlavors { dev { applicationIdSuffix ".dev" } prod {} }` with
`android/app/src/{dev,prod}/google-services.json`; iOS two schemes and two `.xcconfig`.
`core/env/flavor.dart` exposes the four non-secret defines — `AGQ_WEB_BASE_URL`, `AGQ_USE_EMULATORS`,
`AGQ_EMULATOR_HOST`, `AGQ_PSEUDO_LOCALE` — and asserts in debug that the entrypoint's `Flavor` matches the
`appFlavor` constant, so a `--flavor prod` build launched from `main_dev.dart` fails immediately. The
account-deletion URL is **derived**, never defined: `Env.deletionUrl => '$webBaseUrl/delete-account'`
(`docs/11-RELEASE-PLAYBOOK.md` §7). App Check enforcement is a **console rollout**
(`docs/05-SECURITY.md` §7), not a build flag. **`--dart-define` is not a secret store** — only public
configuration goes there; Firebase client config is public by design, secured by Rules + App Check.

### 7.2 `Perf` — device tier

Thresholds are owned by `docs/07-MOTION-3D-SPEC.md` §7 and reproduced here verbatim — **RAM is the term
that predicts whether a shader plus an image cache fits**, so it is part of the classification:

> **A:** Android `sdkInt >= 31` **and** cores ≥ 8 **and** `physicalRamSize >= 6144` MB; iOS 15+ with
> ≥ 4 GB RAM. **B:** Android `sdkInt >= 26` **and** `physicalRamSize >= 3072` MB; all other iOS.
> **C:** everything else, or demoted by the watchdog.

`PerfPolicy` exposes one boolean or int per effect and nothing reads `tier` directly:

| Tier | `fragmentShaders` `grain` | `backdropBlur` `ambientLoop` `parallax` | `particleBudget` | `imageCacheBytes` | `galleryThumbPx` |
|---|---|---|---|---|---|
| a | true — small rects only, never full-screen | true — one blur on screen, ever | 24 | 96 MB | 640 |
| b | false | true | 8 | 64 MB | 480 |
| c | false | false — flat `#171717` @ **92 %** scrim | 0 | 28 MB | 320 |

`PerfPolicy.model3dRoute` reads **`false` on all three tiers**: the 3D Alam route is not in Phase 1 and is
enabled only by `docs/adr/0016-3d-alam-route.md` once that is Accepted (`docs/07-MOTION-3D-SPEC.md` §12).

```dart
// DECIDED, not open: the shipped enum is DeviceTier {a, b, c} with `bool get isHigh => tier != c`.
// The master brief's PerformanceTier {high, low} is superseded — two tiers cannot express the three
// fallback columns of 07 §7. `high` = {a, b}, `low` = {c}.
enum DeviceTier { a, b, c }
class Perf extends InheritedWidget {
  const Perf({super.key, required this.policy, required super.child});
  final PerfPolicy policy;
  static PerfPolicy of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Perf>()?.policy ?? const PerfPolicy(DeviceTier.b);
  @override bool updateShouldNotify(Perf old) => old.policy.tier != policy.tier;
}
// perf_watchdog.dart — SchedulerBinding.instance.addTimingsCallback(_onTimings); profile/release only
void _onTimings(List<FrameTiming> timings) {
  for (final t in timings) {
    _window.add(t.totalSpan.inMicroseconds > 32000);                  // 2x the 16 ms budget
    if (_window.length > 120) _window.removeFirst();
  }
  if (_window.length == 120 && _window.where((b) => b).length > 30) { // >25% of ~2 s of frames
    if (++_strikes >= 2) { _demoteOneTier(); _strikes = 0; _window.clear(); }
  }
}
```

The persisted `perf.tierFloor` can only lower the result — the watchdog demotes and never promotes, so
a device cannot oscillate. Budgets (research §B): p50 ≤ 10 ms, p95 ≤ 16 ms, p99 ≤ 24 ms, zero frames
> 40 ms while scrolling, RSS < 250 MB, cold start < 2.5 s.

### 7.3 `Motion` — reduce-motion

A separate scope on purpose: tier is a capability budget, reduce-motion is an accessibility contract;
conflating them means a fast phone ignores the user's setting.

```dart
@immutable
class MotionPolicy {
  const MotionPolicy({required this.reduced});
  final bool reduced;
  /// Transform, parallax, scroll-linked and ambient motion collapse to zero.
  Duration spatial(Duration d) => reduced ? Duration.zero : d;
  /// Opacity and colour survive at 150 ms: vestibular triggers are movement and depth, not fades.
  Duration fade(Duration d) => reduced ? const Duration(milliseconds: 150) : d;
  Curve curve(Curve c) => reduced ? Curves.linear : c;
  bool get ambientLoop => !reduced;
  Duration staggerFor(int i) =>
      reduced ? Duration.zero : Duration(milliseconds: math.min(i * 40, 320));  // hard 320 ms cap
}
class Motion extends InheritedWidget {
  const Motion({super.key, required this.policy, required super.child});
  final MotionPolicy policy;
  static MotionPolicy of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Motion>()?.policy ?? const MotionPolicy(reduced: false);
  @override bool updateShouldNotify(Motion old) => old.policy.reduced != policy.reduced;
}
// MaterialApp.builder — inside, so MediaQuery exists and live changes propagate.
builder: (context, child) => Motion(
      policy: MotionPolicy(reduced: MediaQuery.disableAnimationsOf(context)),
      child: Perf(policy: ref.watch(perfPolicyProvider), child: child!));
```

`flutter_animate` has **no** reduce-motion support, so every `.animate()` call site reads
`Motion.of(context)` and passes `Duration.zero` or skips entirely — its only sanctioned use.

## 8. Startup sequence

Several steps are one-shot and throw if run late (Firestore `settings`); the last five must not block
frame one.

| # | Step | Notes |
|---|---|---|
| 1 | `WidgetsFlutterBinding.ensureInitialized()`; preserve native splash; `Flavor`/`Env` assertions | `appFlavor` vs the entrypoint `Flavor` — fails fast on a mismatched build |
| 2 | `SharedPreferences.getInstance()` | `localePref`, `onboardingSeen`, `perf.tierFloor`, `time.offsetMs`, `cacheWarmedAt` |
| 3 | `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` | flavor-selected options file |
| 4 | `firestore.settings = Settings(persistenceEnabled: true, cacheSizeBytes: CACHE_SIZE_UNLIMITED)` | **must precede any Firestore use** |
| 5 | `FirebaseAppCheck.instance.activate(playIntegrity / appAttest)` | monitoring mode; enforce after 1–2 clean weeks |
| 6 | Device tier (§7.2) + `imageCache.maximumSizeBytes = policy.imageCacheBytes` | ~15 ms |
| 7 | `FlutterError.onError` + `PlatformDispatcher.instance.onError` | before anything can throw |
| 8 | `runApp(ProviderScope(…, child: AgqApp()))` | the splash route holds the UI |
| 9 | Shader precache, tier A only (§8.1) | during splash |
| 10 | `authSessionProvider` first resolution + claim-refresh listener | `booting` → real phase |
| 11 | `ServerTime` calibration (§8.2) | offset restored from prefs meanwhile |
| 12 | Remove native splash; first real frame | target < 2.5 s cold |
| 13 | Post-frame: cache warming (§10); FCM token upsert into `users/{uid}/tokens/{token}` | never on the critical path |

Notification permission is **not** requested here — Android 13+ never re-prompts after a refusal, so it
is asked later at a moment of value ("Get reminders for Majalis?").

### 8.1 Shader precache

`--cache-sksl` is dead (Skia-only). Impeller precompiles its *built-in* shaders offline, but our custom
`FragmentProgram`s still compile on first use, so all three load during the splash and their
`FragmentShader` instances are held for the process lifetime.

```dart
// lib/core/motion/shaders.dart — the only file that ever constructs a FragmentShader (07 §8.4).
class Shaders {
  static late final FragmentShader alamSheen, grainVignette, emberBloom;
  static Future<void> warm(PerfPolicy perf) async {
    if (!perf.fragmentShaders) return;                        // tier B/C never compile a shader
    final p = await Future.wait([FragmentProgram.fromAsset('assets/shaders/alam_sheen.frag'),
        FragmentProgram.fromAsset('assets/shaders/grain_vignette.frag'),
        FragmentProgram.fromAsset('assets/shaders/ember_bloom.frag')]);
    alamSheen = p[0].fragmentShader();
    grainVignette = p[1].fragmentShader(); emberBloom = p[2].fragmentShader();
    for (final s in [alamSheen, grainVignette, emberBloom]) { // force pipeline creation off-screen
      final rec = PictureRecorder();
      Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 16, 16), Paint()..shader = s);
      rec.endRecording().toImageSync(16, 16).dispose();
    }
  }
}
```

Uniforms bind **by name** (`getUniformFloat('uTime')`, new in 3.44) — index drift was the old footgun.
Every `.frag` guards the GLES Y-flip with `#ifdef IMPELLER_TARGET_OPENGLES`: budget Android falls back
to Impeller's GLES backend, not to Skia.

### 8.2 Server-time offset

Budget Android clocks are frequently wrong, and "is this majlis live", ordering and OTP expiry depend
on the answer, so `DateTime.now()` is never trusted for those.

```dart
class ServerTimeService {
  Duration _offset = Duration.zero;
  DateTime now() => DateTime.now().toUtc().add(_offset);        // read-side correction only
  /// Derived from the token heartbeat we already write at startup: the local snapshot fires with an
  /// estimate, the server-resolved one with the true value. No extra doc, no extra call.
  Future<void> calibrate(DocumentReference<Map<String, dynamic>> tokenDoc) async {
    final sentAt = DateTime.now().toUtc();
    await tokenDoc.set({'lastSeenAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    final snap = await tokenDoc.snapshots(includeMetadataChanges: true)
        .firstWhere((s) => !s.metadata.hasPendingWrites && s.data()?['lastSeenAt'] is Timestamp);
    final server = (snap.data()!['lastSeenAt'] as Timestamp).toDate().toUtc();
    final rtt = DateTime.now().toUtc().difference(sentAt);
    final candidate = server.difference(sentAt.add(rtt ~/ 2));
    if (candidate.abs() < const Duration(hours: 24)) {          // wilder than that is a bug
      _offset = candidate;
      await _prefs.setInt('time.offsetMs', candidate.inMilliseconds);
    }
  }
}
```

The offset is restored from prefs at boot so frame one has a usable clock offline; writes still always
use `FieldValue.serverTimestamp()`.

## 9. Errors and logging

Repositories never leak `FirebaseException` upwards — a raw `PERMISSION_DENIED` in the UI is a bad
experience and an information leak. `sealed class AppFailure` has eight cases: `NetworkFailure`,
`OfflineFailure`, `PermissionFailure`, `NotFoundFailure`, `RateLimitedFailure(Duration? retryAfter)`,
`ValidationFailure(String field, String code)`, `ServerFailure(String code)`,
`UnknownFailure(Object error, StackTrace stack)`.

```dart
AppFailure mapFirebase(Object e, StackTrace st) => switch (e) {
      FirebaseException(code: 'permission-denied')  => const PermissionFailure(),
      FirebaseException(code: 'not-found')          => const NotFoundFailure(),
      FirebaseException(code: 'unavailable')        => const OfflineFailure(),
      FirebaseException(code: 'resource-exhausted') => const RateLimitedFailure(null),
      FirebaseFunctionsException(code: 'invalid-argument', details: final Map<String, Object?> d)
          => ValidationFailure(d['field'] as String? ?? '_', d['code'] as String? ?? 'invalid'),
      SocketException() => const NetworkFailure(),
      _ => UnknownFailure(e, st)};
```

One `failureMessage(AppFailure, AppLocalizations)` maps each case to an ARB key. **Every screen has
designed loading, empty, error and offline states** — a spinner alone is not a state
(`docs/15-AI-EXECUTION-CONTRACT.md` §6). `bootstrap()` installs `FlutterError.onError` → `AppLog.error`
and `PlatformDispatcher.instance.onError` → `AppLog.error`, returning `true`. `AppLog` writes
structured records (`level, tag, message, error, uid?, route?`) to `debugPrint` in dev and a 200-entry
ring buffer in release, exposed by a hidden diagnostics screen (long-press the version string in
`/settings`) so a closed-test tester can copy a log out. **No PII is ever logged** — `uid` only.

## 10. Offline and cache warming

Firestore persistence is on by default on mobile but **does not pre-fetch** — an offline query returns
only what is cached, and nothing if nothing is. `CACHE_SIZE_UNLIMITED` is set at boot step 4; there is
**no second database** (Isar unmaintained, original Hive abandoned). `cache_warmer.dart` starts after
frame one, max 3 concurrent, at most once per 6 h (`cacheWarmedAt`), skipped on a metered link if the
last warm is under 24 h old:

| Query | Limit | Tier |
|---|---|---|
| `config/app` | 1 doc | every verified account |
| `nohas` where `status == 'published'` orderBy `sortOrder` | 200 (titles only; `nohaBodies/{id}` cached on first open) | every verified account |
| `gallery_albums` where `status == 'published'` orderBy `createdAt` desc (+ the first album's `items`) | 24 (+30) | every verified account |
| `users/{uid}`, `users/{uid}/private/meta`, `users/{uid}/favorites` | 1 · 1 · 200 | every verified account |
| `events` where `status in ['published','cancelled']` and `startAt >= now` orderBy `startAt` · `announcements` where `status == 'published'` orderBy `publishedAt` desc | 30 · 20 | **approved only** |
| `committee` where `status == 'published'` orderBy `sortOrder` · `config/donation`, `config/calendar` | 40 · 2 docs | **approved only** |

Cache warming is **tier-scoped** (FR-037): a non-approved account issues **none** of the tier-2 queries —
not even a failing one. For a `pending` member the warmer runs **only** `nohas`, `gallery_albums`,
`config/app` and that member's own documents; anything else is a `permission-denied` storm against the
rules, billed and logged, and contradicts AC-HOM-1 and E2E-08. **First launch
with no network:** `assets/seed/seed_v1.json` is read only when a warm query returns empty *and*
`metadata.isFromCache` is true; it renders as content, is never written to Firestore, and carries a
build date so a stale seed is visible. **Honesty:** `isFromCache` drives `OfflineChip` ("Showing saved
copy"), `hasPendingWrites` the pending tick on favourites and profile edits. **Never optimistic:**
registration, OTP, admin decisions, role changes and deletion go through callables and require
connectivity, surfacing `OfflineFailure` with a retry. **Images:** `cached_network_image` with
`memCacheWidth`/`memCacheHeight` from `PerfPolicy.galleryThumbPx` at every call site; a 3000×2000 JPEG
decodes to 24 MB.

## 11. Localisation

Three languages: `en`, `ur` (RTL, Nastaliq), `ur_Latn` (LTR, Roman Urdu). Two facts drive everything
(research §E): **Flutter treats `ur` as RTL**, so `ur_Latn` inherits RTL and renders backwards; and
**CLDR has no `ur_Latn` data**, so `GlobalMaterialLocalizations` and any `DateFormat(…,'ur_Latn')`
throw. `AppLanguage {en, ur, urLatn}` carries the `Locale`, an `intlLocale` (`en_IN` for both `en` and
`urLatn` — never pass `ur_Latn` to `intl`), a `direction`, and the `users.localePref` code. Two small
mechanisms fix the rest without splitting the `Localizations` tree.

```dart
// Localizations resolves ONE delegate per type and the FIRST supporting one wins, so listing this
// before GlobalWidgetsLocalizations.delegate is what forces LTR for ur_Latn. It supports nothing
// else, so plain `ur` still gets RTL from the global delegate.
class AgqWidgetsLocalizations extends DefaultWidgetsLocalizations {
  const AgqWidgetsLocalizations();
  @override TextDirection get textDirection => TextDirection.ltr;
}
class AgqWidgetsLocalizationsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const AgqWidgetsLocalizationsDelegate();
  @override bool isSupported(Locale l) => l.languageCode == 'ur' && l.scriptCode == 'Latn';
  @override Future<WidgetsLocalizations> load(Locale l) =>
      SynchronousFuture<WidgetsLocalizations>(const AgqWidgetsLocalizations());
  @override bool shouldReload(AgqWidgetsLocalizationsDelegate old) => false;
}
/// Wraps a delegate that has no CLDR data for [from] so it loads [to] instead, while the app's real
/// locale stays ur_Latn for our own ARB lookups. Keeps Material dialogs, date pickers and semantics
/// alive under Roman Urdu.
class RemapLocale<T> extends LocalizationsDelegate<T> {
  const RemapLocale(this._inner, {required this.from, required this.to});
  final LocalizationsDelegate<T> _inner; final Locale from; final Locale to;
  Locale _map(Locale l) =>
      (l.languageCode == from.languageCode && l.scriptCode == from.scriptCode) ? to : l;
  @override bool isSupported(Locale l) => _inner.isSupported(_map(l));
  @override Future<T> load(Locale l) => _inner.load(_map(l));
  @override bool shouldReload(RemapLocale<T> old) => false;
}
localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
  AgqWidgetsLocalizationsDelegate(),                          // 1. LTR for ur_Latn — must be first
  AppLocalizations.delegate,                                  // 2. our ARB, at the real locale
  RemapLocale(GlobalMaterialLocalizations.delegate,  from: kUrLatn, to: Locale('en', 'IN')),
  RemapLocale(GlobalCupertinoLocalizations.delegate, from: kUrLatn, to: Locale('en', 'IN')),
  GlobalWidgetsLocalizations.delegate],                       // 5. RTL for `ur`
supportedLocales: const [Locale('en'), kUrLatn, Locale('ur')],   // `en` FIRST
locale: ref.watch(localePrefProvider).locale,                    // in-app preference, not device
```

`en` is first so a Hindi-speaking device resolves to English, not Urdu script. No device reports
`ur-Latn`, so Roman Urdu can only be an in-app preference, persisted to `users/{uid}.localePref` **and**
`shared_preferences` so it survives sign-out. `Intl.defaultLocale` follows `AppLanguage.intlLocale`, and
every `DateFormat`/`NumberFormat` is built in `shared/formatters/`, never inline. Firestore content is a
`{en, ur, urLatn}` map resolved by `LocalizedText.resolve(AppLanguage)` with the chain
**en→urLatn→ur, ur→urLatn→en, urLatn→en→ur**; fallback is silent in release, logged in dev.

Rules enforced in `shared/widgets/UrduText`: Nastaliq at 20–26 sp with a `height` measured at runtime by
`nastaliq_metrics.dart` and never below the natural ratio; Naskh under 16 sp; `TextOverflow.fade` +
`maxLines`, **never `ellipsis`** on RTL; never `TextAlign.justify` on Urdu; never `letterSpacing` on
Nastaliq; `EdgeInsetsDirectional`/`AlignmentDirectional`/`TextAlign.start` everywhere. Bidi isolates
(U+2066/2067/2068/2069) apply at the render boundary only and are stripped before any `Uri.parse`,
`tel:`, `wa.me`, UPI string, search token or document id; Latin digits via `toAsciiDigits()`. Subtrees
that must not mirror — the donation QR, the Alam, media transport controls, photographs — get an
explicit `Directionality(textDirection: TextDirection.ltr)`. `app_qps.arb` compiles into the **dev
flavor only**: anything on screen not wrapped in `«»` is a hardcoded string.

## Open questions

1. **Crash reporting.** `firebase_crashlytics` is not on the approved dependency list
   (`docs/15-AI-EXECUTION-CONTRACT.md` §4), so release stack traces are unrecoverable.
   *Recommendation:* add it by ADR before closed testing, consent-gated via
   `users/{uid}/consents/{purposeId}`, `build/symbols/` archived per release.
2. **Server-time calibration source.** §8.2 derives the offset from the token heartbeat write; if that
   write moves off the startup path, calibration must move with it or gain its own callable.
3. **Admin portal placement.** `features/admin/` ships inside the same binary (client decision #3). If
   the admin surface exceeds ~15 screens in Phase 2, revisit as a separate flavor sharing `core/` and
   each feature's `domain/`. Not a Phase 1 change.
