# 08 — Roadmap

> **Status:** Authoritative for **sequence, gates and dates**. It governs what is built on which day,
> what must be true before a day starts (entry gate), what must be demonstrated before it is called
> finished (exit gate), and which clocks belong to Google, Apple and the client rather than to us.
> Scope is fixed by `01-GOALS.md`; behaviour by `02-SPECIFICATION.md`; verification by
> `09-QA-TEST-PLAN.md`. **This file does not define scope** — a task appearing here that is not in the
> specification is a bug in this file. **Day 0 = Monday 10 August 2026.** Every date below is derived
> from that anchor. When reality diverges, edit the dates here in the same session
> (`15-AI-EXECUTION-CONTRACT.md` §8) rather than letting the plan quietly rot.

---

## 0. The one thing to understand before reading further

**We control seven days of work. We do not control the release date.**

The build is code-complete on **Day 7 (Mon 17 Aug 2026)**. The app reaches production around
**Day 18–21 (Fri 28 – Mon 31 Aug 2026)** — not because there are eleven more days of engineering,
but because Google requires **12 testers opted in for 14 *continuous* days** before a personal
developer account may publish to production (`16-RESEARCH-FINDINGS.md` §A5). That clock is started
by uploading a build, not by finishing one. **So we upload on Day 3, with roughly 40% of the app
built**, and run the mandatory fortnight *underneath* the remaining work instead of after it.

Every schedule risk in this document is a variant of one sentence: *someone else's queue is on the
critical path, and the only defence is starting their queue earlier.*

---

## 1. Where we actually are (end of Day 0, in progress)

Honest status at the time of writing, not a plan restated as fact.

| Area | State |
|---|---|
| Toolchain — Flutter | ✅ **3.44.9 stable, Dart 3.12.2**, installed at `C:\dev\flutter` (not on `PATH` for all shells) |
| Toolchain — JDK | ✅ **JDK 17** present (`C:\Program Files\Microsoft\jdk-17*`) and Gradle resolved it for the successful `prodRelease` build. ⚠️ `java` on `PATH` still resolves to **Java 8** and `JAVA_HOME` is unset — set it to 17 so the toolchain does not depend on Gradle's own discovery |
| Toolchain — Android SDK | ✅ **Installed**; platform 36 + build-tools 36 present. A signed `prodRelease` AAB has been produced locally |
| Toolchain — Node | ✅ v24.13.1 locally (fine for CLI/tests). Functions runtime is pinned to **Node 22** in `functions/package.json` `engines`, independent of the local version |
| Toolchain — Firebase CLI | 🔴 Not installed |
| Repo | ✅ Git initialised, two commits (`bcc1bcf`, `fd44d10`), `origin` configured and pushed |
| Flutter scaffold | ✅ `pubspec.yaml` pinned (`sdk ^3.12.2`, `flutter >=3.44.0`), `dev`/`prod` flavors, `compileSdk`/`targetSdk` **36**, JVM 17, R8 + resource shrinking, `l10n.yaml` + three ARB files, `lib/ui/ui.dart` barrel, `lib/theme/tokens/colors.dart`, `bootstrap.dart`, `Env`/`Flavor` |
| Docs written | ✅ `00` `01` `02` `03` `04` `05` `06` `07` **`08`** `09` `10` `11` `12` `13` `14` `15` `16` + `docs/adr/` (16) |
| Docs outstanding | ✅ none |
| `CLAUDE.md` | ✅ **Superseded and reduced to a pointer file** — what the project is, the tone paragraph, and a directive to read `docs/15-AI-EXECUTION-CONTRACT.md` first and then the docs index in `README.md`. It carries no brand token, no access-model claim, no toolchain status and no open question |
| External clocks | 🔴 **None started.** Play account, testers, Firebase billing, email sender, Hosting site — all not begun. This is the single largest risk on the project |

---

## 2. The clocks we do not control

Read this table as the real project plan. The engineering is the easy part.

| # | Clock | Owner | Starts when | Duration | Our mitigation | If it slips |
|---|---|---|---|---|---|---|
| **X1** | **Closed testing: 12 testers × 14 continuous days** (personal Play account) | Google | The closed-track release is **live** and testers have **opted in** — not when we upload | **14 days minimum**, and only while the opted-in count stays ≥ 12 | **Upload on Day 3**, not Day 7. Recruit 12 testers on **Day 0** and confirm each has opted in. Monitor the count daily | Production slips day-for-day. A drop below 12 testers is the worst case — assume it **restarts** the count |
| **X2** | **Play review of each closed-track release** | Google | On upload | Hours to a few days; the **first** release from a brand-new account is the slowest | Upload the Day 3 build even if imperfect; it is a clock-starter, not a demo | Delays X1's start, so delays everything |
| **X3** | **Play identity / developer verification** | Google | On account creation | Days to weeks; requires government ID | Submit on **Day 0**, before writing any code | Nothing can be uploaded at all. This blocks X1 and X2 |
| **X4** | **Production access application review** | Google | After X1 completes and we apply | Not published as an SLA. `UNVERIFIED` — budget **1–7 days** | Apply the same hour X1 completes. Have the store listing, Data safety, IARC rating and reviewer notes **already complete and saved** so the application is not the thing being written that day | Directly extends the release date |
| **X5** | **Play review of the production release** | Google | On promotion to production | Typically ≤ 7 days | Reviewer notes + demo accounts pre-written (`16-RESEARCH-FINDINGS.md` §C, login-walled review) | Extends the release date |
| **X6** | **Apple Developer Program enrolment** ($99/yr) | Apple | On application | `UNVERIFIED` — individual enrolment is usually 1–2 days; an organisation enrolment requiring a D-U-N-S number is materially longer | Start it on Day 0 **only if** iOS is wanted soon; iOS is a **non-goal for Phase 1 release** (`01-GOALS.md` N14). Codemagic's free macOS tier means no Mac is needed | Delays the iOS build only. Does not block Google Play |
| **X7** | **Email sender domain verification** (SPF / DKIM / DMARC) | Client's DNS host | When the records are published | Minutes to **48 h** propagation | Publish records on **Day 0**. Verify with a real send before Day 2's OTP work | OTP email lands in spam or not at all → registration is untestable → Day 2 exit gate fails |
| **X8** | **Firebase Blaze billing attach** | Client | Client's action | Same day | Ask on Day 0. **Not optional and not a cost preference** — on Spark, Cloud Functions do not exist at all (`16` A7b) and a new Storage bucket cannot be created (`16` A7, A7c). That removes registration, OTP, admin approval, every email, every push notification, account deletion and all photographs. Blaze *retains* the same free allowances; expected real cost ₹0. See [ADR-0016](adr/0016-blaze-plan-is-required-not-optional.md) | **The entire server tier, from Day 1.** Not just Gallery — there is no way to create an account, and no account-deletion path, so the app is Play-ineligible (A3) |
| **X9** | **Client-supplied content** (events, nohas, gallery, committee, donation QR, about text) | Client | Client's action | Days–weeks, realistically | Build against respectful placeholders from Day 1; content is a **Day 7 seeding task**, not a dependency of any feature | The app ships empty. Functionally fine, practically fatal to adoption |
| **X10** | **`targetSdk 36` mandate** | Google | Fixed date | **31 Aug 2026** (extendable to 1 Nov via Play Console → Policy status) | Already satisfied — `targetSdk = 36` is in the first commit | Would block all uploads. Not a live risk for us |
| **X11** | **Android developer verification** | Google | Fixed date | **30 Sep 2026** | Covered by X3 | Global removal risk |

