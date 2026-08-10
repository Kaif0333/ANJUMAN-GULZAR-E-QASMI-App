# 09 — Flutter Ecosystem Dossier (UI kits, widget catalogues, shipped apps, package arsenal)

Cluster: **flutter** — our actual target framework. Everything below is either read directly from a
source page or read from official API docs / Flutter source. Anything I could not read is marked as
such. No values are invented; where a number was not published I say "not published".

---

## Sites covered

| URL | Status | Notes |
|---|---|---|
| https://www.flutterlibrary.com/ | **Read fully** | Plus sub-pages `/templates`, `/screens`, `/pricing`, `/templates/animated-app-with-rive`, `/templates/animated-splash-and-sign-up`, `/screens/splash-screen`. Marketing shell renders server-side; actual Dart code sits behind a "copy code" modal that WebFetch cannot open, so I got taxonomy + repo links, not source. |
| https://www.flutterbricks.com/ | **Partially read** | `/` and `/features` read. `/preview` (the actual widget browser) is **auth-walled** — it returns "Redirecting you… sign in" and nothing else. So I have the catalogue *shape* (150+/175+ widgets, 30+ screens) but not individual widget names or Dart source. |
| https://itsallwidgets.com/ | **Partially read** | Home page returns an un-hydrated Vue/Angular template (`{{ app.title }}`, `{{ selected_app.repo_url }}`, "No apps found") — the app list is a client-side JSON fetch, so **the showcase itself is unreadable via WebFetch**. `/apps` returns **HTTP 403**. `/podcast` **did** render server-side and was the single richest page on the site (60+ episodes, guest list = a who's-who of package authors). Sibling sites `flutterx.com` (resource search) also returns an empty "Loading… No resources found" shell. |
| https://fluttercomponentlibrary.com/ | **Recovered via sitemap** | The site itself is a JS-only SPA — `/` and `/components` return literally nothing but `<title>Flutter Component Library</title>`. **`/sitemap.xml` worked** and exposed the complete component index (~270 static pages at `/pages/components/<slug>.html`); I extracted 219 slugs verbatim (below). Individual component pages *do* render but contain only prose + the pubspec dependency + the file name — **no Dart source, no durations, no colors**. Cross-checked against its Product Hunt listing and its iOS App Store listing (v1.6.0, 15 Sep 2025: "60+ new screens, 40+ new components"; v1.2.0: "229 components, 80 screens"). |

Supplementary official sources read to supply the numbers these four sites omit (all successfully read):
pub.dev pages + API docs for `flutter_animate`, `animations`, `rive`, `lottie`, `shimmer`,
`cached_network_image`, `flutter_staggered_grid_view`, `google_fonts`, `photo_view`, `flutter_svg`,
`flutter_shaders`, `carousel_slider`, `just_audio`, `qr_flutter`, `go_router`, `flutter_bloc`,
`flutter_riverpod`, `flutter_local_notifications`, `glassmorphism`; api.flutter.dev for `Curves`,
`Durations`, `Easing`, `SliverAppBar`, `BackdropFilter`, `PageTransitionsTheme`;
docs.flutter.dev internationalization + animations; and the raw Flutter source files
`packages/flutter/lib/src/material/motion.dart` and `packages/flutter/lib/src/animation/curves.dart`
for exact cubic-bezier control points.

---

## 1. flutterlibrary.com — "The Flutter Way" (Abu Anwar)

**What it is:** paired **Flutter + Figma** templates and single app screens. Tagline: "Beautifully
designed, expertly crafted Flutter & Figma components, widgets and templates." Free tier is
substantial; Pro unlocks premium templates.

**Pricing (verbatim):** Monthly **$29/month**; Yearly **$19/month** ("Save 33%"); a lifetime plan is
mentioned with no price. Included: "Flutter & Figma Monthly, Flutter & Figma App Screens, Unlimited
Downloads, Unlimited copy Code & Design, Commercial use, Premium Templates."

### Screen taxonomy (their `/screen-tag/*` routes) — this is a useful checklist of what a "complete" mobile app is expected to ship
`splash`, `onboarding`, `log-in`, `auth`, `otp`, `home`, `credit-card`, `e-commerce`, `error`,
`profile`, `bottomnavbar`, `products`, `register`, `voice-call`, `chat`, `cart`, `restaurant`,
`food-app`.

Free screens listed: Shop Product Page, OTP, Error 404, Empty Notifications, Under Maintenance,
Welcome Screen, Confirm Password, Product Details Page, Payment Processing, Splash Screen, Empty
Cart, Empty Inbox. **Note the pattern: five of twelve free screens are *empty / error / maintenance*
states.** This library treats empty-state art as a first-class screen, not an afterthought. We should
copy that discipline.

### Templates index (`/templates/<slug>`)
| Template | Tier | Slug |
|---|---|---|
| Responsive Admin/Dashboard | Pro | `responsive-admin-dashboard` |
| Chat/Message App | Pro | `chat-message-app` |
| Doctor Appointment App | Free | `doctor-appointment-app` |
| Food App | Pro | `food-app` |
| Flutter E-Commerce App | Free | `e-commerce-app` |
| Flutter AI App Builder | Pro | `flutter-ai-app-builder` |
| Tokoto Shop App | Free | `tokoto-shop-app` |
| E Grocery | Free | `e-grocery` |
| **Animated App with Rive** | Free | `animated-app-with-rive` |
| Restaurant/Food Delivery App | Free | `restaurant-food-delivery-app` |
| **Animated Splash & Sign Up** | Free | `animated-splash-and-sign-up` |
| E-commerce Products & Details Page | Free | `e-commerce-products-and-details-page` |

### The two templates that matter to us (both free, both open source)

**`animated-app-with-rive`** — 4 screens. Explicitly a *"complex animation"* study where the motion
lives in **Rive assets, not Dart code**. Documented feature list, verbatim:
- background animations using **shapes + blur effects**
- button animations with interactive feedback
- **loading animation on sign-in**
- **error state animation**
- **success animation with confetti**
- **animated bottom navigation bar icons** (Rive-driven)

Repo: `https://github.com/abuanwar072/Build-an-Animated-App-with-Rive-and-Flutter/`
Live: `https://abuanwar072.github.io/Build-an-Animated-App-with-Rive-and-Flutter/`
Uploaded 8/9/2024, updated 9/7/2024. Tags: Animation, UI Kit, Template.

> **FLUTTER:** this is the exact architecture we want for our splash + login: a `.riv` file loaded by
> `RiveAnimation.asset()`, driven by a `StateMachineController` whose boolean/trigger `SMIInput`s are
> flipped from Dart on submit → `isLoading = true`, on 401 → `trigger error`, on 200 → `trigger
> success`. The background "shapes + blur" is a Rive layer, which is *far* cheaper than a Flutter
> `BackdropFilter` running every frame.

**`animated-splash-and-sign-up`** — 2 screens, "Animated splash or onboarding screen with sign-up
screen." Repo: `abuanwar072/Flutter-Onboarding-Animation`. Animation contributed by Guillaume Bernos.
Commercial + extended use permitted. **No durations or curves are published on the page** — they are
only in the repo source.

**Gap:** individual screen pages (e.g. `/screens/splash-screen`) show only a device mockup, tags, and
a "copy code" / "Figma" button. No Dart, no colors, no timing is exposed to a crawler. Treat this site
as a **taxonomy + repo-pointer**, not a spec source.

---

## 2. flutterbricks.com — copy-paste widget library

**Claims (verbatim):** "150+ hand-crafted widgets", "175+ available with Premium", "Collection of 30+
screens (Updated Weekly)", **"No external libraries"**, "100% flexible".

**Pricing:** free starter pack; Premium **$5.99/month** (limited-time, "normally $14.99/month"),
month-to-month cancellation.

**Distribution model — the interesting part:** besides the web preview they ship a **VS Code
extension** (`FlutterBricksProductions.flutterbricks` on the VS Code Marketplace) so widgets are
pasted straight from the IDE, plus a **Widget Manager (beta)** that lets you save/categorise your own
reusable widgets, with team sharing "coming soon".

**Widget categories readable from the public homepage** (the only concrete component names the site
exposes without login):
- top bars / navigation components
- search input fields
- **promo cards with gradient backgrounds + an image texture overlay**
- headline sections with subtitle
- horizontal list views with custom cards
- **bottom navigation bars — "curved" and "raised inset" variants**
- circle avatars with icon support

Themed packs: **Crypto UI** and **Food UI**. Backend images are hosted on Firebase.

**License constraint to note:** unlimited commercial use, but you may **not** repackage their widgets
into a competing library/UI kit.

