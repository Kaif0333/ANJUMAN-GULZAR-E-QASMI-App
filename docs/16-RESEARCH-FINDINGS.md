# 16 — Research Findings (Binding Technical Facts)

> **Status:** Authoritative reference. Compiled 2026-08-10 from three parallel web investigations.
> **Rule:** If any other document, agent, or assumption contradicts a fact in this file, **this file
> wins** unless it is marked `UNVERIFIED`. Do not restate these facts from memory — read them here.
> Anything marked `UNVERIFIED` must be re-checked against the cited source before being relied on.

---

## A. Deadlines and hard blockers

| ID | Fact | Date / Impact | Source |
|---|---|---|---|
| **A1** | Google Play requires **`targetSdk` 36 (Android 16)** for all new apps and updates | **31 Aug 2026** (extension to 1 Nov 2026 via Play Console → Policy status) | [Play target API](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en) |
| **A2** | Android **developer verification** — all Play apps must be registered in Play Console | **30 Sep 2026**, else global removal risk | [Android Developers Blog](https://android-developers.googleblog.com/2026/06/android-developer-verification.html) |
| **A3** | **Account deletion**: in-app path **AND** a public web URL, both required | Enforced since 15 Apr 2024 | [Play account deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en) |
| **A4** | Apple: uploads must be built with **Xcode 26 / iOS 26 SDK** | In force since 28 Apr 2026 | [Apple upcoming requirements](https://developer.apple.com/news/upcoming-requirements/) |
| **A5** | **Personal** Play developer accounts (created after 13 Nov 2023) require **12 testers × 14 continuous days** closed testing before production access. **Organization accounts are exempt.** | ~3 week lead time | [Play closed testing](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) |
| **A6** | **Firebase Extensions shut down 31 Mar 2027.** Cannot install or edit after that date. | Do **not** build on the Trigger Email extension | [Firebase Extensions](https://firebase.google.com/docs/extensions) |
| **A7** | **Cloud Storage for Firebase requires the Blaze plan** | Already in force | [Storage FAQ](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024) |
| **A7b** | **Cloud Functions requires the Blaze plan — at any volume, including zero.** The pricing page lists Cloud Functions as *"Not applicable"* under Spark; the no-cost 2M invocations/month allowance exists **only on Blaze**. Verified on the pricing page 2026-08-10. | Blocks the entire server tier: `submitRegistration`, `verifyOtp`, `decideApplication`, `setAdminRole`, `deleteAccount`, every FCM trigger, the mailer. | [Firebase pricing](https://firebase.google.com/pricing) |
| **A7c** | Since **3 Feb 2026**, creating or maintaining a Cloud Storage bucket requires a linked billing account regardless of usage — Firebase now follows standard GCS rules. Only pre-existing *legacy* buckets keep the old 5 GB Spark allowance. | Confirms A7 for any project we create now. | [Firebase pricing](https://firebase.google.com/pricing) · [functions-samples #1001](https://github.com/firebase/functions-samples/discussions/1001) |
| **A8** | India **DPDP Act** substantive obligations commence | **14 May 2027** | [PIB DPDP Rules 2025](https://static.pib.gov.in/WriteReadData/specificdocs/documents/2025/nov/doc20251117695301.pdf) |

**Our position:** personal Play account now → transfer to organization later. Therefore **A5 applies**:
upload an early build to closed testing on ~Day 3 to start the 14-day clock in parallel with the build.

---

## B. Flutter platform facts

- **Stable: Flutter 3.44 / Dart 3.12** (May 2026). Quarterly cadence; 3.47 in beta as of Aug 2026.
  **Pin 3.44.x in CI. Do not start production on a beta.**
  [Release notes](https://docs.flutter.dev/release/release-notes) · [3.44 blog](https://flutter.dev/blog/whats-new-in-flutter-3-44)
- **Impeller is the only renderer on iOS.** On Android it is default on **API 29+** (Vulkan), falling
  back to Impeller's **OpenGL ES** backend on older/Vulkan-less devices — **not** to Skia. The
  Android opt-out is deprecated. Do not architect around a Skia fallback.
  [Impeller docs](https://docs.flutter.dev/perf/impeller)
  - **Consequence:** budget Indian devices land on the GLES path, which **flips Y when sampling
    textures**. Every shader must guard with `#ifdef IMPELLER_TARGET_OPENGLES { uv.y = 1.0 - uv.y; }`.
  - **Forcing the GLES backend** on a Vulkan-capable device is attempted with
    `<meta-data android:name="io.flutter.embedding.android.ImpellerBackend" android:value="opengles" />`
    (dev flavour manifest only, never prod). **`UNVERIFIED` against the 3.44 engine** — confirm the
    backend actually in use, from the device log line `Using the Impeller rendering backend
    (OpenGLES)`, before trusting the C12 shader pass. A silent fall-through to Vulkan makes the gate
    pass while the Y-flip bug ships.
- **Material and Cupertino are FROZEN in the SDK** (7 Apr 2026) and moving to standalone `material_ui`
  / `cupertino_ui` packages. `package:flutter/material.dart` now emits a deprecation warning.
  **→ All Material imports go behind one `lib/ui/` barrel file** so migration is a one-file change.
  [Code freeze blog](https://flutter.dev/blog/flutters-material-and-cupertino-code-freeze) · [#183615](https://github.com/flutter/flutter/issues/183615)
- **Material 3 Expressive and Liquid Glass are NOT in Flutter** and the team is not accepting
  contributions for them. [#168813](https://github.com/flutter/flutter/issues/168813) · [#170310](https://github.com/flutter/flutter/issues/170310)
- Platform minimums: **iOS deployment target 15.0** (Flutter supports 13, but FlutterFire is trending
  up — set 15 now). **Android `minSdk` 24** (inherited from `flutter.minSdkVersion`; Flutter 3.44's
  default, and above `firebase_auth`'s 23 floor), `compileSdk`/`targetSdk` **36**.
- `appFlavor` constant is available for flavor-aware runtime logic.
- **Merged UI + platform thread** on iOS/Android since 3.29. Raster thread is still separate.

### Fragment shaders — what is and is not supported
- Supported: GLSL 460→100, uniforms `float`/`vec2`/`vec3`/`vec4`/`sampler2D`, two-arg `texture()`,
  `#include <flutter/runtime_effect.glsl>`, `FlutterFragCoord()`, premultiplied `out vec4 fragColor`.
- **Flutter 3.44 adds uniform binding BY NAME** — `shader.getUniformFloat('uTime')`,
  `shader.getImageSampler('uTex')`. Use this; index drift was the old footgun.
- **NOT supported:** vertex shaders, UBO/SSBO, unsigned int/bool uniforms, custom varyings,
  multi-arg `texture()`, sampler types other than `sampler2D`, `TileMode` config (always clamp),
  **dynamic/unbounded loops** (static bounds only). GLSL array literals can crash at runtime.
- Always use `FlutterFragCoord()`, never `gl_FragCoord` (Impeller does not rewrite it).
- **Performance:** cost = `pixels × instructions`. A non-trivial full-screen shader on a 1080×2400
  budget panel costs **6–12 ms** — a blown frame. The same shader on a 240×240 logo is sub-millisecond.
  **Rule: shaders on small rects only. Never full-screen. Never per-list-item.** Tag intermediate math
  `mediump` (Adreno executes it materially faster).
  [Fragment shaders](https://docs.flutter.dev/ui/design/graphics/fragment-shaders) · [Impeller shader optimization](https://github.com/flutter/flutter/blob/main/docs/engine/impeller/docs/shader_optimization.md)
- **`--cache-sksl` is dead** (Skia-only, incompatible with Impeller). Impeller precompiles its
  *built-in* shaders offline, but **our custom `FragmentProgram`s still compile on first use** →
  precache them all during splash and reuse one `FragmentShader` instance forever.

### 3D options — verdict
| Option | Verdict |
|---|---|
| `flutter_scene` | ❌ **Requires Flutter `master` channel.** Not shippable. |
| `three_js` | ❌ Documented **Android crashes** (RGBELoader), broken post-processing |
| `o3d` | ❌ Dead (~800 downloads, 20 months stale) |
| `flutter_unity_widget` | ❌ **+25–60 MB per ABI**, OOM risk, stable release 2 years old |
| `thermion_flutter` (Filament) | ⚠️ Best renderer, but **bus factor 1**, arm64-only, +8–20 MB |
| `model_viewer_plus` / `flutter_3d_controller` | ⚠️ WebView `<model-viewer>`. **60–150 MB RAM** while open. OK for **one dedicated opaque full-screen route**, tier-gated. Never in a list. |
| **Faux-3D: `Matrix4` perspective + shaders + parallax** | ✅ **Ship this.** ~0 KB. |
| Rive | ✅ Runtime MIT, tiny `.riv`. **Editor needs ~$9/seat/mo to export for production.** |
| Lottie | ✅ Use `renderCache: RenderCache.raster`, cap FPS. CPU-heavy for complex comps. |

- **Perspective:** `Matrix4..setEntry(3, 2, k)`. `0.0005` subtle, `0.001` standard card tilt,
  `0.003+` fish-eye/gimmicky. **For azadari stay in 0.0005–0.0012.**
- **Scroll scrub:** `SliverPersistentHeader.build(context, shrinkOffset, _)` is already a layout-driven
  scrub signal. For reusable animations, **assign `controller.value = f(scrollOffset)` — never call
  `forward()`/`animateTo()`** (two competing clocks → lag). Always pass expensive subtrees as
  `AnimatedBuilder(child:)` so they build once.
- **Scroll-linked video scrubbing: not feasible** (30–200 ms per decoder seek on budget Android).
  Image sequences: 36 frames @480×480 ≈ 33 MB decoded — tier-A only.

### Performance budget
- 60 Hz = 16 ms (docs split 8 ms UI + 8 ms raster). **On a Snapdragon 4 Gen 2 / Dimensity 6300 target
  ≤6 ms UI + ≤9 ms raster.** Target a rock-solid 60, not a stuttering 90.
- **`BackdropFilter` = `saveLayer` + backdrop read-back + blur.** Measured **6–9 ms** for one
  full-width blur on mid-tier Android; multiple in a `ListView` measured **~16 ms/frame on Impeller**.
  [#126353](https://github.com/flutter/flutter/issues/126353)
  **Rule: ONE `BackdropFilter` on screen ever (bottom nav), downsampled, flat scrim on tier C.**
- Hidden `saveLayer` sources: `ShaderMask`, `ColorFilter`, group `Opacity`, `Clip.antiAliasWithSaveLayer`,
  `AnimatedSampler`. Never use `Clip.antiAliasWithSaveLayer`.
- **Images:** Flutter's `ImageCache` stores **decoded** bitmaps. A 3000×2000 JPEG = **24 MB RAM**.
  Always set `memCacheWidth`/`memCacheHeight` or wrap in `ResizeImage`. Cap
  `PaintingBinding.instance.imageCache.maximumSizeBytes` per tier.
- **Lists:** always `.builder`; use `itemExtent`/`prototypeItem` when uniform;
  `addAutomaticKeepAlives: false` on media-heavy lists; avoid intrinsics.
- Targets: **p50 ≤ 10 ms, p95 ≤ 16 ms, p99 ≤ 24 ms, zero frames > 40 ms during scroll,
  RSS < 250 MB, cold start < 2.5 s.** Measure with `--profile` on a real budget device; automate via
  `flutter drive` + `TimelineSummary`.
- **Reduce motion:** `MediaQuery.disableAnimationsOf(context)`. Substitute cross-fades for movement —
  vestibular triggers are motion/depth, not opacity. `RepeatingAnimationBuilder(paused: reduced)`.
  **`flutter_animate` has no reduce-motion support; wrap it yourself.**

### Package health warnings
- **`flutter_animate` last commit 25 Nov 2024** (~21 months stale). Flutter Favorite, 930k downloads,
  still works. **Use for leaf entrance polish only — never the core motion system.**
- `animations` (flutter.dev, v2.2.0, May 2026) — ✅ **standardise route transitions here**
  (`OpenContainer`, `SharedAxisTransition`, `FadeThroughTransition`).
- `flutter_shaders` v0.1.3 (Oct 2024, unverified uploader, 1M downloads) — acceptable, ~400 lines,
  vendorable. `AnimatedSampler` forces a per-frame subtree snapshot — never in a list.
- `skeletonizer` v2.1.3 (Mar 2026, healthy) — ✅ use **pulse**, not shimmer (shimmer reads commercial).
- `cached_network_image` v3.4.1 (Aug 2024) — stale cadence but de-facto standard, 2.9M downloads.
- `sliver_tools` — 3 years stale; **prefer framework** (`SliverMainAxisGroup`, `SliverList.list`).
- `infinite_carousel` — superseded by framework `CarouselView.builder` (3.41) + infinite scroll (3.44).
- `scroll_animate` — **dead (404 on pub.dev)**.
- `liquid_glass_renderer` — Impeller-only, "computationally intensive on mobile", 16-shape cap,
  memory spikes. ❌ **Do not ship on budget Android.**

---

## C. Store policy

> **Citation convention.** §C's items are cited **by subsection name** — `16 §C — Permissions`,
> `16 §C — Donations` — never by a number. §C carries no per-item IDs; only **§A** has them (A1–A8).
> A citation of the form "§C8" or "§C10" resolves to nothing and is a defect.

### Donations — the precise position (VERIFIED, favourable)
- **Google Play:** the Payments policy explicitly excludes *"peer-to-peer payments, online auctions,
  and **tax exempt donations**"* from Play Billing.
  [Payments policy](https://support.google.com/googleplay/android-developer/answer/9858738)
- **Apple 3.2.2(iv):** apps raising money for charities *"must be free on the App Store and may only
  collect funds outside of the app, such as via Safari or SMS."* We collect **outside** the app → this
  is the permitted path. **No IAP needed, no Apple "approved nonprofit" status needed** (that is only
  for *in-app* fundraising, which additionally mandates Apple Pay).
  [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **Apple 3.1.1** mentions QR codes only in the context of *unlocking content* — does not apply.

**Mandatory guardrails:**
1. The donation screen unlocks **nothing** — no badge, no tier, no ad-free, no premium content.
2. Wording: "Donate" / "Support" — never "Buy", "Purchase", "Membership fee", "Subscription".
3. **Static QR image + copyable UPI ID text only.** No payment SDK, no WebView checkout, and
   **no `upi://pay` deep link with a prefilled amount**.
4. Show the legal entity name, registration number, and how funds are used on the same screen.
5. Complete the Play **Financial features declaration**, declaring **none**.
   `UNVERIFIED:` whether a passive donation QR falls under "Crowdfunding" — Google's docs do not
   address it. Conservative read: it does not. If in doubt, declare and explain.
6. **Do NOT claim the UPI badge** in Data safety — that is only for NPCI-accredited UPI implementations.
7. Reviewer notes, both stores, stating the tax-exempt-donation exemption / Guideline 3.2.2(iv).

### Sign in with Apple (Guideline 4.8)
Required **only** if the app uses a third-party/social login. The exception is *"Your app **exclusively**
uses your company's own account setup and sign-in systems."*
→ **Email/password only ⇒ Sign in with Apple NOT required.** Adding Google Sign-In breaks this.

### Data safety declarations (our exact set)
Name, Email, Phone, Address, Other info (year of birth), Photos, Device/other IDs (FCM token) —
all **collected, not shared**, purposes: App functionality / Account management.
Plus: "All user data is encrypted in transit" = **Yes**; "Users can request data deletion" = **Yes**
+ paste the deletion web URL. Google actively audits declared vs actual behaviour — keep the form,
the privacy policy, and the app literally consistent.

### Login-walled review (both stores)
- Play: **App content → Sign-in details.** Credentials must be reusable, valid from any location,
  in English, never expiring. If OTP/2FA is used, you must "provide reusable login credentials that
  can bypass these requirements."
- Apple **Guideline 2.1**: valid demo account required in App Review Information.
- **→ Create a permanent, pre-approved reviewer account** (`approved: true`, `emailVerified: true`)
  that never hits the pending wall, **plus** a second pending account and a written explanation of the
  approval gate so the reviewer understands the tiering rather than reporting it as broken.

### Permissions
- **Use the Android Photo Picker; declare ZERO media permissions.** `READ_MEDIA_IMAGES` is only
  allowed when system pickers are insufficient for core functionality; a custom picker UI is *not* a
  valid justification (full enforcement since 28 May 2025). `image_picker` uses the system picker.
  **Audit the merged manifest** and strip plugin-injected media permissions with `tools:node="remove"`.
- `POST_NOTIFICATIONS` (Android 13+): off by default; **we control when the dialog appears**. Ask at a
  moment of value, never at first launch. After a refusal the dialog **never shows again** → deep-link
  to system settings.
- **Never add `QUERY_ALL_PACKAGES`** — restricted permission, will not qualify.
- Content rating: complete the **IARC questionnaire** (mandatory since 15 Jul 2026).
  **Target audience: 18+ / adults.** Do not include children — that triggers Families policy.

---

## D. Firebase

- **Auth email quotas:** password reset **150/day on Spark, 10,000/day on Blaze**; verification
  1,000/day Spark, 100,000/day Blaze. **Account creation rate-limited to 100/hour per IP** — relevant
  if a whole community signs up on one mosque Wi-Fi. [Auth limits](https://firebase.google.com/docs/auth/limits)
- **🔴 Custom claims propagation:** claims reach the client only on new sign-in, on automatic token
  refresh (**ID tokens live 1 hour**), or via `getIdToken(true)`. Payload max **1000 bytes**; claims are
  for access control only, not data storage.
  **→ Required pattern:** when the Function sets the claim, also write `refreshTime:
  serverTimestamp()` to `users/{uid}/private/meta`; the client keeps a `snapshots()` listener on that
  doc and calls `getIdToken(true)` when it changes. **Also mirror roles into `/roles/{uid}` for
  Security Rules to `get()`**, so authorization is immediate rather than up to an hour late.
  **Never authorize from a client-writable field.**
  [Custom claims](https://firebase.google.com/docs/auth/admin/custom-claims)
- **Firestore:** Standard edition (not Enterprise). Billed **per document read**, not per query.
  Rules `get()`/`exists()` are **billed operations** — prefer claims on the hot path. Limit **200
  composite indexes**; commit `firestore.indexes.json`, never click "create index" in prod. Use
  cursors, not offsets (offsets bill for skipped docs).
- **Offline persistence is ON by default on mobile.** Default cache **100 MB**; set
  `CACHE_SIZE_UNLIMITED` (or ~200 MB) for our offline-first requirement. **Offline queries return only
  cached documents — an empty result if nothing is cached.** Persistence does **not** pre-fetch →
  **deliberate cache warming is mandatory**. Use `metadata.isFromCache` / `hasPendingWrites` in the UI.
  The disk cache is **not encrypted by the app** (relies on OS device encryption).
- **Cloud Functions: use v2 (2nd gen), Node 22.** Cold starts 1–3 s light / 3–12 s with
  `firebase-admin` + Firestore. Lazy-require heavy modules inside handlers. Skip `minInstances` at
  launch. Callables carry the ID token and App Check token automatically.
- **App Check:** Android → Play Integrity (10,000 req/day free), Apple → App Attest/DeviceCheck.
  **Enforcement in Functions is NOT automatic** — set `onCall({ enforceAppCheck: true }, …)`.
  **Rollout order: integrate → monitoring mode 1–2 weeks → check metrics → then enforce.** Register
  debug tokens for CI/emulator.
  - Three further App Check behaviours are relied on by `05-SECURITY.md` §7 and are **`UNVERIFIED`**
    here — no primary source has been read for them, and each must be confirmed against Firebase's
    documentation before it is trusted:
    (a) the SDK **caches an App Check token with a TTL of roughly 1 hour**;
    (b) `consumeAppCheckToken: true` on a callable turns its token into a **single-use replay-protected**
    token, which couples client and server — they must ship together;
    (c) `getLimitedUseToken()` is the client call that issues such a token.
    Until each carries a link, do not treat it as a fact. `UNVERIFIED`.
- **Aggregation query billing:** aggregation queries (`count()`, `sum()`, `average()`) are **not**
  billed per matched document — they are billed in index-entry batches. This is why an admin
  dashboard of live counts is affordable and a naive count of a 3,000-member collection (3,000
  document reads) is not. Load-bearing for `02` FR-280 and `AC-ADH-3`.
- **Email provider (verified Aug 2026):** **Brevo 300/day permanent free** (~9,000/mo) or **Resend
  3,000/mo permanent free**. **SendGrid's permanent free plan was retired 27 May 2025** (now $19.95/mo
  after a 60-day trial). Amazon SES is cheapest at scale and has **ap-south-1 (Mumbai)**.
  → **Write our own mailer Cloud Function** (A6). Set up **SPF, DKIM, DMARC**; send from a
  **subdomain**. Do not rely on Firebase Auth's default `firebaseapp.com` sender — it lands in spam in
  India far more often. **Avoid SMS entirely** (India DLT/TRAI registration required).
- **Blaze is not "the paid plan" — it is the free plan plus a card on file.** Blaze *includes* the
  same no-cost allowances (2M function invocations/month, 50K Firestore reads + 20K writes/day, 5 GB
  Storage, FCM entirely free on both plans); you are billed only beyond them. Spark is therefore not
  a cheaper Blaze — for this app it is a **non-functional** Blaze, because Cloud Functions and a new
  Storage bucket are unavailable on it at any volume (A7, A7b, A7c). The card is a liability
  requirement, not a prediction of charges.
- **Realistic cost at 1,000–5,000 users: ₹0–₹400/month, realistically ₹0.** Bill-shock sources:
  a runaway `snapshots()` without `limit()`, uncompressed image uploads (12 MP ≈ 5 MB each),
  full-resolution gallery serving, Cloud Build minutes (120/day free).
  **🔴 Set Cloud Billing budget alerts at $5 and $20 on day one.** Firebase has no hard spend cap.
- **Firebase Dynamic Links shut down 25 Aug 2025.** → Android App Links + iOS Universal Links via
  `go_router`; host `assetlinks.json` and `apple-app-site-association` on Firebase Hosting (which
  serves both correctly). **Include the Play App Signing SHA-256**, not just the upload key — this is
  the #1 cause of "works only on debug".
- Flutter's built-in deep linking is **ON by default since 3.27**.

---

## E. Urdu / RTL / localisation

### Fonts
| Font | Licence | Use |
|---|---|---|
| **Gulzar** | SIL OFL 1.1 | ✅ **Primary.** Nastaliq **with an original matching Latin** — one family sets both Urdu and Roman Urdu coherently |
| **Noto Naskh Arabic** | SIL OFL 1.1 | ✅ **Urdu UI chrome** (buttons, tabs, nav labels, form labels) |
| **Noto Nastaliq Urdu** | SIL OFL 1.1 | ✅ `fontFamilyFallback` |
| **Inter Variable** | SIL OFL 1.1 | ✅ **Latin UI chrome and all numerals.** The only bundled face with a `wght` axis (100–900) and tabular figures (`tnum`); the Latin scale in `06 §9.2` is specified in off-grid variable weights and requires it. Base APK. |
| Mehr Nastaliq Web | CC BY-SA 4.0 | ⚠️ CC is not recommended for fonts; ShareAlike ambiguity. Get written licence first. |
| **Jameel Noori Nastaleeq** | **No published licence** | ❌ **Never bundle.** Unquantified legal risk. |

> The other rows of this table concern **Urdu/Nastaliq** faces only; the **Latin UI face** is specified
> here too, so the table is the complete bundled set — **four families** (`06 §9.1`, ADR-0014).
> Delivery: **base APK** = Inter Variable + Noto Naskh Arabic; **on-demand asset pack** = Gulzar +
> Noto Nastaliq Urdu.

- **Do not use `google_fonts` runtime fetch** — breaks offline use in an imambargah, and is a
  third-party data transfer (a German court found serving Google Fonts from Google's servers without
  consent violated GDPR). Bundle the files. Register OFL via `LicenseRegistry.addLicense()`.
- **Deliver the Nastaliq face via an on-demand Play Asset Pack** — English-only users never download
  it. Biggest single size win. Nastaliq faces are 300 KB–1.5 MB (huge GSUB/GPOS tables).
- **`--tree-shake-icons` does NOT apply to text fonts** — only `IconData` icon fonts.
- Subsetting Nastaliq is **dangerous** (ligature targets look "unused"). If done: `--layout-features='*'`,
  keep U+200C/200D, U+2066–2069, basic Latin — then **diff-render the real Noha corpus** before/after.

### The Nastaliq line-height problem
- **Flutter does not clip text to font vertical metrics** (verified by a Gulzar co-designer). Clipping
  is always caused by: (1) `TextStyle.height` **below the font's natural ratio**, (2) a **fixed-height
  ancestor**, or (3) `TextHeightBehavior(applyHeightToFirstAscent: false, …)`.
- **Measure the ratio at runtime** with `TextPainter.preferredLineHeight / fontSize`; never hardcode a
  value from a blog. **Never set `height` below the measured natural ratio.**
- `TextLeadingDistribution.proportional` (default) for **multi-line Urdu body**;
  **`even` for single-line Nastaliq in bounded containers** (otherwise the glyph floats high).
- **`StrutStyle.forceStrutHeight: true` is a footgun** — use a strut only as a floor, never a ceiling.
- **Never** `TextOverflow.ellipsis` on RTL ([#99736](https://github.com/flutter/flutter/issues/99736)) —
  use `TextOverflow.fade` + `maxLines`. **Never `TextAlign.justify` on Urdu**
  ([#138788](https://github.com/flutter/flutter/issues/138788)). **Never add `letterSpacing` to
  Nastaliq** — it breaks the joined script.
- Avoid Nastaliq in `ListTile`, `Chip`, `Tab`, `AppBar.title`, buttons — all impose heights.

### Sizes
| Role | Script | Size |
|---|---|---|
| Noha lyrics, long Urdu prose | Nastaliq | **22–26** |
| Majlis title, headline | Nastaliq | **22–24** |
| Card body | Nastaliq | **20** (floor 18) |
| **Nav labels, tabs, buttons, chips, form labels, errors** | **Naskh** | **14–16** |
| Phone, dates, times, UPI ID | Latin/Naskh, **LTR-isolated** | 14–16 |

### Locales
- **`ur_Latn` is correct BCP-47** — `ur` carries `Suppress-Script: Arab` in the IANA registry, so
  `ur-Latn` is meaningful. **CLDR has no `ur_Latn` data** → `DateFormat('…','ur_Latn')` **throws**.
- **Flutter treats `ur` as RTL**, so `ur_Latn` would come out RTL. **Fix at the source:** a custom
  `WidgetsLocalizations` delegate returning LTR for `ur_Latn`, listed **before**
  `GlobalWidgetsLocalizations.delegate` (first supporting delegate wins), plus a `RemapLocale` shim
  mapping `ur_Latn → en_IN` for Material/Cupertino/intl.
- **No device reports `ur-Latn`** → Roman Urdu can only ever be an in-app preference. Put `en` first
  in `supportedLocales` so Hindi-speaking users get English, not Urdu script.
- In the `ur_Latn` ARB use explicit **`=0` / `=1` / `other`** plural cases only — never `one`/`few`/`many`.
- **VERIFIED BY RUNNING `flutter gen-l10n` on this project (2026-08-10):** script variants are
  generated into the *language* file, not a file of their own. `app_ur_Latn.arb` produces
  `class AppLocalizationsUrLatn extends AppLocalizationsUr` inside
  `lib/l10n/generated/app_localizations_ur.dart`; there is no `app_localizations_ur_Latn.dart`, and
  its absence is **not** a bug. `lookupAppLocalizations` correctly branches on
  `locale.scriptCode == 'Latn'`, and `isSupported` matches on `languageCode` alone, so `ur_Latn`
  resolves.
  ⚠️ **The consequence is a trap:** because `AppLocalizationsUrLatn` *extends* `AppLocalizationsUr`,
  any key missing from `app_ur_Latn.arb` silently falls back to the **Urdu Arabic script**, not to
  English. A Roman-Urdu reader who cannot read the Arabic script would get an unreadable string.
  Note this differs from our *content* fallback chain (`urLatn → en → ur`, see
  `docs/04-DATA-MODEL.md`), which is deliberate and correct.
  **Mitigation: `app_ur_Latn.arb` must stay 100% complete**, enforced by the ARB key-parity test in
  `docs/09-QA-TEST-PLAN.md`. Treat a missing Roman Urdu key as a build failure, not a warning.
- **Latin digits (0-9) everywhere.** Urdu uses Extended Arabic-Indic U+06F0–06F9 (not U+0660–0669),
  but Indian Urdu speakers are universally schooled in Latin digits, and phone/UPI/OTP require ASCII.
  Eastern digits are bidi class AN (not EN), adding reordering bugs for zero benefit.
  Normalise with a `toAsciiDigits()` helper before **every** URI, query, and Firestore write.

### Bidi
- Use **isolates** U+2066 LRI / U+2067 RLI / U+2068 FSI / U+2069 PDI.
  ⚠️ **`intl`'s `BidiFormatter.wrapWithUnicode` emits the deprecated Unicode-6.2 embeddings
  (LRE/RLE/PDF), not isolates** — write our own helper.
- Isolate: Latin runs inside Urdu, phone numbers (+ `LRM` before a leading `+`), URLs, time ranges,
  UPI IDs, unknown-script user content (`FSI`).
- **Never persist bidi controls to Firestore.** Apply at the render boundary only; `strip()` before
  any `Uri.parse`, `tel:`, `wa.me`, UPI string, search key, or document ID.
- **Do NOT mirror in RTL:** media transport controls and scrubbers, logos/brand marks, photographs,
  checkmarks, clocks, and **the donation QR** (mirroring breaks it). Wrap those subtrees in explicit
  `Directionality(textDirection: TextDirection.ltr, …)`.
- **Do mirror:** back/forward arrows, disclosure chevrons, drawer side, steppers, progress, swipe
  direction, chat alignment.

### Known Flutter issues to test against
[#165368](https://github.com/flutter/flutter/issues/165368) Urdu merging in `BottomNavigationBar` (closed) ·
[#147577](https://github.com/flutter/flutter/issues/147577) Impeller gaps between Arabic characters ·
[#119805](https://github.com/flutter/flutter/issues/119805) Impeller incorrect Arabic ·
[#54529](https://github.com/flutter/flutter/issues/54529) iOS diacritics replaced ·
[#18473](https://github.com/flutter/flutter/issues/18473) line height varies by content language.
**Mandatory:** render the real shipped Urdu strings (with i'raab, `ئے`, `ﷺ` U+FDFA) on Impeller
Android, iOS device, and a 720p device before launch.
**Text selection on RTL Nastaliq is the least-tested path** → for Noha lyrics offer **"Copy" and
"Share" buttons instead of character selection.**

---

## F. Calendar and time

- **The Islamic day begins at MAGHRIB, not midnight.** "Shab-e-Ashur" is the night *after* sunset on
  the Gregorian day whose daytime was the 9th. Getting this wrong shifts every Muharram night event
  by one day.
- **Hijri dates in India follow local moon sighting**, not calculation. Umm al-Qura is the Saudi civil
  calendar (computed for Mecca) and is **structurally wrong** here; tabular algorithms differ again;
  Sunni and Shia committees in the same city can announce different dates.
  **→ Architecture: admin-entered Hijri date is the source of truth. Calculated dates are a hint,
  always visibly marked "approx." One global `hijriOffsetDays` (-2..+2) in `/config/calendar`,
  set after the local announcement, applied to all calculated dates.**
  Also store a free-text label ("Shab-e-Ashur", "Chehlum", "Sham-e-Ghareeban") — that is what people search.
- Packages: `hijri` v3.0.1 (most used, recently updated, unverified uploader) · `hijri_calendar`
  (explicit moon-sighting adjustments but only ~12 likes) · `ummalqura_calendar` ❌ wrong calendar.
  Use [dralshehri/hijridate](https://github.com/dralshehri/hijridate) as a **test oracle**.
- **Azadari season = 1 Muharram → 8 Rabi-ul-Awwal** ("2 months and 8 days"). Key days: 7th (Mehndi of
  Qasim), 8th, **9th night = Shab-e-Ashur (runs 23:00→04:00)**, **10th Ashura** (morning juloos +
  **Sham-e-Ghareeban after Maghrib, which is Islamically the 11th night**), 20 Safar (Arbaeen/Chehlum),
  21 Ramzan (Shahadat of Imam Ali).
  **→ Two events on one Gregorian date can belong to different Hijri days. The model must allow it.**
- **IST = UTC+05:30, no DST since 1945** — but never hardcode the offset (diaspora users).
- **Storage contract:** UTC `Timestamp` + `tzId` (venue, not viewer) + denormalized **`localDayKey`**
  computed on a **04:00 venue-local community-day boundary**, written server-side. This keeps a
  20:00–23:00 majlis "today" until it ends and files an all-night programme under the right evening.
  "Today's majlis" is then a single equality query.
- Display venue time ("8:00 PM IST") for everyone, with the viewer's local time as an optional
  secondary line. Never silently convert.
- **Clock skew is real** on cheap Androids. Never trust `DateTime.now()` for "is it live", ordering,
  or expiry — use `FieldValue.serverTimestamp()` on write and a server-time offset on read.

---

## G. India / privacy compliance

- **DPDP Act 2023 + DPDP Rules 2025** (notified 13 Nov 2025). Three-phase commencement; **substantive
  obligations (notice, consent, security, breach, retention, children, rights) commence 14 May 2027.**
- We are a **Data Fiduciary**, almost certainly **not** a Significant Data Fiduciary.
- **Notice (Rule 3)** must be standalone, plain-language, with an **itemised list** of data collected
  and a specific purpose per item, available in **English or any Eighth Schedule language at the
  principal's option — Urdu is in the Eighth Schedule.** Our trilingual notice is a compliance
  instrument, not a nicety.
- **DPDP has no "legitimate interests" basis.** Consent must be unbundled — separate consents for
  membership record, push notifications, gallery appearance, directory listing. Withdrawal must be as
  easy as granting.
- **Data principal rights** must be built as product features: access (data export), correction,
  **erasure**, grievance redressal (named contact, documented response window), and **nomination**
  (relevant for an elderly membership).
- **Breach:** notify affected principals **and** the Board without delay; **detailed report within 72
  hours**. Clock starts on *awareness*. **→ A pre-written runbook is required; you cannot do this in
  72 h otherwise.**
- **🔴 Children: a "child" is anyone under 18** and verifiable parental consent is required.
  **Religious organisations get NO exemption** (Rule 12 / Fourth Schedule lists only healthcare,
  education, creches, child transport). We collect year of birth ⇒ we have actual knowledge.
  **→ Adopted: year-of-birth only + an 18+ gate; minors recorded as family members on a parent's
  record with name and relation only — no child email, phone or photo. Flag for legal review.**
- **Religious affiliation:** DPDP has **no sensitive-data category** (deliberately dropped). **GDPR
  Art. 9 does** — membership of a Shia organisation *reveals* religious belief.
  **Art. 9(2)(d)** covers not-for-profit religious bodies **on condition that** processing relates
  only to members and **data is not disclosed outside the body without consent**.
  **→ The gallery and the committee directory must stay members-only/authenticated** — which our
  tiered access model already satisfies. Never share the member list. Keep analytics off or
  identifier-free.
- **No Consent Manager is required** for a Data Fiduciary (registration is for entities that *are*
  Consent Managers; ₹2 crore net worth). But keep our own append-only consent records:
  `{purposeId, granted, version, serverTimestamp, locale, noticeVersionHash}`.
- Choose Firestore location **`asia-south1` (Mumbai)** for residency and latency.

---

## H. Platform integration gotchas

- **`url_launcher` needs `<queries>`** in `AndroidManifest.xml` (sibling of `<application>`, not
  inside it) for `https`, `http`, `tel`, `sms`/`smsto`, `mailto`, `geo`, Custom Tabs, plus
  `<package android:name="com.whatsapp"/>` (and `com.whatsapp.w4b`) to *detect* WhatsApp.
  iOS needs `LSApplicationQueriesSchemes`.
- **🔴 `canLaunchUrl('https://wa.me/…')` is NOT a WhatsApp-installed check** — a browser always claims
  https. Probe the **`whatsapp://` custom scheme** instead. If not installed, **hide** the button
  rather than showing a broken one.
- Build `tel:` with `Uri(scheme:'tel', path:…)` — `Uri.parse('tel:+91 98765 43210')` breaks on spaces.
- **`share_plus`:** `SharePlus.instance.share(ShareParams(…))`; the static `Share.share` is deprecated.
  **`sharePositionOrigin` is REQUIRED** — omitting it or passing a zero rect **crashes on iOS 26**
  ([#3685](https://github.com/fluttercommunity/plus_plugins/issues/3685)). Text+image together is
  unreliable (WhatsApp drops the text) — test on WhatsApp specifically.
- **YouTube:** `youtube_player_iframe` (maintained, official IFrame API) is the compliant embed path;
  extracting stream URLs into `video_player` **violates the ToS**. Embedded player min **200×200 px**,
  no autoplay until visible, no overlays conflicting with player UI.
  **→ Chosen approach: thumbnail grid in-app (`img.youtube.com/vi/{id}/hqdefault.jpg`, no API key) →
  tap opens the YouTube app via `url_launcher`.** Zero ToS surface, zero WebView cost.
- **Saving the donation QR: don't.** Use the share sheet — the user picks "Save to Photos" themselves,
  and we need **zero permissions on both platforms**. Bundle the QR as a **local asset** so it works
  offline; allow a remote override from `/config/donation`.
- **Local storage: Isar is unmaintained** ([isar#1581](https://github.com/isar/isar/discussions/1581))
  and original Hive is abandoned. → **Firestore persistence + `shared_preferences`. No second database.**
  (`hive_ce` or `drift` only if full-text search across three scripts is later needed.)
- **FCM on Android — how a `notification` message is drawn when the app is backgrounded or killed**
  (VERIFIED 2026-08-23 by reading the strings of `com.google.firebase.messaging.CommonNotificationBuilder`
  in `firebase-messaging-25.1.1.aar`, the version Gradle resolves for `firebase_messaging` 16.5.0):
  - the SDK reads three `<meta-data>` keys from the merged manifest:
    `com.google.firebase.messaging.default_notification_icon`, `…default_notification_color`,
    `…default_notification_channel_id`;
  - **an adaptive icon is refused** ("Adaptive icons cannot be used in notifications. Ignoring icon
    id") and the SDK falls back to the launcher icon, which Android renders as a white square. The
    small icon must be a plain alpha drawable → `@drawable/ic_notification`;
  - if the message names a channel **the app never created**, the SDK uses the manifest default; if
    that was never created either, it creates `fcm_fallback_notification_channel` labelled
    `fcm_fallback_notification_channel_label` (default "Miscellaneous"). Channels therefore have to
    be created by the app, natively, before the first push → `NotificationChannels.kt`;
  - a **data-only** message (no `notification` block) is handed to the app process and draws
    nothing when that process does not exist. Every community push carries a `notification` block
    (`functions/src/notify.ts` `buildPushMessage`).
  - **`UNVERIFIED` on a device in this session:** end-to-end delivery (trigger → FCM → tray → tap →
    shell) has been verified against the Firestore emulator and widget tests only; the first real
    phone to receive an announcement closes this item.
- **`firebase-functions` v2 Firestore triggers** (verified in `firebase-functions@6.6.0` typings):
  `onDocumentUpdated` does **not** fire on a create. A document created already `published` is a
  write, not an update → `onDocumentWritten`, and `before.exists == false` on a create.

---

## I. Testing

- **Highest-value tests are Firestore + Storage Security Rules tests** — rules are the *only* real
  authorization boundary, and a mistake exposes every member's phone number and address.
  `@firebase/rules-unit-testing` v5 + emulator; write allow/deny pairs for: unauthenticated,
  authenticated-unverified, **verified-but-pending** (must read Nohas + Gallery, must be denied
  everything else), approved member, admin. **Gate deployment on these passing.**
- **Firebase must be injected, not called statically** — `fake_cloud_firestore` +
  `firebase_auth_mocks` require a repository layer. This is the highest-leverage architectural
  decision for testability.
- **Goldens: `golden_toolkit` is discontinued → use `alchemist`**, which renders CI goldens with the
  Ahem font so they are byte-identical across OSes. 5–10 goldens max, design-system primitives only.
- `flutter drive --profile` + `TimelineSummary` → `average_frame_build_time_millis`,
  `missed_frame_build_budget_count`. Put thresholds in CI or the numbers rot.
- **Pseudo-locale build** (`app_qps.arb`, 40% longer, RTL-marked, bracketed) is the single
  highest-value l10n test — anything not wrapped in `«»` on screen is a hardcoded string.
- Not worth it here: Firebase Test Lab matrices, Patrol/Maestro, mutation testing, coverage gates.

---

## J. CI/CD

- **Android on GitHub Actions** (Linux runners, effectively free). **iOS on Codemagic free tier**
  (500 macOS M2 min/month ≈ 25–40 builds) — **no Mac required**; needs an Apple Developer membership
  ($99/yr) + an App Store Connect API key (Issuer ID, Key ID, `.p8` — downloadable **once**).
- Keystore: base64 into CI secrets, decode at build time, **never commit**. Back it up offline twice.
- `flutter build appbundle --release --flavor prod --target lib/main_prod.dart --obfuscate
  --split-debug-info=build/symbols/$VERSION --dart-define-from-file=config/prod.json`
- **Archive `build/symbols/` per release** — without it, obfuscated crash reports are unreadable forever.
- **`--dart-define` is NOT a secret store** (values are recoverable from the binary). Firebase client
  config is public by design; its security comes from Rules + App Check.
- R8 is on by default; Firebase ships its own consumer rules. **Always smoke-test the release AAB on a
  real device** — aggressive shrinking breaks plugins that debug builds never reveal.
- Expected size: a Flutter + Firebase app of this scope lands **12–20 MB** download from an AAB.

---

## Unresolved / to verify before launch

1. Whether a **religious trust/society registration certificate** is on Google's accepted India
   organization-verification document list (needed for the later org transfer).
2. Whether a passive donation QR falls inside Play's **"Crowdfunding"** financial-features category.
3. Whether Firebase's new-bucket free tier is available in **`asia-south1`**.
4. `hijri` v3.x — whether it still exposes a moon-sighting **adjustments** API.
5. Google Cloud Translation **`romanizeText`** support for `ur` (for admin Roman-Urdu drafting).
6. Legal review of the **year-of-birth + 18-plus gate** against DPDP s.9 for a religious body.
7. Exact **natural line-height ratio** of the shipped Gulzar/Noto Nastaliq faces — must be measured.
8. **(§G)** The **DPDP statutory section map and penalty bands** as used in `12-PRIVACY-COMPLIANCE.md`
   — the section numbers (s.2(f), s.2(i), s.6(4), s.7, s.8(7), s.9, s.10–s.14, Rule 9) and the
   ₹250/200/200/50 crore bands are the author's reading, **`UNVERIFIED`**, pending the legal review
   in `02` OQ-7. Only the §G items above are verified against a primary source; none of `12`'s
   citations may be quoted in a published notice until this is closed.
9. **(§D)** Whether **Firebase Auth and FCM are operated by Google outside India** — asserted in
   `12 §2` and in `12`'s sub-processor table, **`UNVERIFIED`**. Confirm the current sub-processor
   list with Google before publication. The conservative wording stands either way: never claim that
   all data stays in India.
10. **(§B)** Whether the `io.flutter.embedding.android.ImpellerBackend` = `opengles` meta-data key
    actually forces the GLES backend on the **3.44** engine — **`UNVERIFIED`**. The forced-GLES
    shader pass (C12) is only meaningful once the device log confirms the backend in use.
11. **(§D)** The three **App Check** behaviours relied on by `05 §7` — the ~1 h token cache TTL,
    `consumeAppCheckToken: true` replay protection, and `getLimitedUseToken()` — **`UNVERIFIED`**;
    each needs a documentation link before it is trusted, because (b) couples client and server
    releases.
12. **(§D)** A primary-source link for **aggregation-query billing** (`count()`/`sum()`/`average()`
    billed in index-entry batches rather than per matched document). The rule is recorded in §D
    because `02` FR-280 and `AC-ADH-3` rest on it; the citation is still outstanding.

---

## K. Organisation identity — RESOLVED (client-confirmed 2026-08-12)

The initial research assumed a different, older Anjuman; the client corrected it. These are the
verified identity facts, supplied directly by the client in conversation on 2026-08-12:

| Fact | Value | Note |
|---|---|---|
| Name | **Anjuman Gulzar E Qasimi** | Exact display form confirmed by the client 2026-08-12: capital E, spaces (no hyphens), "Qasimi" with the i. An earlier message in the same session said "Qasmi"; the contradiction was put back to the client explicitly and **"Anjuman Gulzar E Qasimi" is the final answer**. Urdu form is the logo's own: «انجمن گلزار قاسمی». Internal identifiers (`applicationId org.anjumangulzareqasmi.app`, Dart package `anjuman_gulzar_e_qasmi`, the GitHub repo name, the client requirements filename) deliberately keep the old romanisation — they are never user-visible and renaming them is pure risk. |
| City | **Allahabad / Prayagraj**, Uttar Pradesh | Both names accepted by the client. Brand copy and the identity line use *Allahabad*; formal/legal text may use *Prayagraj (Allahabad)*. |
| Established | **2024** | **Not 1933.** The earlier year came from research into a different organisation and was corrected across 46 sites in one commit (see CHANGELOG, 2026-08-12). |

Consequences that stay in force:

- **The organisation is new.** Copy must never imply decades of institutional history — no
  "generations", no "since the 1930s", no heritage framing. The *azadari tradition* the community
  practises is centuries old; the *organisation* is from 2024. Keep those two distinct in every
  sentence.
- The tagline currently reads *"…serving humanity since 2024"* — factually correct.
  **RECOMMENDED (client to decide):** drop the year from the tagline entirely (*"Uniting hearts in
  the love of Ahlulbayt (a.s.) and serving humanity."*) — a first-year date in a tagline reads
  thinner than no date. The identity line "Est. 2024" carries the fact honestly.
- The example society registration number in docs 04/13 uses `2024` as its year segment and remains
  a **placeholder** — the real number comes from the client (13-CONTENT-GUIDE checklist).
- `Asia/Kolkata`, `asia-south1`, the 04:00 community-day boundary and the Hijri-offset design were
  never affected.
- A Play **organization account** for a 2024-registered society may have a thinner document trail
  for D-U-N-S verification; the personal-account route of ADR-0015 remains the default plan.