**Compounding, not additive:** X3 → X2 → X1 → X4 → X5 is a chain, and only X1's fourteen days are
predictable. A two-day delay in X3 costs two days at the far end.

---

## 3. Timeline

```
        Day  0   1   2   3   4   5   6   7   8   9  10  11  12  13  14  15  16  17  18  19  20  21
    Aug 2026 10  11  12  13  14  15  16  17  18  19  20  21  22  23  24  25  26  27  28  29  30  31
             Mon Tue Wed Thu Fri Sat Sun Mon Tue Wed Thu Fri Sat Sun Mon Tue Wed Thu Fri Sat Sun Mon

 WE CONTROL
  Build      ███████████████████████████████████  code-complete Day 7
  Fix/polish                                     ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
  Store prep                             ███████

 GOOGLE CONTROLS
  Identity   ▓▓▓▓▓▓▓▓▓▓▓ X3 (days–weeks, started Day 0)
  Rel review         ▓▓▓ X2
  14-day test            ●━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●  X1  ≥12 testers, continuous
                     upload Day 3                        earliest complete ~Day 17
  Prod access                                                        ▓▓▓ X4 (1–7 d, UNVERIFIED)
  Prod review                                                          ▓▓▓ X5
  RELEASE                                                                ★ Day 18–21 target
```

| Milestone | Day | Date | Confidence |
|---|---|---|---|
| External clocks started (Play, Firebase, email, testers) | 0 | Mon 10 Aug | Ours — do it |
| First build on the closed track, **X1 clock running** | 3 | Thu 13 Aug | **The single most important date in this document** |
| Code-complete: every Phase 1 feature built and tested | 7 | Mon 17 Aug | High if Day 0 gates hold |
| Release candidate signed, store listing complete | 7 | Mon 17 Aug | High |
| 14-day closed test completes | ~17 | ~Thu 27 Aug | Depends on X2 start and tester discipline |
| Production access granted (X4) | ~18–20 | 28–30 Aug | Google's queue |
| **Production release, staged rollout begins** | **18–21** | **28–31 Aug** | **Target.** Realistic worst case **Day 24–28 (3–7 Sep)** if X2 takes 3 days and X4 takes its full week |

**Slip arithmetic, stated plainly:** the Day 18–21 target assumes X1 starts on Day 3 or 4. If the
first Play review (X2) takes three days, X1 starts on Day 6 and completes on Day 20; add a
five-day X4 and the release is Day 25 (4 Sep). *Nothing in the engineering plan changes this.* The
only lever is uploading earlier, which is why Day 3's exit gate is the hardest gate in the project.

---

## 4. Day-by-day

Convention: **Entry gate** must be true before the day starts. **Exit gate** items must be
*observed*, not assumed (`15-AI-EXECUTION-CONTRACT.md` §5 — "say plainly what you did not run").
Every day ends with `CHANGELOG.md` `## [Unreleased]` updated and this file's status refreshed.

---

### Day 0 — start the clocks, then set up (Mon 10 Aug)

**Entry gate:** none. This is the start.

**Tasks — external, do these FIRST, in this order**

- [ ] Create the **Google Play developer account** (personal, ₹/$25 one-off) and submit identity
      verification (**X3**, `16-RESEARCH-FINDINGS.md` §A2). Nothing else on this list unblocks it.
- [ ] Recruit **12 testers** from the community. Collect the **Google-account email** of each into a
      **Google Group** (a group is editable without republishing the track, an email list is not).
      Confirm each person will *stay* opted in for a fortnight — this is a social task, not a
      technical one, and it is the most common cause of a failed first release.
- [ ] Create Firebase projects **`anjuman-dev`** and **`anjuman-prod`**, Firestore **Standard
      edition**, location **`asia-south1` (Mumbai)** (§G residency, §D latency). *Location is
      permanent — get it right the first time.*
- [ ] Client attaches **Blaze billing** to both projects (**X8**; Storage is impossible on Spark).
- [ ] Set **Cloud Billing budget alerts at $5 and $20** on both projects. Firebase has no hard spend
      cap; this is the only brake that exists.
- [ ] Choose the email provider (**Brevo** 300/day free, or **Resend** 3,000/mo free) and publish
      **SPF, DKIM and DMARC** for a dedicated **sub**domain (**X7**). Send one real test email and
      confirm it lands in a Gmail inbox, not spam.
- [ ] Stand up the **Firebase Hosting** site on the free `*.web.app` domain, serving: privacy policy,
      the **public account-deletion page** (mandatory, `§A3`), `/.well-known/assetlinks.json` and
      `/.well-known/apple-app-site-association`.