**Design intelligence worth stealing:**
1. *"No external libraries"* as a hard product constraint. Every widget is pure `flutter/material`.
   For a community app that must survive years of low-maintenance, this is the right default — every
   pub.dev dependency is a future breakage.
   **FLUTTER:** prefer `AnimatedContainer` / `TweenAnimationBuilder` / `CustomPainter` over a package
   whenever the package saves fewer than ~80 lines.
2. The **gradient-card-plus-texture** promo card: a `Container` with a `LinearGradient` decoration and
   a low-opacity `DecorationImage` (noise/paper texture) composited on top. On a near-black
   (#0b0b0b) surface a 4–8% opacity noise texture is what stops large flat dark areas from banding on
   OLED.
   **FLUTTER:** `BoxDecoration(gradient: LinearGradient(...), image: DecorationImage(image:
   AssetImage('assets/tex/noise.png'), fit: BoxFit.cover, opacity: 0.06, repeat: ImageRepeat.repeat))`.
3. **"Curved" and "raised inset" bottom bars** — i.e. the nav bar is drawn with a `CustomPainter`
   `Path` that cuts a notch/curve, not composed from stock widgets.
   **FLUTTER:** `CustomPainter` + `Path.quadraticBezierTo` / `arcToPoint`, or `ClipPath` with a
   `CustomClipper<Path>`; put the FAB in `Scaffold.floatingActionButton` with
   `FloatingActionButtonLocation.centerDocked` and `BottomAppBar(shape: CircularNotchedRectangle())`.

---

## 3. itsallwidgets.com — the shipped-Flutter-apps showcase

**What it is:** "An open list of apps built with Flutter" — community submissions of mobile, desktop
and web apps. Filters: platform (Mobile / Desktop / Web), **Open Source**, **Template**; sorts:
Featured, Rating, Installs, Newest, Oldest. Each entry carries title, short description, store badges
(Google Play, App Store, Microsoft Store, Snapcraft), website URL, **repo URL**, long description.
Submitting an app or event requires Google auth.

Founders/contributors named on the page: Hillel Coren, Luke Cheng, Mendy Marcus, Pooja Bhaumik.
Backed by Invoice Ninja and Event Schedule.

Sibling properties: **flutterpro.dev** (developer showcase), **flutterx.com** ("A Searchable List of
Flutter Resources" — filters: Articles / Videos / Libraries), **flutterstreams.com** (live streams),
**forum.itsallwidgets.com**, Twitter `@itsallwidgets`.

> **Honest limitation:** the app list and the flutterx resource list are both client-rendered and
> returned zero data to WebFetch; `/apps` is 403. I cannot give you real app names from this site.
> If we want the showcase contents, someone must open it in a browser (or hit its JSON endpoint) —
> I will not fabricate a list.

### The podcast index (the one page that rendered) — read it as a package-authority map
Guests, verbatim, with the thing they built. This is the most reliable signal on this site about
*which packages are load-bearing in the Flutter ecosystem*:

- **Remi Rousselet** — creator of **`provider`** and **`flutter_hooks`** (and Riverpod)
- **Mike Rydstrom ("MaterialMike")** — author of **`flex_color_scheme`** (theming)
- **David Morgan** (Google) — **`built_collection`**, **`built_value`**
- **Taha Tesser** — Design System Engineer at Wolt, Material Design contributor (Wolt is the author
  of `wolt_modal_sheet`)
- **Divyanshu Bhargava** — co-founder of **Stac**, a server-driven-UI framework for Flutter
- **Viktor Lidholt** — founder of **Serverpod** (Dart backend)
- **Eric Seidel** — Flutter co-founder, CEO of **Shorebird** (code push / OTA updates for Flutter)
- **Todd Volkert** — Director of Engineering for Flutter; **Chris Sells** — Flutter PM, DX
- **Bob Nystrom** — Dart language, *Crafting Interpreters*
- **Thomas Burkhart** — `get_it` / `watch_it` ecosystem author
- **Rody Davis** (Google DevRel), **Ralph Gootee** (TigerEye, ex-PlanGrid CTO), **Gianfranco Papa**
  (Somnio CTO), **Mike Hearn** (Hydraulic/Conveyor)

**Actionable:** two names here are directly relevant to us — **`flex_color_scheme`** (Rydstrom) for
building a rigorous dark `ThemeData` from a seed, and **Shorebird** (Seidel) for pushing Dart-only
fixes to a community app without an app-store round trip.

---

## 4. fluttercomponentlibrary.com — 270-component index (recovered from sitemap.xml)

**What it is:** free ("Completely free to access and use"), by **Muhammad Zubair Alam / "Flutter
Daddy"** (zeepalm.com). Launched ~2023. Also shipped as a **native app**: iOS 16+/iPadOS,
macOS 13+ (Apple silicon), **visionOS 1.0+**, 192.3 MB, free, category Developer Tools. Release notes
give the real scale: **v1.2.0 "229 components, 80 screens"**, **v1.6.0 (15 Sep 2025) "60+ new
screens, 40+ new components, brand new UI"**.

**Structure of each component page:** a pubspec dependency line (e.g. `slide_to_act: ^2.0.2`), the
main class name (e.g. `SlideToActWidget`), a target path convention
(`lib/components/<name>.dart` + `<name>_interactive_widget.dart`), a live demo, and boilerplate
copy. **No source, no timings, no colors are published.** Its value to us is the **index itself** —
a 219-name taxonomy of what Flutter developers actually build. Read it as a component checklist.

### Full component slug index (verbatim, from `/sitemap.xml`)

**Buttons & actions:** `animated-hover-button`, `hover-button`, `bouncing-button`,
`animated-shadow-button`, `glowing-button`, `glass-button`, `check-button`, `google-button`,
`social-buttons`, `play-store-button`, `custom-buttons`, `custom-action-buttons`,
`cancel-outline-button`, `like-button`, `instagram-like-button`, `animated-menu-button`,
`filter-button`, `play-and-pause-button`, `animated-play-button`, `list-grid-swap-button`,
`expandable-fab`, `draggable-fab`, `floating-chat-button-`, `fan-floating-menu`, `slide-to-act`,
`stepper-touch`, `segmented-button`

**Inputs & forms:** `password-textfield`, `rounded-textfield`, `label-textfield`,
`label-above-textfield`, `validation-textfield`, `otp-textfield`, `auto-suggest-textfield`,
`search-field`, `description-field`, `email-password-`, `custom-checkbox`, `custom-chip`,
`choice-chip-builder`, `chip-builder`, `standard-dropdown`, `custom-dropdown`, `animated-dropdown`,
`custom-animated-dropdown-menu`, `bubble-dropdown`, `dropdown-menu`, `date-picker`,
`custom-time-picker`, `custom-wheeltime-picker`, `daynight-timepicker`, `quantity-picker`,
`profile-image-picker`, `advance-switch`, `flutter-advance-switch`, `rolling-switch`,
`simple-slider`, `slider`, `gradient-slider`, `custom-range-slider`,
`custom-thumb-shape-range-slider`, `thumb-shape-slider`, `tear-drop-slider`,
`gradient-stepper-slider`, `rating-bar`, `star-rating-animation`, `circle-selector`

**Neumorphic set (a full sub-system — 22 components):** `neumorphic-toggle`, `neumorphic-button`,
`neumorphic-rounded-button`, `neumorphic-custom-button`, `neumorphic-icon-button`,
`neumorphic-icon-button-2`, `neumorphic-play-button`, `neumorphic-search-field`,
`neumorphic-input-field`, `neumorphic-textfield-2`, `neumorphic-date-field`, `neumorphic-tags-field`,
`neumorphic-validation-field`, `neumorphic-validation-field-1`, `neumorphic-validation-field-3`,
`neumorphic-validation-field-4`, `neumorphic-validation-field-5`, `neumorphic-checkbox`,
`neumorphic-switch`, `neumorphic-slider`, `neumorphic-bar`, `neumorphic-progress`,
`neumorphic-progress-bar`, `neumorphic-clock`, `neumorphic-animated-icon`,
`custom-neumorphic-radio-button`, `payment-neumorphic-card`

**Navigation & structure:** `appbar`, `gradient-appbar`, `sliver-appbar`, `drawer`, `bottom-sheet`,
`curved-bottomnavbar`, `custom-bottomnavbar`, `docking-bar`, `macos-dock`, `simple-tabbar`,
`animated-tabbar`, `outline-tabbar`, `secondary-tabbar`, `tabbar-with-indicator`,
`navigation-tabbar-`, `dots-indicator`, `page-selector`, `page-paginator`, `stepper`,
`horizontal-stepper`, `vertical-pages`, `page-flipper`

**Cards & surfaces:** `tile-card`, `grid-card`, `grid-tile`, `informative-card`, `promo-card`,
`carousel-card`, `nft-card`, `birthday-card`, `dough-card`, `success-card`, `plan-card`,
`subscription-card`, `membership-card`, `credit-card`, `gradient-credit-card`, `active-profile-card`,
`task-progress-card`, `in-progress-task-card`, `tourism-card`, `video-card`, `announcement-banner-card`,
`stack-card-toggle`, `flip-card`, `parallax-effect-card`, `animated-neon-card`, `diagonal-container`,
`animated-containers`, `book-shelf`

**Lists & grids:** `auto-scroll-list`, `gridview-builder`, `gridviewcustom-builder`,
`masonrygridview-builder`, `two-d-listview-builder`, `recordable-listview`,
`horizontal-wheel-scroll`, `horizontal-category-list`, `timeline-tile`, `timeline-calendar`,
`social-reaction-tile`, `seat-booking`, `data-table-record`, `liquid-pull-to-refresh`

**Feedback / progress / skeletons:** `loading-animation`, `animated-progress-bar`,
`linear-progress-indicator`, `circle-progress-indicator`, `circle-liquid-progress-indicator`,
`dotted-progress-bar`, `primer-progress-bar`, `video-progress-bar`, `redacted-skeleton`,
`awesome-snackbar`, `snackbar`, `modern-toast`, `modern-dialog`, `info-dialog`, `confirm-dialog`,
`gradient-dialog`, `rating-dialog`, `tooltip`, `badge`, `banner-info`, `faq-widget`

**Counters & numerics:** `pixel-counter`, `animatedpixel-counter`, `rounded-counter`,
`square-counter`, `secondary-counter`, `animated-outline-counter`, `digital-clock`

**Text & typography:** `headline-with-subtitle`, `rich-text`, `rotate-text`, `fittedbox-text`,
`animated-text-kit`, `animated-typer-text`, `translation`

**Media:** `image-slider`, `swipe-image`, `image-overlay`, `image-compare-slider`,
`custom-image-stack`, `whatsapp-circle-avatar`, `music-player`, `audio-waveform`, `youtube-player`,
`3d-vinyl`, `o3d-viewer`, `qr-code`

**Charts:** `pie-chart`, `funnel-chart`, `bubble-chart`, `linechart-graph`, `radical-chart`,
`syncfusion-chart`, `syncfusion-radical-chart`, `syncfusion-cartesian-chart`, `-distribution-chart`,
`guage-widget`, `scale-gauge`, `poll-widget`

**Effects / delight:** `globe-of-icons`, `meteors-shower`, `custom-confetti`, `scratcher`,
`glass-hover`, `parallax-effect`, `circular-rotation`, `animated-flipper`,
`animated-bouncing-expanded-widget`, `tab-to-expend`, `animated-social-interaction`,
`animation-on-product`, `chat-bubble`

**Takeaway for us:** the two most-represented "aesthetic systems" in this 270-component index are
**neumorphism** (27 entries) and **glass** (`glass-button`, `glass-hover`). Neumorphism is
categorically wrong for us — it needs a mid-grey surface and two-directional light, and it collapses
to invisible mush on a #0b0b0b base. **Glass is right for us**, but only where there is content
behind it to blur (see §6.3). The other transferable signal: `meteors-shower`, `custom-confetti`,
`globe-of-icons` are all `CustomPainter`+`AnimationController` particle systems — the cheap way to
add cinematic atmosphere without an animation library.

---

## 5. Motion primitives with exact numbers (grounded in Flutter source / API docs)

These are the values these UI-kit sites *use* but never publish. Read from
`packages/flutter/lib/src/animation/curves.dart` and `packages/flutter/lib/src/material/motion.dart`.

### 5.1 Material 3 duration tokens — `Durations` (material)
`short1` 50ms · `short2` 100ms · `short3` 150ms · `short4` 200ms ·
`medium1` 250ms · `medium2` 300ms · `medium3` 350ms · `medium4` 400ms ·
`long1` 450ms · `long2` 500ms · `long3` 550ms · `long4` 600ms ·
`extralong1` 700ms · `extralong2` 800ms · `extralong3` 900ms · `extralong4` 1000ms

> **FLUTTER:** `Durations.medium2` etc. are const and available anywhere `material.dart` is imported.
> House rule for our app: state change on the same surface = `short4` (200ms); enter/exit of a
> component = `medium2` (300ms); full-screen route = `medium4`–`long2` (400–500ms); a reverent,
> deliberate hero moment (splash → home, Alam reveal) = `extralong2` (800ms). Never exceed
> `extralong4` for anything the user is waiting on.

### 5.2 Material 3 easing tokens — `Easing` (material), exact cubic control points
| Token | Cubic |
|---|---|
| `Easing.emphasized` (compound; use the two below for enter/exit) | — |
| `Easing.emphasizedDecelerate` | `Cubic(0.05, 0.7, 0.1, 1.0)` |
| `Easing.emphasizedAccelerate` | `Cubic(0.3, 0.0, 0.8, 0.15)` |
| `Easing.standard` | `Cubic(0.2, 0.0, 0.0, 1.0)` |
| `Easing.standardDecelerate` | `Cubic(0.0, 0.0, 0.0, 1.0)` |
| `Easing.standardAccelerate` | `Cubic(0.3, 0.0, 1.0, 1.0)` |
| `Easing.legacy` | `Cubic(0.4, 0.0, 0.2, 1.0)` |
| `Easing.legacyDecelerate` | `Cubic(0.0, 0.0, 0.2, 1.0)` |
| `Easing.legacyAccelerate` | `Cubic(0.4, 0.0, 1.0, 1.0)` |
| `Easing.linear` | `Cubic(0.0, 0.0, 1.0, 1.0)` |

**Rule of thumb:** things *entering* the screen use `emphasizedDecelerate` (they arrive and settle);
things *leaving* use `emphasizedAccelerate` (they get out of the way fast). `standard` for everything
that stays on screen and merely changes.

### 5.3 `Curves` cubic control points (exact, from source)
`ease` `Cubic(0.25,0.1,0.25,1.0)` · `easeIn` `(0.42,0,1,1)` · `easeOut` `(0,0,0.58,1)` ·
`easeInOut` `(0.42,0,0.58,1)` ·
`easeInSine` `(0.47,0,0.745,0.715)` · `easeOutSine` `(0.39,0.575,0.565,1.0)` ·
`easeInQuad` `(0.55,0.085,0.68,0.53)` · `easeOutQuad` `(0.25,0.46,0.45,0.94)` ·
`easeInCubic` `(0.55,0.055,0.675,0.19)` · **`easeOutCubic` `(0.215,0.61,0.355,1.0)`** ·
`easeInOutCubic` `(0.645,0.045,0.355,1.0)` ·
`easeInQuart` `(0.895,0.03,0.685,0.22)` · `easeOutQuart` `(0.165,0.84,0.44,1.0)` ·
`easeInOutQuart` `(0.77,0,0.175,1.0)` ·
`easeInQuint` `(0.755,0.05,0.855,0.06)` · `easeOutQuint` `(0.23,1.0,0.32,1.0)` ·
`easeInOutQuint` `(0.86,0,0.07,1.0)` ·
`easeInExpo` `(0.95,0.05,0.795,0.035)` · **`easeOutExpo` `(0.19,1.0,0.22,1.0)`** ·
`easeInOutExpo` `(1.0,0,0,1.0)` ·
`easeInCirc` `(0.6,0.04,0.98,0.335)` · `easeOutCirc` `(0.075,0.82,0.165,1.0)` ·
`easeInBack` `(0.6,-0.28,0.735,0.045)` · `easeOutBack` `(0.175,0.885,0.32,1.275)` ·
`easeInOutBack` `(0.68,-0.55,0.265,1.55)` ·
**`fastOutSlowIn` `(0.4,0.0,0.2,1.0)`** · `fastLinearToSlowEaseIn` `(0.18,1.0,0.04,1.0)` ·
`slowMiddle` `(0.15,0.85,0.85,0.15)` · `linearToEaseOut` `(0.35,0.91,0.33,0.97)`.
`easeInOutCubicEmphasized`, `fastEaseInToSlowEaseOut` and `decelerate` are **not** plain `Cubic`
(they are `ThreePointCubic` / parabolic) — don't try to port them to CSS one-for-one.

**Curves that suit a mournful/reverent brief:** `easeOutCubic` and `easeOutExpo` for reveals (long
tail, no overshoot), `easeInOutCubic` for reversible state, `Easing.emphasizedDecelerate` for
sheets. **Explicitly avoid** `easeOutBack` / `elasticOut` / `bounceOut` — overshoot reads as playful
and is wrong for this app. Exception: a *tiny* `easeOutBack` on a like/tasbeeh counter is acceptable.

Full elastic/bounce set exists (`elasticIn/Out/InOut`, `bounceIn/Out/InOut`) but is off-brand here.

### 5.4 Route transition builders — `PageTransitionsTheme`
Available `PageTransitionsBuilder`s (verbatim descriptions):
- `ZoomPageTransitionsBuilder` — "the default page transition that's similar to the one provided by
  Android Q". **This is the fallback used when no platform match is found.**
- `CupertinoPageTransitionsBuilder` — "a horizontal page transition that matches native iOS"
- `FadeForwardsPageTransitionsBuilder` — "the default page transition that's similar to the one
  provided by Android U" (the modern M3 one)
- `OpenUpwardsPageTransitionsBuilder` — Android P style
- `FadeUpwardsPageTransitionsBuilder` — Android O style
- (Predictive-back builders exist on Android for the back gesture.)

> **FLUTTER:** set this once in `ThemeData(pageTransitionsTheme: PageTransitionsTheme(builders: {
> TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
> TargetPlatform.iOS: CupertinoPageTransitionsBuilder()}))`. Do **not** hand-roll per-route
> transitions except for deliberate hero moments.

### 5.5 `SliverAppBar` defaults (api.flutter.dev)
`pinned: false`, `floating: false`, `snap: false`, `stretch: false`, `expandedHeight: null`,
`collapsedHeight: null`, `elevation: null`, `scrolledUnderElevation: null`,
**`stretchTriggerOffset: 100.0`**. Constraint: **`snap: true` requires `floating: true`.**
`SliverAppBar.medium()` and `SliverAppBar.large()` both default `pinned: true` and use M3
collapsed-height configs.

### 5.6 `BackdropFilter` (the glassmorphism primitive)
- "applies a filter to the existing painted content and then paints child"; **the filter affects
  everything within the parent/ancestor clip region — or the whole screen if there is no clip.**
- Blur = `ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0)` (sigma, not px radius).
- Default `blendMode: BlendMode.srcOver`; use `BlendMode.src` when a parent uses a temp buffer
  (e.g. inside `Opacity`).
- **"Relatively expensive, especially if the filter is non-local, such as a blur."**
- Docs: if the filter should match the child exactly, **wrap the `BackdropFilter` in a `ClipRect` /
  `ClipRRect`** that clips exactly to the child. Forgetting this is the #1 cause of "my whole screen
  went blurry".
- For blurring a *single widget* rather than what's behind it, use **`ImageFiltered`** — "both easier
  to use and less expensive."

---

## 6. Package arsenal — by need, with what each actually gives us

All versions read from pub.dev at time of research.

### 6.1 Animation
**`flutter_animate` 4.5.2** (gskinner, BSD-3). *The single highest-leverage animation package for us.*
"A simple, unified API without fussing with AnimationController and StatefulWidget."
- Two forms: `Animate(effects: [FadeEffect(), ScaleEffect()], child: …)` or the chain
  `Text("…").animate().fade().scale()`.
- Timing params: `delay` (inherited across the chain), `duration` (falls back to
  `Animate.defaultDuration`), `curve` (inherits from previous effect, else `Animate.defaultCurve`).
- **Full effect list (verbatim from the library index):** `AlignEffect`, `BlurEffect`,
  `BoxShadowEffect`, `CallbackEffect`, `ColorEffect`, `CrossfadeEffect`, `CustomEffect`,
  `ElevationEffect`, `FadeEffect`, `FlipEffect`, **`FollowPathEffect`**, `ListenEffect`, `MoveEffect`,
  `RotateEffect`, `SaturateEffect`, `ScaleEffect`, **`ShaderEffect`**, `ShakeEffect`, `ShimmerEffect`,
  `SlideEffect`, `SwapEffect`, `ThenEffect`, `TintEffect`, `ToggleEffect`, `VisibilityEffect`.
- **Adapters:** `Adapter`, `ScrollAdapter`, `ValueAdapter`, `ValueNotifierAdapter`,
  `ChangeNotifierAdapter` — drive an animation from scroll position or a notifier instead of time.
- **`AnimateList`** applies **staggered** animations to a list of widgets via an `interval` param.
- **`ThenEffect`** re-bases timing so you can sequence.
- Duration extensions: `2.seconds`, `0.1.minutes`, `300.ms`.
- **GLSL shaders**: `myWidget.animate().shader(duration: 2.seconds, shader: myShader)` — depends on
  `flutter_shaders ^0.1.2`.
- `Animate.restartOnHotReload = true` during development.
- Known defaults read from API docs: **`MoveEffect` `begin: Offset(0, -16)`, `end: Offset.zero`**
  (absolute px, via `Transform.translate`; `SlideEffect` is the same idea but relative to the
  widget's own size). `ShimmerEffect` params: `color`, `colors`, `stops`, `size`, `angle`,
  `blendMode` (**default `BlendMode.srcATop`**), `padding` (adds 0.5px to avoid edge artifacts); when
  `colors` is omitted it builds `[transparent, color, transparent]`. The numeric values of
  `defaultAngle`/`defaultSize`/`defaultColor` are **not published in the docs** — read them off the
  source before hard-coding.
> **FLUTTER:** this *is* our motion layer. `.animate().fadeIn(duration: 400.ms, curve:
> Curves.easeOutCubic).moveY(begin: 24, end: 0)` on a list, wrapped in `AnimateList(interval: 60.ms)`,
> gives the staggered entrance every premium app has, in one line.

**`rive` 0.14.11** (rive.app, MIT). Runtime for `.riv` stateful vector graphics. New API loads via
`File.asset('assets/x.riv', riveFactory: Factory.rive)`. Two renderers: Flutter (Skia/Impeller) and
the **dedicated Rive renderer** (`rive_native 0.1.11`). Supports **State Machine playback** and
**data binding**. Platforms: iOS, Android, macOS, Windows, Linux, Web.
> **FLUTTER:** best fit for the Alam/logo mark on splash, the login success/error moment, and animated
> bottom-nav icons — because a state machine lets Dart flip an input rather than orchestrate tweens.
> Cost: a designer must author the `.riv`. Falls back gracefully to a static SVG if we can't.

**`lottie` 3.5.1** (xaha.dev, MIT). Pure-Dart After Effects renderer. `Lottie.asset/network/memory`,
custom `AnimationController` ("play forward or backward, loop between specific points"),
**`ValueDelegate`** to change text/colors/opacity/positions at runtime, frame-rate control
(device / composition / custom), **`.tgs`** (Telegram stickers) and **`.lottie`** (dotLottie archive)
decoders, and a **`renderCache`** param that pre-renders frames to cut energy use. Limitation
(verbatim): supports "the same feature set as Lottie Android" — some AE features are unsupported
(notably expressions, some mattes/effects).
> **FLUTTER:** use Lottie when we're handed an existing AE file; use Rive when we control the pipeline
> and need interactivity. Always set `renderCache: RenderCache.raster` for looping background art.

**Flutter built-ins (docs.flutter.dev/ui/animations):** implicit (`AnimatedContainer`,
`AnimatedOpacity`, `AnimatedAlign`, …), custom implicit via **`TweenAnimationBuilder`**, explicit via
**`AnimationController` + `CurvedAnimation` + `Tween` + `AnimatedBuilder`/`AnimatedWidget`**,
**`Hero`** for shared-element, **`AnimatedList`**, plus physics-based simulations. Canonical snippets:
```dart
AnimationController controller = AnimationController(
  duration: const Duration(milliseconds: 500), vsync: this);
Animation<int> alpha = IntTween(begin: 0, end: 255).animate(controller);
animation = CurvedAnimation(parent: controller, curve: Curves.easeIn);
```

### 6.2 Page / route transitions
**`animations` 2.2.0** (flutter.dev, BSD-3, 6.87k likes). The four Material motion patterns:
**container transform**, **shared axis**, **fade through**, **fade**.
Classes: `OpenContainer`, `OpenContainerState`, `SharedAxisTransition` +
`SharedAxisPageTransitionsBuilder` + `SharedAxisTransitionType`, `FadeThroughTransition` +
`FadeThroughPageTransitionsBuilder`, `FadeScaleTransition` + `FadeScaleTransitionConfiguration`,
`PageTransitionSwitcher`, `ModalConfiguration`, `ContainerTransitionType`.
**`OpenContainer` exact defaults** (from API docs): `transitionDuration: Duration(milliseconds: 300)`,
`transitionType: ContainerTransitionType.fade`, `closedElevation: 1.0`, `openElevation: 4.0`,
`closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4.0)))`,
`openShape: RoundedRectangleBorder()`, `closedColor: Colors.white`, `openColor: Colors.white`,
`middleColor: null`, `tappable: true`, `useRootNavigator: false`, `clipBehavior: Clip.antiAlias`.
> **FLUTTER:** for our dark theme we must override `closedColor`/`openColor` to `#171717`/`#0b0b0b`
> — the white defaults will flash white mid-transition on a dark app, which looks broken. Bump
> `transitionDuration` to 400–450ms for a more reverent feel, and set
> `closedShape` radius to our card radius.

**`go_router` 17.4.0** (flutter.dev, BSD-3). Declarative Navigator-2 router. `GoRoute`,
**`ShellRoute`/`StatefulShellRoute`** (persistent bottom nav with per-tab state), **`pageBuilder` +
`CustomTransitionPage`** for per-route transitions, `redirect` for auth gating, deep linking.
Officially "feature-complete" — stability over new features.
> **FLUTTER:** `StatefulShellRoute.indexedStack` is exactly the right structure for our 5-tab shell
> (Home / Majalis / Noha / Gallery / More) so each tab keeps its scroll position. `redirect` handles
> the login → application-status → home gate in one place.

### 6.3 Glassmorphism / blur
Primary: **`BackdropFilter` + `ImageFilter.blur` inside a `ClipRRect`** (see §5.6). No package needed.
Package option: **`glassmorphism` 3.0.0** — `GlassmorphicContainer(width, height, borderRadius, blur,
border, linearGradient, borderGradient, child)`; sample uses `blur: 20, border: 2, borderRadius: 20`
with `Color(0xFFffffff).withOpacity(0.1)` fill and `.withOpacity(0.5)` border gradient.
**Caveat: published 4 years ago, unmaintained.** I'd hand-roll it — it's ~30 lines.
> **FLUTTER (our recipe for a dark glass card on #0b0b0b):**
> `ClipRRect(borderRadius: 20) → BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18)) →
> Container(decoration: BoxDecoration(color: Colors.white.withOpacity(0.04), borderRadius: 20,
> border: Border.all(color: Colors.white.withOpacity(0.08), width: 1)))`.
> On near-black, `white @ 4%` fill + `white @ 8%` hairline border is the correct ratio — anything
> higher looks like fog, anything lower disappears. **Only use glass over the red gradient or over a
> photo; glass over flat black is invisible and costs GPU for nothing.**

### 6.4 Shaders
**`flutter_shaders` 0.1.3** (BSD-3). "A collection of utilities to make working with the
FragmentProgram API easier." Ships a **pixelation** shader ("reduces the provided sampler to MxN
samples", takes float uniforms for pixel counts + dimensions plus a child-texture sampler). The
README section on `AnimatedSampler`/`ShaderBuilder` did not render for me — verify in the repo before
relying on it. Underlying Flutter API: `FragmentProgram.fromAsset()` with a `.frag` GLSL file
declared under `flutter: shaders:` in pubspec.
> **FLUTTER:** a fragment shader is how we get a *slow-drifting smoke/dust* or *metallic sheen across
> the silver Alam* without a video. `flutter_animate`'s `ShaderEffect`/`.shader()` wraps this.
> **Caveat:** fragment shaders need Impeller (default on iOS and modern Android) and add first-frame
> compile cost; always ship a static fallback and gate behind a "reduce motion" check.

### 6.5 Shimmer / skeletons
**`shimmer` 3.0.0** (hunghd.dev, BSD-3). Exact defaults from API docs:
**`period: Duration(milliseconds: 1500)`**, **`direction: ShimmerDirection.ltr`**, **`loop: 0`**
(= run forever), **`enabled: true`**; `Shimmer.fromColors(baseColor:, highlightColor:, child:)` or
`Shimmer(gradient:)`. `enabled: false` pauses.
Alternative: `flutter_animate`'s built-in `ShimmerEffect` (no extra dep).
Also in the fluttercomponentlibrary index: `redacted-skeleton`.
> **FLUTTER:** on dark, `baseColor: Color(0xFF171717)`, `highlightColor: Color(0xFF262626)` and
> **slow the period to 1800–2000ms** — the 1500ms default reads as jittery/impatient against a
> mournful brand. Direction should follow text direction: `ShimmerDirection.rtl` when the app is in
> Urdu, `ltr` in English/Roman Urdu.

### 6.6 Grids & staggered layout
**`flutter_staggered_grid_view` 0.7.0** (romainrastel.com, MIT). Six layouts, verbatim:
- **`StaggeredGrid.count(crossAxisCount:, mainAxisSpacing:, crossAxisSpacing:, children:
  [StaggeredGridTile.count(...)])`** — non-scrollable, tiles span 1..n columns. Small item counts.
- **`MasonryGridView.count(crossAxisCount:, itemBuilder:)`** — Pinterest-style, 1 column per tile,
  heights from content.
- **`SliverQuiltedGridDelegate(crossAxisCount:, repeatPattern: QuiltedGridRepeatPattern.inverted,
  pattern: [QuiltedGridTile(2,2), …])`** — editorial mosaic; works with stock `GridView`/`SliverGrid`.
- **`SliverWovenGridDelegate.count(crossAxisCount:, pattern: [WovenGridTile(1),
  WovenGridTile(5/7, …)])`** — varying aspect ratios + `crossAxisRatio`.
- **`SliverStairedGridDelegate(crossAxisSpacing: 48, mainAxisSpacing: 24, pattern:
  [StairedGridTile(0.5, 1), …])`** — rhythmic alternating sizes.
- **`AlignedGridView.count(crossAxisCount:, itemBuilder:)`** — CSS-grid-like, row heights equalise.
> **FLUTTER:** `SliverQuiltedGridDelegate` with `QuiltedGridRepeatPattern.inverted` is the right
> choice for our photo gallery — it produces a magazine mosaic (one 2×2 hero, then 1×1s) that flips
> orientation each repeat, so a wall of majlis photos never looks like a spreadsheet.

### 6.7 Images & caching
**`cached_network_image` 3.4.1** (baseflow.com, MIT). Exact defaults from API docs:
**`fadeInDuration: Duration(milliseconds: 500)`**, **`fadeOutDuration: Duration(milliseconds: 1000)`**,
**`fadeInCurve: Curves.easeIn`**, **`fadeOutCurve: Curves.easeOut`**, `placeholderFadeInDuration: null`,
`filterQuality: FilterQuality.low`, `memCacheWidth: null`. Also `CachedNetworkImageProvider`,
`placeholder`, `progressIndicatorBuilder` (with `downloadProgress.progress`), `errorWidget`,
`imageBuilder`. Built on `flutter_cache_manager ^3.4.1` + `octo_image ^2.1.0`.
> **FLUTTER:** set `fadeInDuration: 300.ms, fadeInCurve: Curves.easeOutCubic`, always set
> `memCacheWidth` to the logical width × devicePixelRatio (gallery thumbs blow up memory otherwise),
> and use `placeholder:` → a `Shimmer` block rather than a spinner.

**`photo_view` 0.15.0** (blue-fire.xyz, MIT). "Gesture sensitive zoomable widget" — pinch, rotate,
drag. `PhotoView(imageProvider:)`, **`PhotoViewGallery`** for swipeable multi-image,
`PhotoViewController` + `PhotoViewScaleStateController` for programmatic control, **Hero animation
support**, scale limiting, loading indicators, custom backgrounds/alignment. Works with any widget
(SVG, containers), not just images.

**`flutter_svg` 2.3.0** (flutter.dev, MIT). `SvgPicture.asset/network/string`; `ColorFilter.mode()`
for tinting and **`ColorMapper`** (override `substitute()`) for per-element color substitution during
parse; render strategies (picture default vs raster); precompile with
`dart run vector_graphics_compiler -i assets/foo.svg -o assets/foo.svg.vec` for faster loads and less
clip/mask/overdraw. SVG 1.1 only.
> **FLUTTER:** the silver Alam logo should be an SVG compiled to `.vec`, then given its metallic
> gradient at runtime by a **`ShaderMask`** with a `LinearGradient` of silver stops — not baked into
> the file. That way we can animate the gradient's `transform` for a sheen sweep.

### 6.8 Carousels
**`carousel_slider` 5.1.2** (serenader.me, MIT) — active, not discontinued. `CarouselSlider(options:
CarouselOptions(...), items: [...])`; options include `viewportFraction`, `enlargeCenterPage`,
`enlargeFactor` (example uses `0.3`), `autoPlayInterval`, `autoPlayAnimationDuration`,
**`autoPlayCurve` default `Curves.fastOutSlowIn`**; controller has `nextPage()`, `previousPage()`,
`jumpToPage(int)`, `animateToPage(int)`.
> **FLUTTER alternative (zero dep, better looking):** a raw `PageView` with
> `controller: PageController(viewportFraction: 0.82)` and an `AnimatedBuilder` on the controller
> that reads `controller.page` to drive per-card `scale` (0.88 → 1.0), `opacity` (0.5 → 1.0) and a
> small `Transform` rotation. This is what "enlargeCenterPage" is doing, and hand-rolling it gives us
> exact control over the curve. Combine with `Curves.easeOutCubic` on the page snap.

### 6.9 RTL / Urdu / bidirectional text
From docs.flutter.dev internationalization (verbatim):
```bash
flutter pub add flutter_localizations --sdk=flutter
flutter pub add intl:any
```
```dart
import 'package:flutter_localizations/flutter_localizations.dart';

MaterialApp(
  localizationsDelegates: [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,   // <- this one defines default text direction
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: [Locale('en'), Locale('ur')],
);
```
- `GlobalWidgetsLocalizations.delegate` is what sets **default text direction** — adding an RTL
  locale to `supportedLocales` makes Flutter flip layout automatically. Urdu is explicitly listed in
  the docs' RTL example: `Locale.fromSubtags(languageCode: 'ur')` alongside `ar`, `he`, `fa`.
- ARB workflow: `lib/l10n/app_en.arb`, `lib/l10n/app_ur.arb`, plus `l10n.yaml`:
  ```yaml
  arb-dir: lib/l10n
  template-arb-file: app_en.arb
  output-localization-file: app_localizations.dart
  ```
  then `AppLocalizations.of(context)!.helloWorld`, and
  `localizationsDelegates: AppLocalizations.localizationsDelegates`.
- Current locale: `Locale myLocale = Localizations.localeOf(context);`
- Custom override: `localeResolutionCallback: (locale, supportedLocales) => locale;`
- iOS: add languages under Runner → Info → **Localizations** in Xcode or the App Store won't list
  them.
> **FLUTTER additions the docs page doesn't spell out but that we will need:**
> `Directionality(textDirection: TextDirection.rtl, child: …)` to force RTL for a *single* Noha body
> while the rest of the app stays LTR; **`EdgeInsetsDirectional.only(start:, end:)`** and
> `AlignmentDirectional` everywhere instead of `left`/`right` so one layout serves both directions;
> `TextAlign.start`/`.end` instead of `.left`/`.right`. For mixed Urdu + Roman Urdu + English lines,
> `Text` already runs the Unicode bidi algorithm — the failure mode is *punctuation and digits*, fixed
> by wrapping the run in the right `Directionality` rather than by string hacking.

### 6.10 Typography / Nastaliq
**`google_fonts` 8.2.1** (flutter.dev). "Supports HTTP fetching, caching, and asset bundling."
`GoogleFonts.lato()`, `GoogleFonts.getFont('Lato')`, `GoogleFonts.latoTextTheme()`. For release:
download the exact weights, drop them in e.g. `assets/google_fonts/`, list the folder in
`pubspec.yaml` — **"matching font files found in assets are prioritized over HTTP fetching."**
License registration is on us:
```dart
LicenseRegistry.addLicense(() async* {
  final license = await rootBundle.loadString('google_fonts/OFL.txt');
  yield LicenseEntryWithLineBreaks(['google_fonts'], license);
});
```
The README makes **no specific mention of non-Latin script support**, and I could not read the
Noto Nastaliq Urdu specimen page (Google Fonts is a JS SPA — it returned only the title). **So: do
not rely on `GoogleFonts` runtime fetch for Nastaliq.** Bundle the TTF directly.
> **FLUTTER (recommended for us):** declare Noto Nastaliq Urdu as a plain bundled family in
> `pubspec.yaml` under `flutter: fonts:` and reference it as
> `TextStyle(fontFamily: 'NotoNastaliqUrdu')`. **Nastaliq is a steeply-sloped calligraphic script —
> it needs roughly 1.8–2.2× line height** where a Latin face needs 1.4, or descenders of one line
> will collide with the next. Set `height: 2.0` and generous `TextStyle(leadingDistribution:
> TextLeadingDistribution.even)` on Noha body text and verify visually with a long stanza. Also set
> `fontFeatures`/`fontFamilyFallback: ['NotoNastaliqUrdu', 'NotoSans']` so Latin glyphs inside an
> Urdu string don't fall back to a random system face.

### 6.11 Audio (Noha playback)
**`just_audio` 0.10.6** (Apache-2.0/MIT). "Feature-rich audio player for Android, iOS, macOS, web,
Linux and Windows." Play/pause/seek/stop, **speed** (e.g. 2.0×), volume, **gapless playlists** via
`setAudioSources()` (add/insert/remove/reorder during playback), **clipping** (start/end points),
loop modes (off / one / all), shuffle. Sources: https/http/file URLs, assets, byte streams.
Streams: `positionStream`, `playerStateStream`, `processingStateStream`.
Companion: **`just_audio_background`** for lockscreen controls + media notification;
**`audio_service`** for advanced background needs.
```dart
final player = AudioPlayer();
await player.setUrl('https://foo.com/bar.mp3');
player.play();
```
> **FLUTTER:** `positionStream` is what drives a **karaoke-style Noha line highlighter** — map
> position → active stanza index → `AnimatedDefaultTextStyle` on that line. `clipping` lets us mark
> stanza boundaries. `just_audio_background` is mandatory: people play noha with the screen off.

### 6.12 QR (donation)
**`qr_flutter` 4.1.0** (theyakka.com). `QrImageView(data:, version: QrVersions.auto, size:,
gapless:` **default true** `, embeddedImage:, eyeStyle:, dataModuleStyle:, errorCorrectionLevel:
QrErrorCorrectLevel.*)`. **Published 3 years ago** — stable but not actively updated; 2.33k likes,
1.6M downloads. `eyeStyle`/`dataModuleStyle` let us shape the corner eyes and dots and recolor them.
> **FLUTTER:** for a dark donation screen, do **not** invert the QR — many scanners fail on
> light-on-dark. Render the QR on a white/near-white rounded card (`#f5f5f5`, radius 20, padding 20)
> floating on the dark background, use `errorCorrectionLevel: QrErrorCorrectLevel.H` so the
> `embeddedImage` (our silver Alam) doesn't break scanning, and cap `embeddedImageSize` to ~20% of
> the QR.

### 6.13 Notifications
**`flutter_local_notifications` 22.3.0** (dexterx.dev, BSD-3, 7.3k likes). `initialize()`, `show()`,
**`zonedSchedule()`** (timezone-aware), `periodicallyShow()`, `cancel()`/`cancelAll()`;
`NotificationDetails` / `AndroidNotificationDetails` (channels, importance, priority) /
`DarwinNotificationDetails`. **Android 13+ requires `POST_NOTIFICATIONS`**; scheduling needs
`RECEIVE_BOOT_COMPLETED` plus `SCHEDULE_EXACT_ALARM` or `USE_EXACT_ALARM`. iOS prompts on init.
Requires Flutter SDK ≥ 3.38.1.
> **FLUTTER:** `zonedSchedule` is exactly right for "majlis starts in 1 hour" reminders computed on
> device (no server push needed for scheduled events). Pair with FCM only for ad-hoc announcements.

### 6.14 State management (as implied by the ecosystem's own authorities)
- **`flutter_bloc` 9.1.1** — `BlocBuilder`, `BlocListener`, `BlocProvider`, `BlocConsumer`,
  `RepositoryProvider`; Flutter Favorite.
- **`flutter_riverpod` 3.4.2** — "reactive caching and data-binding framework"; `@riverpod`
  annotation, `ConsumerWidget`, automatic loading/error states.
- **`provider`** / **`flutter_hooks`** (Remi Rousselet, per the podcast index).
> For an app of this size, Riverpod's automatic `AsyncValue` loading/error states map 1:1 onto the
> skeleton/empty/error screens flutterlibrary.com treats as first-class.

### 6.15 Other names surfaced by this cluster worth knowing
From FlutterGems' widget-library index (all real pub.dev packages, verbatim descriptions):
`getwidget` ("pre-build 1000+ UI components"), `shadcn_ui` and `shadcn_flutter` (shadcn ported to
Flutter), `forui` ("minimalistic widgets for desktop & touch"), `styled_widget` (method-chained
widget tree), `nb_utils`, `assorted_layout_widgets` (`ColumnSuper`, `RowSuper`, `FitHorizontally`,
`WrapSuper`), `bruno` (enterprise components), `tdesign_flutter` (Tencent), `flutter_glow`,
`neon_widgets`, `quds_ui_kit` ("animating icons, buttons, texts, transitions"),
`animated_styled_widget`, `gradient_ui_widgets`, `arna`, `platform_ui`, `adaptive_platform_ui`,
`exui` ("widget extensions, no dependencies"), `widget_toolkit`, `nes_ui` (retro), `libadwaita`,
`stockholm` (desktop).
From the fluttercomponentlibrary component pages: **`slide_to_act: ^2.0.2`**.
From the podcast: **`flex_color_scheme`**, **`built_value`/`built_collection`**, **Shorebird**,
**Serverpod**, **Stac** (server-driven UI).
> Of these, only three are plausible for us: **`flex_color_scheme`** (rigorous dark theme
> generation), **`assorted_layout_widgets`** (if we hit `Column` overflow pain), and **Shorebird**
> (OTA Dart patches). The rest are either wrong-aesthetic (`getwidget`, `neon_widgets`, `nes_ui`) or
> impose a whole design language we'd have to fight (`shadcn_flutter`, `forui`, `bruno`).

---

## 7. What these sites do that Flutter can't do easily (flag list)

1. **CSS `backdrop-filter` on arbitrary scroll content, cheaply.** Flutter's `BackdropFilter` is
   "relatively expensive" and blurs everything in the ancestor clip. **Alternative:** clip tightly
   with `ClipRRect`, keep glass surfaces small and few (≤2 on screen), or fake it with a pre-blurred
   image asset behind a translucent container. For blurring a single widget use `ImageFiltered`.
2. **True CSS-grid `subgrid` / masonry with reflow.** `flutter_staggered_grid_view` gets close but
   the quilted/woven patterns are fixed repeat patterns, not content-driven reflow. **Alternative:**
   `MasonryGridView` (1-column tiles, content heights) — accept it and design for it.
3. **Web-style `mix-blend-mode` across sibling DOM layers.** Flutter has `BlendMode` on
   `ShaderMask`/`ColorFiltered`/`BackdropFilter` but blending across independently-scrolling layers
   requires a saveLayer and gets expensive. **Alternative:** bake the blend into an asset, or use a
   fragment shader.
4. **SVG animation (SMIL) and advanced SVG features.** `flutter_svg` is SVG **1.1** static only.
   **Alternative:** Rive or Lottie for animated vector; `CustomPainter` for path draw-on.
5. **Lottie feature parity with After Effects.** Explicitly "the same feature set as Lottie Android"
   — expressions, some effects and mattes are unsupported. **Alternative:** Rive, or ask the designer
   to restrict to the supported AE subset.
6. **Fragment shaders everywhere.** Impeller-dependent, first-frame compile cost, and older Android
   devices in India (a real constraint for this audience) may struggle. **Alternative:** ship a
   static gradient/noise fallback behind a device-tier or `MediaQuery.disableAnimations` check.
7. **Scroll-linked "sticky + morph" choreography as smooth as a good web build.** Doable via
   `SliverPersistentHeader` + a `delegate` reading `shrinkOffset`, but it's manual. **Alternative:**
   `SliverAppBar.large` + `FlexibleSpaceBar` covers 80% of the need for free.
8. **Nastaliq justification/kashida.** Flutter's text engine does not do Arabic-script justification
   with kashida elongation. **Alternative:** left/right-align (`TextAlign.start`), never
   `TextAlign.justify`, on Urdu text — justified Nastaliq in Flutter looks wrong.

---

## Direct applications to Anjuman Gulzar-e-Qasmi

1. **Splash — Rive Alam reveal, not a static PNG.** Copy the `animated-app-with-rive` architecture:
   a `.riv` with a silver Alam whose strokes draw on, plus a slow blurred-shape background layer.
   Total 1400ms: strokes 0→900ms, then a metallic sheen sweep 900→1400ms.
   **FLUTTER:** `RiveAnimation.asset` + `StateMachineController`; sheen fallback if no `.riv` =
   `ShaderMask` over an SVG with a `LinearGradient([#8a8a8a, #f2f2f2, #8a8a8a])` whose
   `GradientTransform` x-offset is driven by an `AnimationController` (1400ms,
   `Curves.easeInOutCubic`). Never a `bounceOut` — this is a standard, not a toy.

2. **Splash → Home handoff via `Hero` + `FadeThroughTransition`.** The Alam shrinks from
   screen-centre to the 32px app-bar mark. **FLUTTER:** `Hero(tag: 'alam')` on both, with
   `MaterialApp(theme: ThemeData(pageTransitionsTheme: …FadeForwardsPageTransitionsBuilder()))`.
   Duration `Durations.extralong1` (700ms), `Easing.emphasizedDecelerate`
   `Cubic(0.05,0.7,0.1,1.0)`. Push with `pushReplacement` so back doesn't return to splash.

3. **Language picker (Urdu / Roman Urdu / English) — a real screen, not a settings toggle.** Three
   large cards, each rendering its own script as the preview (اردو / Urdu / English) so the user
   picks by recognition. Selecting one **animates the whole app's direction**.
   **FLUTTER:** cards use `AnimatedContainer(duration: Durations.short4 /*200ms*/, curve:
   Easing.standard)` for the selected border (1px `#3a3a3a` → 1.5px `#c8102e`). On confirm, set the
   locale via Riverpod → `MaterialApp.locale` → `GlobalWidgetsLocalizations.delegate` flips
   `TextDirection` app-wide for free. Every padding in the app must already be
   `EdgeInsetsDirectional` for this to work.

4. **Onboarding — `PageView` with parallax, no dots-as-decoration.** 3 pages. Background art moves at
   0.4× the page delta while foreground text moves at 1.0× — the classic depth trick.
   **FLUTTER:** `PageView` + `AnimatedBuilder(animation: pageController)` reading
   `pageController.page` to compute per-layer `Transform.translate(Offset(-delta * 0.4 * width, 0))`.
   Page indicator = a `Row` of `AnimatedContainer`s (200ms, `Easing.standard`) that widen from 6px to
   22px and go `#3a3a3a` → `#c8102e` when active.

5. **Login / Register — the Rive state-machine feedback loop.** Idle → `isLoading` on submit →
   `trigger error` (shake + red) or `trigger success` (checkmark) on response. Adds emotional weight
   to an otherwise dead screen and removes the need for a spinner.
   **FLUTTER:** `SMIBool('isLoading')`, `SMITrigger('error')`, `SMITrigger('success')`. Pure-Flutter
   fallback: `flutter_animate` `.shake(hz: 4, duration: 400.ms)` on the form column for errors.
   Field focus: `AnimatedContainer` 200ms, border `#262626` → `#c8102e`, plus a 0→1 opacity
   `BoxShadow(color: Color(0x33c8102e), blurRadius: 16, spreadRadius: 0)`.

6. **Application-status screen — a vertical timeline, not a progress bar.** Submitted → Under review
   → Approved. Reuse the `timeline-tile` pattern from the component index: a rail of connected dots
   where completed nodes are `#c8102e` filled, the current node **pulses**, and future nodes are
   `#3a3a3a` hollow.
   **FLUTTER:** `CustomPainter` for the rail; current-node pulse =
   `.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1.0, end: 1.12, duration:
   1200.ms, curve: Curves.easeInOut)` plus a second expanding ring at `.fadeOut()`. Keep it slow —
   1200ms, not 600ms.

7. **Home dashboard — `SliverAppBar.large` with a stretch-on-overscroll hero.** Collapsing header
   carrying the Alam + "Anjuman Gulzar-e-Qasmi · est. 1933", with a `#c8102e → #0b0b0b` vertical
   gradient and a 6% noise texture over it (the FlutterBricks promo-card trick).
   **FLUTTER:** `SliverAppBar(expandedHeight: 260, pinned: true, stretch: true,
   stretchTriggerOffset: 100.0, flexibleSpace: FlexibleSpaceBar(collapseMode:
   CollapseMode.parallax, stretchModes: [StretchMode.zoomBackground, StretchMode.blurBackground]))`.
   Below it, the content sections enter staggered on first build:
   `AnimateList(interval: 70.ms, effects: [FadeEffect(duration: 400.ms, curve: Curves.easeOutCubic),
   MoveEffect(begin: Offset(0, 24), end: Offset.zero)])`.

8. **"Next majlis" countdown card — glass over the red gradient.** This is the one place glass earns
   its cost, because there's a gradient behind it.
   **FLUTTER:** `ClipRRect(radius 24) → BackdropFilter(ImageFilter.blur(18,18)) →
   Container(color: Colors.white.withOpacity(0.05), border: white @ 8%, 1px)`. The countdown digits
   change with a `AnimatedSwitcher(duration: Durations.short3 /*150ms*/, transitionBuilder:` a
   vertical slide+fade `)` — digits roll upward like a departure board.

9. **Majlis list → detail via `OpenContainer` container-transform.** The list card physically expands
   into the detail screen. **This is the single highest-impact "premium" cue we can add.**
   **FLUTTER:** `animations` package `OpenContainer` — but **override the white defaults**:
   `closedColor: Color(0xFF171717)`, `openColor: Color(0xFF0B0B0B)`, `middleColor: Color(0xFF121212)`,
   `closedElevation: 0`, `openElevation: 0`, `closedShape: RoundedRectangleBorder(BorderRadius
   .circular(20))`, `transitionType: ContainerTransitionType.fadeThrough`,
   `transitionDuration: Duration(milliseconds: 450)`. Leaving `closedColor: Colors.white` will flash
   white — that is the default and it will look broken on our theme.

10. **Majlis list — date rail + sticky month headers.** Group by Hijri month with
    `SliverPersistentHeader(pinned: true)` per month; each card carries a leading date block
    (Hijri big, Gregorian small). Past events desaturate rather than disappear.
    **FLUTTER:** `.animate().saturate(begin: 1, end: 0.25)` held at `target: 1` for past events, or
    simply `ColorFiltered(colorFilter: ColorFilter.matrix(greyscale))`. Loading state = `shimmer`
    with `baseColor: #171717, highlightColor: #262626, period: 1800ms`, direction following locale.

11. **Noha reader — the flagship screen.** Urdu Nastaliq body in `Directionality(TextDirection.rtl)`
    with `height: 2.0`, `TextAlign.start` (**never `justify`**), a Roman-Urdu toggle that
    cross-fades in place, and adjustable font size.
    **FLUTTER:** bundle `NotoNastaliqUrdu` as a pubspec font (do **not** rely on `google_fonts`
    runtime fetch — Google Fonts' specimen page is JS-only and I could not confirm axis support;
    bundling also gives offline reliability). Script toggle =
    `AnimatedSwitcher(duration: Durations.medium2 /*300ms*/, child: Text(key: ValueKey(script), …))`
    with a `FadeThroughTransition` as the `transitionBuilder`. Font-size slider drives
    `AnimatedDefaultTextStyle(duration: Durations.short4)`. Stanza separators = a 1px `#262626` rule
    with a small centred `#c8102e` diamond.

12. **Noha reader — synced audio highlight.** When a recitation exists, `just_audio`'s
    `positionStream` maps to the active stanza; that stanza lifts to full opacity while others sit at
    58%, and the list auto-scrolls.
    **FLUTTER:** `StreamBuilder<Duration>(stream: player.positionStream)` →
    `AnimatedDefaultTextStyle(duration: 250.ms, curve: Curves.easeOutCubic)` +
    `Scrollable.ensureVisible(ctx, duration: 400.ms, curve: Curves.easeInOutCubic, alignment: 0.35)`.
    Add `just_audio_background` so playback survives screen-off. Waveform/scrubber can borrow the
    `audio-waveform` component idea via a `CustomPainter` over amplitude buckets.

13. **Gallery — quilted mosaic + `PhotoViewGallery` with Hero.** Grid uses
    `SliverQuiltedGridDelegate(crossAxisCount: 4, repeatPattern: QuiltedGridRepeatPattern.inverted,
    pattern: [QuiltedGridTile(2,2), QuiltedGridTile(1,1), QuiltedGridTile(1,1), QuiltedGridTile(1,2)])`
    so it reads as a magazine spread. Tap → full-screen zoomable viewer.
    **FLUTTER:** `flutter_staggered_grid_view` for the grid; `cached_network_image` with
    `memCacheWidth` set and `fadeInDuration: 300.ms, fadeInCurve: Curves.easeOutCubic`;
    `PhotoViewGallery.builder` with `heroAttributes: PhotoViewHeroAttributes(tag: photoId)` matching
    the grid's `Hero`. Placeholder = shimmer block, **not** a spinner. Background of the viewer:
    `#000` at 100%, chrome fades out after 2.5s idle via `AnimatedOpacity(duration: 400.ms)`.

14. **Donation QR — a light card floating on black.** Full-bleed dark screen, a single
    `#f5f5f5` rounded card (radius 24, padding 24) containing `QrImageView(data: upiUri,
    errorCorrectionLevel: QrErrorCorrectLevel.H, embeddedImage: AssetImage('alam.png'),
    embeddedImageStyle: size ≈ 20% of QR)`, plus a "Copy UPI ID" row with a
    press-scale micro-interaction and a confirmation snackbar.
    **FLUTTER:** card entrance `.animate().fadeIn(400.ms).scaleXY(begin: 0.94, end: 1.0, curve:
    Curves.easeOutCubic)`; copy button `AnimatedScale(scale: pressed ? 0.96 : 1.0, duration: 100ms
    /*Durations.short2*/)`. Do **not** invert the QR to dark — scanner reliability drops.

15. **Committee — portrait grid with `MasonryGridView`, and a bottom-sheet detail.** Tapping a member
    opens a draggable sheet with photo, role, tenure, and tap-to-call/WhatsApp.
    **FLUTTER:** `showModalBottomSheet(isScrollControlled: true, backgroundColor: Colors.transparent,
    builder: …DraggableScrollableSheet(initialChildSize: 0.55, minChildSize: 0.4, maxChildSize: 0.92,
    snap: true))`; the sheet body is a `ClipRRect` (top radius 28) over `#171717` with a 40×4
    `#3a3a3a` grab handle. Sheet motion should use `Easing.emphasizedDecelerate` at
    `Durations.long2` (500ms) for the reverent, weighty feel. Wolt's `wolt_modal_sheet` is the
    package alternative if we need multi-page sheets.

16. **Notifications & majlis reminders — scheduled locally.** `flutter_local_notifications`
    `zonedSchedule()` fires "Majlis at Imambara X begins in 1 hour" without a server.
    **FLUTTER:** request `POST_NOTIFICATIONS` on Android 13+ and declare `RECEIVE_BOOT_COMPLETED` +
    `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM`; use one `AndroidNotificationChannel` per category
    (Majlis / Announcements / Enrollment) so users can mute selectively. In-app notification list
    gets swipe-to-dismiss via `Dismissible` with a `#c8102e` background reveal.

17. **Empty / error / maintenance states as designed screens.** flutterlibrary.com ships *five* of
    these in its free tier — Empty Notifications, Empty Cart, Empty Inbox, Error 404, Under
    Maintenance. Build ours: Empty Majlis ("No majlis scheduled this month"), Empty Gallery, No
    Connection, Application Pending. Each is a centred SVG line-illustration in `#3a3a3a` with a
    `#c8102e` accent stroke, a headline, one sentence, one action.
    **FLUTTER:** illustration `.animate().fadeIn(500.ms).moveY(begin: 12, end: 0, curve:
    Curves.easeOutCubic)`; keep it still after entrance — no looping idle animation on an error
    screen, that reads as anxious.

18. **App shell & theme discipline.** One `StatefulShellRoute.indexedStack` (go_router) for the 5
    tabs so scroll positions persist; one `ThemeData` (optionally generated with
    `flex_color_scheme`) declaring the whole palette; **zero** hard-coded colors in widgets. Bottom
    nav uses the "curved / raised inset" idea from FlutterBricks: a `CustomPainter` path with a
    centre notch, icons that scale 1.0→1.12 and tint `#8a8a8a`→`#e63946` over
    `Durations.short4` (200ms) with `Easing.standard`. Optionally drive the icons from a single Rive
    state machine, as `animated-app-with-rive` does.

---

*Sources read directly: flutterlibrary.com (+6 sub-pages), flutterbricks.com (+/features),
itsallwidgets.com (+/podcast), fluttercomponentlibrary.com/sitemap.xml (+2 component pages),
producthunt.com/products/flutter-component-library, apps.apple.com listing id6475196036,
fluttergems.dev/widget-library-ui-framework, docs.flutter.dev (i18n, animations), api.flutter.dev
(Curves, Durations, Easing, SliverAppBar, BackdropFilter, PageTransitionsTheme), raw.githubusercontent
Flutter source (curves.dart, motion.dart), and pub.dev pages/API docs for the 19 packages named above.*