- [ ] Nominate the **two reference budget Android devices** and pin them in `09-QA-TEST-PLAN.md` §8
      (resolves `01-GOALS.md` Q2). Every performance number in `01-GOALS.md` G13 is meaningless until
      this is a specific phone on a specific desk.
- [ ] Collect from the client: **donation QR image, UPI ID, payee name, society/trust registration
      number** (`00-VISION.md` V2 — the donation screen is non-compliant without the registered name
      and number on it).

**Tasks — toolchain**

- [x] Flutter **3.44.9** / Dart **3.12.2** installed.
- [x] Install the **Android SDK**: platform **36**, build-tools 36, platform-tools, cmdline-tools.
      Set `ANDROID_HOME`; run `flutter doctor --android-licenses`. ✅ *Installed; a signed
      `prodRelease` AAB has been produced locally.*
- [ ] Set `JAVA_HOME` to the JDK 17 install and put its `bin` ahead of the Java 8 on `PATH`.
- [ ] Install the **Firebase CLI**; `firebase login`; download the Emulator Suite
      (Auth 9099 · Firestore 8080 · Storage 9199 · Functions 5001 · UI 4000).
- [ ] `flutter doctor -v` clean for Android. iOS toolchain is not required (Codemagic).

**Tasks — documentation and repo**

- [x] Finish the documentation set: `11-RELEASE-PLAYBOOK.md`, `12-PRIVACY-COMPLIANCE.md`,
      `13-CONTENT-GUIDE.md`, `14-ADMIN-GUIDE.md`, and the first ADRs
      (tiered access · faux-3D · own mailer · no second DB · 18+ gate · email-only auth).
- [x] **Supersede the stale blocks in `CLAUDE.md`**: the resolved auth open question, and the
      "Flutter not installed / not scaffolded" claims. A stale `CLAUDE.md` actively misleads the next
      agent, which is the exact failure mode `15-AI-EXECUTION-CONTRACT.md` exists to prevent.
- [x] Add the git remote (`Kaif0333/ANJUMAN-GULZAR-E-QASMI-App`) and push.
- [x] CI: `.github/workflows/ci.yml` — `flutter analyze`, `dart format --set-exit-if-changed .`,
      `flutter test`, `tool/check_layers.dart`, `tool/check_material_imports.dart`, token grep.
      Linux runners, Flutter pinned to **3.44.9**. *(The three `tool/` checks land on Day 1 — see
      the Day-1 task below; until then `ci.yml` runs the inline Material-barrel grep only.)*

**Exit gate**

- [ ] Play account created, identity verification **submitted** (not merely started)
- [ ] ≥ 12 tester emails collected in a Google Group
- [ ] Both Firebase projects exist in `asia-south1`, on Blaze, with $5/$20 budget alerts live
- [ ] One real email delivered to a Gmail inbox from the verified sender subdomain
- [ ] Hosting site reachable; deletion URL returns 200
- [ ] `flutter analyze` → **0 issues**; `flutter test` → green
- [ ] `flutter build apk --debug --flavor dev` succeeds (proves the Android SDK is genuinely working)
- [ ] Repo pushed; CI green on the first run

---

### Day 1 — the design system, in code (Tue 11 Aug)

**Entry gate:** Day 0 exit gate met. At least one reference device visible in `flutter devices`.

**Tasks**

- [ ] `lib/theme/tokens/` — `colors` (extend the existing file), `spacing`, `radii`, `type`,
      `durations`, `curves`, `springs`; `agq_tokens.dart` as a `ThemeExtension<AGQTokens>`;
      `app_theme.dart` (dark only). Values come from `06-DESIGN-SYSTEM.md` and `07-MOTION-3D-SPEC.md`
      — **no literal may be invented here.**
- [ ] Bundle the **four** families, all SIL OFL 1.1 (`06-DESIGN-SYSTEM.md` §9.1, ADR-0014):
      **Inter Variable** (Latin UI chrome + every numeral) and **Noto Naskh Arabic** (Urdu UI chrome
      below 16 sp) in the **base APK**; **Gulzar** (Nastaliq + matching Latin) and
      **Noto Nastaliq Urdu** (`fontFamilyFallback` only) in an **on-demand Play Asset Pack** — the
      largest single size win available (`16-RESEARCH-FINDINGS.md` §E). Register the licences via
      `LicenseRegistry.addLicense()`. **Never** `google_fonts` runtime fetch.
- [ ] `lib/theme/nastaliq_metrics.dart` — measure the **natural line-height ratio** at runtime with
      `TextPainter.preferredLineHeight / fontSize` and record the measured number in
      `06-DESIGN-SYSTEM.md`. Never hardcode a ratio from a blog; never set `height` below it
      (resolves `16-RESEARCH-FINDINGS.md` unresolved item 7).
- [ ] `lib/shared/widgets/` — `AgqButton`, `AgqCard`, `SanadFrame`, `AgqSkeleton` (**pulse**, never
      shimmer), `OfflineChip`, `EmptyState`, `ErrorState`, `UrduText`, `LtrIsolate`, `AlamMark`.
- [ ] The three fragment shaders — silver Alam sweep, grain + vignette, crimson bloom. Every one
      guarded with `#ifdef IMPELLER_TARGET_OPENGLES { uv.y = 1.0 - uv.y; }`, bound **by name**
      (`getUniformFloat`), `mediump` intermediates, **small rects only, never full-screen**.
- [ ] `lib/app/startup/shader_precache.dart` — compile every `FragmentProgram` during splash and
      hold one `FragmentShader` instance for the app's life (`--cache-sksl` is dead under Impeller).
- [ ] `lib/core/perf/` — `DeviceTier` (A/B/C from `sdkInt` + core count), `Perf` scope,
      `PerfWatchdog` (`SchedulerBinding.addTimingsCallback`, **permanent** demotion under sustained
      jank). `lib/core/motion/motion.dart` reading `MediaQuery.disableAnimationsOf` and zeroing
      **spatial** motion only.
- [ ] `tool/check_layers.dart` (layer/dependency rules **and** the no-unbounded-`snapshots()` rule),
      `tool/check_material_imports.dart` (allow-list `lib/ui/ui.dart` + `lib/theme/**`) and
      `tool/check_tokens.dart` (raw hex · `Duration(` · `Cubic(` · `Curves.` · non-directional
      `EdgeInsets`/`Alignment` · `gl_FragCoord` · hardcoded user-facing strings, outside `lib/theme/`
      and `lib/l10n/`) — all three plain Dart, all three wired into CI.
- [ ] 5–8 **alchemist** goldens over design-system primitives only.

**Exit gate**

- [ ] Measured Nastaliq ratio written into `06-DESIGN-SYSTEM.md`
- [ ] All three shaders screenshotted on the reference device on **both** the Vulkan and the forced
      **GLES** path, and the pairs match (a vertically mirrored sheen is the signature failure)
- [ ] `GT-` goldens green in CI; `flutter analyze` 0; layer + Material-barrel checks pass
- [ ] A `--profile` frame-timing **baseline** captured on the reference device and recorded — later
      days are compared against this number, so it must exist before there is anything to regress

---

### Day 2 — auth, enrollment and the backend spine (Wed 12 Aug)

**Entry gate:** Day 1 exit gate met. Email sender verified (X7). Blaze active (X8).

**Tasks**

- [ ] Onboarding: splash (Alam trim-path draw-on) → welcome → **language chooser rendered
      simultaneously in all three scripts** → three slides. **Do not ask for notification permission
      here** — Android 13+ never re-prompts after a refusal.
- [ ] Register / login / OTP screens. **Email + password only** (`01-GOALS.md` N9 — adding any social
      login makes Sign in with Apple mandatory).
- [ ] Firebase wiring: `firebase_options_dev.dart`, Firestore `CACHE_SIZE_UNLIMITED`, **App Check in
      monitoring mode** (never enforce on day one; flip after 1–2 clean weeks).
- [ ] Cloud Functions v2 / Node 22 / TypeScript: `submitRegistration`, `verifyOtp`,
      `resendOtp` (rate-limited), `sendMail`. `otp_verifications/{email}` and `mail/{id}` are
      **server-only** — no client rule grants them anything.
- [ ] `phoneIndex/{e164}` and `emailIndex/{emailLower}` uniqueness sentinels written transactionally.
- [ ] **Claim propagation:** Functions write `users/{uid}/private/meta.refreshTime`; the client keeps
      a `snapshots()` listener on that document and calls `getIdToken(true)` when it changes. Mirror
      roles into `/roles/{uid}` for Security Rules to `get()`. Without both, an approved member waits
      up to an hour (`16-RESEARCH-FINDINGS.md` §D; `01-GOALS.md` G5).
- [ ] `go_router` redirect guards for the five states: `unauthenticated → otpPending →
      applicationPending → (rejected | approved)`, plus the `admin` claim.
- [ ] `firestore.rules`, `storage.rules`, `firestore.indexes.json` v1 — **default deny**, two read
      tiers (`nohas/**` + `gallery_albums/**` for any verified account; everything else
      `approved == true`).
- [ ] `RT-` rules tests for all five personas; `FN-` Functions tests.

**Exit gate**

- [ ] `firebase emulators:exec --only firestore,storage "npm --prefix test/rules test"` → **entire
      `RT-` matrix green**. This is the highest-value suite in the project and gates deployment.
- [ ] On a real device: register → OTP email received in < 60 s → verify → account lands in
      `applicationPending` with `users/{uid}` and `applications/{uid}` written correctly
- [ ] Duplicate email and duplicate phone are both rejected by the sentinels
- [ ] App Check reporting in **monitoring** mode in the console

---

### Day 3 — the pending experience, Nohas, Gallery → **UPLOAD** (Thu 13 Aug)

> **The most important day in the plan.** The exit gate starts a fourteen-day clock we cannot
> shorten. Build order is deliberate: the two tiers a *pending* member lives in are built **before**
> anything gated, so the upload is a genuinely usable app rather than a placeholder.

**Entry gate:** Day 2 exit gate met. Play identity verification **complete** (X3) — without it there
is no track to upload to. Keystore generated, backed up **offline twice**, and base64'd into CI
secrets.

**Tasks**

- [ ] **Pending state, designed first:** the application status card with the breathing ember —
      **the app's one permitted infinite animation**, 6 s cycle — the submission date, plain-language
      reassurance. **No spinner, no percentage, no fake ETA.**
- [ ] Locked destinations stay **visible** in the nav with a quiet lock glyph; tapping opens the
      respectful bottom sheet (what the feature is, that approval is pending, the status). **Never an
      error, never a wall, never a dead end.**
- [ ] Rejection: reason (if the admin gave one) + a **Re-apply** path. Never terminal.
- [ ] The approval reveal — one silver wipe across the Alam, one haptic, staggered unlock of the
      locked destinations. **Plays once, ever**, and is gated behind a persisted flag.
- [ ] **Noha Library:** list streams `nohas` only (never `nohaBodies`); search across `searchTokens[]`
      in all three scripts; the reader's Urdu⇄Roman **cross-fade in place** (never a page swap — the
      reader keeps their line); favourites (`users/{uid}/favorites/{nohaId}`); offline. **Copy and
      Share buttons instead of character selection** — RTL Nastaliq text selection is the least-tested
      path in Flutter.
- [ ] **Gallery:** albums, parallax grid, shared-element viewer, the three item types
      (`photo` | `youtube` | `link`). YouTube = thumbnail from `img.youtube.com/vi/{id}/hqdefault.jpg`
      → `url_launcher` into the YouTube app. No WebView, no embedded player.
- [ ] Build and sign the release AAB, **upload to the closed track, publish, invite the Google Group,
      and confirm testers actually opt in.**

**Exit gate — hard, non-negotiable**

- [ ] The closed-track release is **live** in Play Console, not "in review"
- [ ] **≥ 12 testers have opted in** and Play Console shows the 14-day counter running
- [ ] A pending account on a real device can read, search, favourite and go offline with the whole
      Noha Library and Gallery, and every locked destination opens the sheet — **zero error screens**
- [ ] `RT-` matrix still green (the pending persona's allow/deny set is the point of the tier)

*If this gate is not met today, nothing later matters — the release date moves day for day. If the
build is not perfect, upload it anyway: it is a clock-starter, not a demo.*

---

### Day 4 — the approved-tier surface (Fri 14 Aug)

**Entry gate:** Day 3 exit gate met, X1 counter confirmed running.

**Tasks**

- [ ] **Home:** "Today's Majlis" pinned to the top during the azadari season, live countdown,
      parallax hero, automatic day-by-day schedule between 1 Muharram and 8 Rabi-ul-Awwal.
- [ ] **Majalis & Events:** list, detail, the **scroll-scrubbed 3D hero**
      (`SliverPersistentHeader.shrinkOffset` → `controller.value`, never `forward()`), perspective
      cover-flow (`Matrix4..setEntry(3,2,0.0005–0.0012)`), map deep link, share
      (`sharePositionOrigin` is **required** or iOS 26 crashes).
- [ ] Time correctness: UTC `Timestamp` + `tzId` + server-computed `localDayKey` on the **04:00
      venue-local** community-day boundary; `crossesMidnight`; admin-entered `hijri{}` is truth,
      calculated is a visibly-marked "approx." hint; one global `config/calendar.hijriOffsetDays`.
- [ ] Announcements · Donation (static QR asset + copyable UPI ID + legal name + registration number;
      **no `upi://pay` link, no SDK, unlocks nothing**) · Committee (tel / WhatsApp, probing the
      `whatsapp://` scheme, hiding the button when absent) · About / Settings.
- [ ] The dedicated **3D Alam route** — opaque, full-screen, tier-gated **off** on tier C (60–150 MB
      RAM while open). Never in a list, never behind a tab.
- [ ] **Global search** across events, nohas, announcements and committee, tokenised across all three
      scripts.

**Exit gate**

- [ ] The hard-night fixture set passes: Shab-e-Ashur (23:00→04:00), Ashura + Sham-e-Ghareeban on one
      Gregorian date but two Hijri days, Chehlum (`01-GOALS.md` G4)
- [ ] Every new screen has a designed **loading, empty, error and offline** state — a spinner alone is
      not a state
- [ ] Frame timings on the reference device still inside the Day 1 baseline; the 3D route is
      confirmed unreachable on tier C

---

### Day 5 — admin portal, notifications, offline (Sat 15 Aug)

**Entry gate:** Day 4 exit gate met.

**Tasks**

- [ ] **Admin portal** end-to-end: application queue → approve / reject with remarks → append-only
      `history[]`, `decidedBy`, `decidedAt`; event, noha, announcement, gallery, committee and config
      CRUD; `setAdminRole` with the **minimum-2-admins** invariant enforced server-side.
- [ ] `decideApplication` writes the claim **and** `/roles/{uid}` **and** `refreshTime`, in that
      transaction. Verify the member's app unlocks in **≤ 10 s**, not an hour.
- [ ] Notifications: FCM multi-device tokens (`users/{uid}/tokens/{token}`), `onEventPublished`,
      `onAnnouncementPublished`, `scheduledEventReminders`, `scheduledTokenCleanup`,
      `admin_notifications` for new applications, the in-app feed, and deep routing from both
      **backgrounded and terminated** states.
- [ ] Ask for `POST_NOTIFICATIONS` **at a moment of value** ("Get reminders for Majalis?") with a
      deep link to system settings after a refusal.
- [ ] Offline: deliberate **cache warming** at startup, the bundled `assets/seed/seed_v1.json` so a
      first launch with no network still shows something, `isFromCache` / `hasPendingWrites` surfaced
      honestly as an offline/stale chip.

**Exit gate**

- [ ] Two-device E2E: admin approves → member's app unlocks in ≤ 10 s → the reveal plays **once**
- [ ] Last-admin demotion is refused by the Function, with a test proving it
- [ ] Publish → notification p95 ≤ 60 s; tap-through correct from terminated **and** backgrounded
- [ ] Fresh install in airplane mode shows seed content, never an error screen

---

### Day 6 — hardening (Sun 16 Aug)

**Entry gate:** every Phase 1 feature exists and is reachable.

**Tasks**

- [ ] Security Rules audit against `05-SECURITY.md`; **OWASP MASVS** pass; the full
      `10-EDGE-CASES.md` register walked end to end.
- [ ] **`L10N-` audit: every screen × `en` / `ur` / `ur_Latn`.** Pseudo-locale build
      (`--dart-define=AGQ_PSEUDO_LOCALE=true`) — anything not wrapped in `«»` is a hardcoded string.
      RTL mirroring checklist: back arrows and chevrons **do** mirror; media controls, the Alam, the
      logo, photographs and **the donation QR** must **not**.
- [ ] `A11Y-`: 200% text scale with zero overflow, ≥48 dp targets, reduce-motion pass, screen reader
      over the auth and pending flows.
- [ ] `PF-`: `flutter drive --profile` on the reference device against the CI thresholds; app size
      measured against the 25 MB budget; `ImageCache` caps per tier.
- [ ] Force-update gate against `config/app.minSupportedVersion`; **account deletion** in-app +
      cascade Function + the public web URL both working.
- [ ] **Merged-manifest audit** — strip any plugin-injected `READ_MEDIA_IMAGES` with
      `tools:node="remove"`; confirm `<queries>` is a sibling of `<application>`; confirm
      `QUERY_ALL_PACKAGES` is absent.

**Exit gate**

- [ ] Zero unbracketed strings in the pseudo-locale build
- [ ] Zero overflow at 200% scale on **every screen in `02 §0.1`**; zero Nastaliq clipping
- [ ] `PF-` thresholds met on the reference device (p50 ≤ 10 ms, p95 ≤ 16 ms, zero frames > 40 ms
      during scroll, RSS < 250 MB, cold start < 2.5 s)
- [ ] Deletion verified end to end, including the cascade and the public URL

---

### Day 7 — release engineering; **code-complete** (Mon 17 Aug)

**Entry gate:** Day 6 exit gate met.

**Tasks**

- [ ] `anjuman-prod` fully configured: rules and indexes deployed, Functions deployed, Storage
      buckets, App Check registered for the **Play App Signing SHA-256** (not just the upload key —
      the #1 cause of "works only on debug").
- [ ] Seed the real content the client has supplied; keep respectful placeholders where they have not.
- [ ] Signed release bundle:
      `flutter build appbundle --release --flavor prod -t lib/main_prod.dart --obfuscate
      --split-debug-info=build/symbols/$VERSION --dart-define-from-file=config/prod.json`.
      **Archive `build/symbols/` per release** — without it, obfuscated crash reports are unreadable
      forever.
- [ ] **Smoke-test the release AAB on a real device.** R8 breaks plugins that debug builds never
      reveal.
- [ ] Store listing: title, descriptions in English, screenshots (three-locale set), feature graphic,
      **IARC questionnaire (target audience 18+ — never children)**, **Data safety** answers exactly
      as enumerated in `16-RESEARCH-FINDINGS.md` §C, privacy policy URL, deletion URL.
- [ ] **Reviewer notes and demo accounts** (`16-RESEARCH-FINDINGS.md` §C): a permanent
      pre-approved reviewer account that never hits the pending wall, **plus** a second pending
      account, **plus** a written explanation of the tiering so the reviewer understands the gate
      rather than filing it as broken. Plus the tax-exempt-donation / Guideline 3.2.2(iv) note.
- [ ] Complete the Play **Financial features** declaration (declare **none**; if in doubt about
      "Crowdfunding", declare and explain — `01-GOALS.md` Q4).
- [ ] iOS build via **Codemagic** free tier if the Apple enrolment (X6) has completed. Otherwise skip
      — iOS is not a Phase 1 release goal.

**Exit gate — the code-complete definition**

- [ ] `flutter analyze` 0 · `dart format` clean · `flutter test` green · `RT-` green · `FN-` green ·
      `E2E-` green · `GT-` green · layer and barrel checks pass
- [ ] Signed prod AAB installs and runs on the reference device; symbols archived
- [ ] Store listing 100% complete and **saved** — so that when X1 completes, applying for production
      access (X4) is one click and not a day's work
- [ ] Everything in `01-GOALS.md` §1–4 has either a passing measurement or an explicit, written
      "not measured, here is why"

---

### Days 8–21 — the fortnight we do not control (Tue 18 Aug – Mon 31 Aug)

No new scope. The rule for these two weeks is: **protect the counter.**

**Daily**

- [ ] Check the **opted-in tester count** in Play Console. If it drops below 12, chase immediately —
      assume a drop restarts the 14 days (`UNVERIFIED`, and the conservative assumption is the only
      safe one).
- [ ] Triage Crashlytics; target ≥ 99.5% crash-free sessions (`01-GOALS.md` G17).
- [ ] Collect tester feedback in one place. Anything that is not a crash, a data-loss bug, a
      policy violation or a blocked flow goes to the Phase 2 backlog (§7), not into this fortnight.
- [ ] At most **one** closed-track release per day. Shipping updates to the track does not restart
      the count; a tester opting out does.

**Set-piece tasks in the window**

| Day | Task |
|---|---|
| 8–9 | Timed run with a real committee member: publish a full trilingual event in ≤ 2 min (`G9`). Fix whatever makes that slow — it is the metric that decides whether the committee keeps using the app |
| 9–10 | Flip **App Check to enforcement** if monitoring metrics are clean for 1–2 weeks |
| 10–12 | Content seeding with the client; the `13-CONTENT-GUIDE.md` templates get their first real use |
| 12–14 | Second full trilingual + 200%-scale pass on the shipped build (not a debug build) |
| ~17 | **X1 completes** → apply for production access (**X4**) the same hour |
| 18–21 | Production release. **Staged rollout 20% → 50% → 100%** over ~48 h, watching Crashlytics and ANR between steps |
| after | Begin the **organisation account transfer** (needs the society/trust registration certificate — `16-RESEARCH-FINDINGS.md` unresolved item 1) |

---

## 5. Blocked on client

Nothing in this table can be unblocked by engineering. Each row names the *specific artefact*
required, because "send us the content" has never once produced content.

| # | What we need, exactly | Needed by | Blocks | If it is late | Status |
|---|---|---|---|---|---|
| **B1** | **Google Play developer account** created in the client's name + government ID submitted for verification | **Day 0** | Everything. No account → no upload → no 14-day clock → no release | Release slips day for day. This is the top risk on the project | 🔴 Not started |
| **B2** | **Firebase Blaze billing** attached to `anjuman-dev` and `anjuman-prod` (a card on the Google Cloud account) | **Day 0** | Cloud Storage entirely (gallery, avatars), Storage rules tests, Functions in prod | Day 1 and Day 3 both stall. Expected real cost ₹0–₹400/month | 🔴 Not started |
| **B3** | **Email sender**: a subdomain we may publish **SPF, DKIM and DMARC** records on (e.g. `mail.<domain>`), plus DNS access to do it | **Day 0** (48 h propagation) | OTP delivery ⇒ registration ⇒ the entire Day 2 exit gate | Day 2 cannot be verified; the Day 3 upload contains an untested auth flow | 🔴 Not started |
| **B4** | **12 testers**, each with a **Google account email**, each willing to install and stay opted in for 14 continuous days | **Day 0**, opted in by **Day 3** | The X1 clock; production access | Direct day-for-day slip. Recruit 15 for a margin of three | 🔴 Not started |
| **B5** | **Donation QR image** (high-resolution PNG), **UPI ID**, **payee name**, and the **registered society/trust number** | **Day 4**, hard by **Day 7** | The donation screen. Without the registered name and number on the same screen we are outside the store guidance we are relying on | Ship the screen behind a "coming soon" empty state rather than with placeholder payment details — **never** a fake UPI ID | 🔴 Not started |
| **B6** | **Content**: upcoming majalis, the noha corpus (Urdu + Roman), gallery albums, committee members with photos and numbers, the About text — all in `{en, ur, urLatn}` per `13-CONTENT-GUIDE.md` | Rolling; seeding on **Day 7** | Nothing technically. Everything practically | The app launches empty and adoption fails quietly. Build against respectful placeholders; never invent a noha title or a committee member | 🔴 Not started |
| **B7** | **Two reference budget Android devices** physically available for profiling | **Day 1** | Every performance claim in `01-GOALS.md` G13–G15; the mandatory GLES shader pass | Performance is asserted rather than measured — which the contract forbids | 🔴 Not started |
| **B8** | **Named grievance contact** and the committee's **decision SLA** (48 h or 72 h) | **Day 6** | The privacy notice (a DPDP obligation, not a courtesy) and the pending-state copy | We would be implying a promise nobody made | 🔴 Not started |
| **B9** | **Membership roll size**, and any existing paper/Excel roll to import | Before launch | `01-GOALS.md` G12's denominator; the first-week experience | G12 becomes directional only; report absolute counts | 🔴 Not started |
| **B10** | **Legal sign-off** on the year-of-birth + 18+ gate for a religious body under DPDP s.9 | Before production | Nothing in code; it is a risk acceptance | Ship as designed and record the acceptance in an ADR | 🔴 Not started |
| **B11** | **Apple Developer Program** enrolment ($99/yr) + App Store Connect API key (`.p8` is downloadable **once**) | Only when iOS is wanted | The iOS build alone | No Play impact. iOS is `01-GOALS.md` N14 | ⚪ Deferred |

---

## 6. Phase 2 backlog

Nothing here is in Phase 1 (`01-GOALS.md` §5 is the binding list). It is recorded so that it is
*deferred* rather than *lost*, and so that no agent quietly builds a piece of it. **Adding any of
these to Phase 1 requires a client decision recorded in `docs/adr/`.** The "retrofit cost" column is
the honest engineering estimate from `00-VISION.md` §7 — it is low almost everywhere **because** of
specific Phase 1 decisions, and those decisions must not be undone.

| # | Capability | Phase 1 affordance that keeps it cheap | Retrofit cost | Trigger to start |
|---|---|---|---|---|
| **P2-1** | **Duas · Ziyarat · Amaal · Tasbeeh** | The `nohas` / `nohaBodies` split is a *general devotional-text* pattern, not a noha-specific one. Same two collections, different root, same `{en, ur, urLatn}` body | **Low**, provided the reader is built as a text-renderer taking a body document, not as "the Noha screen" | Content is sourced and an owner is named |
| **P2-2** | **Qur'an module** | Same reader contract | **Low** engineering, high content/licensing. Qur'anic text is **never** animated, skeletonised or machine-translated | A licensed corpus exists |
| **P2-3** | **Prayer times · Qibla · full Islamic calendar** | `config/calendar` already carries `hijriOffsetDays` and the season bounds; Maghrib is already the day boundary | **Medium** — needs device **location and sensors**, so a new runtime permission and a **new Data safety declaration**. A store-listing event, not a code change. Ship as one release, never piecemeal | Committee asks; budget a store review cycle |
| **P2-4** | **Muharram planner / night-by-night programme** | `events` already model nights explicitly (`crossesMidnight`, `localDayKey`, `hijri.label`); Home already switches to a day-by-day schedule | **Very low** — Phase 1 is most of the data work | Before the 1449 AH season |
| **P2-5** | **Audio archive (noha recitations)** | `gallery_albums/{id}/items.type` is already a discriminator; Storage paths and tiered read rules already separate member-visible from approved-only media | **Low to add, high to run** — the first feature with a real bandwidth bill. This is what the $5/$20 budget alerts exist for | A hosting budget is agreed |
| **P2-6** | **Live streaming** | The YouTube pattern (thumbnail grid → open the YouTube app) extends to a live video with **zero** new ToS surface and zero WebView cost | **Very low**, provided nobody "improves" it into an embedded player. Do not | Any time |
| **P2-7** | **QR attendance** | Deliberately unbuilt. When it comes, attendance is a **subcollection under the event**, never a counter on the event document (write contention during a juloos) | **Low** if that rule is respected. Needs a camera permission + a Data safety change | Physical process is designed first |
| **P2-8** | **Digital membership cards** | `users/{uid}` already holds verified identity, `photoUrl` and `status` | **Low** — a design task, not a data task | Any time after the roll is trustworthy |
| **P2-9** | **Richer profiles / member directory** | `users/{uid}` carries `deceased` and `yearOfBirth`; consent is already **per-purpose** (`users/{uid}/consents/{purposeId}`), so a directory listing is a new purpose ID, not a schema change | **Low — because** consent was unbundled from the start. ⚠️ Constrained by GDPR Art. 9(2)(d): member data must not be disclosed outside the body without consent | Explicit, unbundled consent flow first |
| **P2-10** | **A fourth language** | Every content field is already a `{en, ur, urLatn}` map with a defined fallback chain; every UI string is already in ARB | **Low** for UI, **medium** for content — a fourth key in every content map and an admin who can write it | A community need |
| **P2-11** | **Multi-Anjuman / white-label** | **Honest answer: not free.** Collection roots are not tenant-scoped and rules assume a single organisation | **High.** This is the correct trade — paying a tenancy tax on every rule, query and index for a customer who does not exist would make the shipped product worse | A real second customer, a real contract, and a v2 project |
| **P2-12** | **Payment gateway / in-app donations** | Out on purpose and likely to stay out — the tax-exempt-donations carve-out and Apple 3.2.2(iv) are exactly what let a free app collect funds outside itself with no IAP | Deliberate. A gateway **forfeits** that position and adds PCI-adjacent obligations | A real reason and an ADR |
| **P2-13** | **In-app chat / comments / any UGC** | Out. One-way content is the **single largest store-policy risk reduction available to us**: no moderation system, no reporting flow, no blocking, no CSAE obligations, no abuse queue for volunteers | High, and mostly non-engineering. WhatsApp stays where conversation happens | Effectively never for Phase 2 |
| **P2-14** | **Advanced analytics / funnels / cohorts** | Out. Membership of a Shia organisation is Art. 9 special-category data for EU/UK members and is inconsistent with our "not shared" Data safety answer | Deliberate. Crash reporting for stability only | Effectively never |
| **P2-15** | **Tablet and web layouts** | Not blocked, not designed, not tested, not claimed | Medium | Real demand |
| **P2-16** | **Organisation Play/App Store account, custom domain, iOS release** | Sequencing, not scope. The transfer needs the society/trust registration certificate | Low, but on Google's and Apple's schedule | After the production release lands |

---

## 7. Risk register

| # | Risk | Likelihood | Impact | Mitigation | Owner |
|---|---|---|---|---|---|
| **R1** | Play identity verification (X3) takes more than three days | Medium | Slips the Day 3 upload and therefore the release, day for day | Submit on Day 0, hour one. Keep the ID documents ready before starting the form | Client |
| **R2** | Tester count falls below 12 mid-fortnight | **High** — this is the classic failure | Assume a restart: +14 days | Recruit **15**, not 12. Check the count daily. Give testers one WhatsApp reminder a week, no more | Us + client |
| **R3** | ~~Android SDK still not installed on Day 1~~ **Retired on Day 0** | — | — | The SDK is installed (platform 36 + build-tools 36) and a signed `prodRelease` AAB has been produced locally, which is stronger proof than the Day 0 exit gate asked for | Us |
| **R4** | OTP email lands in spam in India | Medium | Registration appears broken to every tester; feedback becomes noise | Dedicated **subdomain** + SPF/DKIM/DMARC, never the default `firebaseapp.com` sender. Test to a real Gmail before Day 2 ends | Us |
| **R5** | Nastaliq clips or renders wrongly on a real budget device | Medium | Urdu — a third of the product — looks broken | Measure the natural ratio at runtime on Day 1; render the **real shipped strings** (with i'raab, `ئے`, `ﷺ` U+FDFA) on Impeller Android, iOS and a 720p panel before launch | Us |
| **R6** | Shaders render mirrored on the Impeller **GLES** path (budget devices) | Medium | The signature moments break on exactly the devices most members own | `#ifdef IMPELLER_TARGET_OPENGLES` Y-flip guard on every shader; forced-GLES screenshot pair is a Day 1 exit gate | Us |
| **R7** | Reviewer files the pending state as a broken login wall | Medium | Rejection, plus a review cycle | Pre-approved reviewer account **and** a pending account **and** a written explanation of the tiering in the reviewer notes | Us |
| **R8** | Client content never arrives | **High** | The app ships empty | Placeholders are respectful and shippable; `13-CONTENT-GUIDE.md` gives the committee a fill-in-the-blank template rather than a blank page | Client |
| **R9** | Approval takes an hour to reach the member (custom-claim TTL) | Low — mitigated by design | The core promise of the product visibly fails | `refreshTime` listener + `getIdToken(true)` + `/roles/{uid}` rules mirror; verified by a two-device E2E on Day 5 | Us |
| **R10** | R8 breaks a plugin only in the release build | Medium | A crash reaches testers or reviewers | Smoke-test the **release AAB** on a real device on Day 3 and Day 7 — never trust a debug build | Us |
| **R11** | Firestore location or edition chosen wrongly | Low | **Irreversible.** Location cannot be changed after creation | `asia-south1`, Standard edition, checked by a second pair of eyes on Day 0 | Us |
| **R12** | Cost surprise (runaway listener, full-resolution images) | Low | Bill shock for an institution that should not have one | Budget alerts at $5/$20 on Day 0; no unbounded `snapshots()` without `limit()`; `memCacheWidth` on every network image | Us |

---

## 8. Open questions

| # | Question | Recommendation |
|---|---|---|
| **R-Q1** | **How long does Google's production-access review (X4) actually take?** Not published as an SLA. `UNVERIFIED` | Budget 1–7 days and have the entire store listing saved before X1 completes, so the application is a single click. Record the real duration here when it happens |
| **R-Q2** | **Does a tester opting out and back in restart the 14-day continuity?** Not documented. `UNVERIFIED` | Assume it does. Treat any drop below 12 as a reset and chase within the hour |
| **R-Q3** | **Is the 1448 AH azadari season still running during the launch window?** On calculated dates the 1 Muharram → 8 Rabi-ul-Awwal window for 1448 ends in late August 2026, which overlaps the release — but Hijri dates here follow **local moon sighting**, so this cannot be computed. `UNVERIFIED` | Ask the committee on Day 0. If any 1448 events remain, Home's season mode ships **live** and must be tested against real data rather than fixtures. `00-VISION.md` §5 targets **1449 AH** as the first full season on the app |
| **R-Q4** | **Do we start Apple enrolment (X6) now or after the Play release?** | **After.** iOS is `01-GOALS.md` N14. Starting it now spends attention on a non-goal during the only week that has a hard deadline |
| **R-Q5** | **Who owns the keystore and the Play account credentials long-term?** `00-VISION.md` §8.6 says the institution must own them, not one volunteer | Document every credential in `11-RELEASE-PLAYBOOK.md` on Day 7 and hand over a sealed copy. Back the keystore up **offline, twice** — losing it means the app can never be updated again |
| **R-Q6** | **What happens if X1 completes but the app has a known blocking bug?** | Do **not** promote. The fortnight is already spent; a bad production release costs more than a two-day delay. Fix, ship to the closed track, then promote |

---

## 9. Change log for this document

| Date | Change |
|---|---|
| 2026-08-10 | Created. Day 0 anchored to Mon 10 Aug 2026; dates derived. Status section reflects the machine's actual state (Flutter 3.44.9 present, Android SDK absent, external clocks not started) |
| 2026-08-10 | Documentation consistency pass (`docs/_audit/RESOLUTIONS.md`). §1 rewritten against `git log` and the working tree — Android SDK installed, two commits pushed, all 17 documents and 16 ADRs written, `CLAUDE.md` superseded (R-001, R-025, R-065, R-066). Day-0 doc/repo/CI tasks ticked. Day-1 font task names all four families and their delivery split (R-007); Day-1 tooling task names all three `tool/check_*.dart` (R-037). R3 retired. Screen count no longer restated here (R-105) |
