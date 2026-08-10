# 01 — Goals, Success Criteria and Non-Goals

> **Status:** Committed and binding. Every goal below is measurable and has a named measurement
> method; a goal without a number is not a goal. `00-VISION.md` says why we are building; this
> document says what "shipped and successful" means, and — equally binding — **what Phase 1 does
> not do**. Acceptance criteria per screen live in `02-SPECIFICATION.md`; how each number is
> verified lives in `09-QA-TEST-PLAN.md`. No agent may add scope from the non-goals list without a
> client decision recorded in `docs/adr/`.

---

## 1. Member-outcome goals

| ID | Goal | Success criterion | How measured |
|---|---|---|---|
| **G1** | A member finds tonight's majlis fast | **≤ 10 s** from tapping the launcher icon to reading start time **and** venue, on the reference budget device, warm start. Median of 5 trials, all 5 under 15 s. | Stopwatch script in `09-QA-TEST-PLAN.md`; "Today's Majlis" is the top slot of Home during the season, so this reduces to cold-start + one render. |
| **G2** | The app is fully usable offline | With the device in airplane mode after one prior online launch: Home, Majalis list + detail, all Noha titles and bodies, announcements and committee are readable. Zero screens show a spinner that never resolves; stale data is labelled, not hidden. | Airplane-mode pass over every route; `metadata.isFromCache` surfaced as an offline chip. |
| **G3** | First launch with no network is not a dead end | A fresh install with no connectivity shows the bundled seed content and a designed offline state — never an error screen, never an empty white page. | Fresh-install-in-airplane-mode test. |
| **G4** | Nobody misses a night because of a date bug | 100% of season events (1 Muharram → 8 Rabi-ul-Awwal) file under the correct Islamic night, including the 23:00→04:00 programmes and the two-events-on-one-Gregorian-date case. | Fixture set of the known hard nights (Shab-e-Ashur, Ashura + Sham-e-Ghareeban, Chehlum) run against the `localDayKey` computation; unit-tested server-side. |
| **G5** | Approval is felt immediately, not in an hour | From the admin tapping Approve to the member's app unlocking: **≤ 10 s** with the app foregrounded. Never the 1-hour ID-token TTL. | `users/{uid}/private/meta.refreshTime` listener → forced `getIdToken(true)`, plus the `/roles/{uid}` rules mirror. E2E across two devices. |
| **G6** | A pending member gets real value on night one | A `pending` account can read and search the entire Noha Library and Gallery, favourite nohas, and read them offline. Every locked destination stays visible in the nav and opens a respectful sheet — **zero** error screens, zero dead ends. | Rules unit tests for the pending principal (allow `nohas/**`, `gallery_albums/**`; deny everything else) **and** a manual pass over every locked entry point. |
| **G7** | The app works in all three languages, everywhere | Every screen renders correctly in `en`, `ur` (RTL, Nastaliq) and `ur_Latn` (LTR). Pseudo-locale build shows **zero** unbracketed strings. **Zero** overflow at 200% text scale. Zero Nastaliq clipping. | Pseudo-locale (`app_qps.arb`) build + a three-locale screenshot pass over every route; `16-RESEARCH-FINDINGS.md` §E rules enforced by review. |
| **G8** | Push actually arrives and lands in the right place | Publish → notification on device **p95 ≤ 60 s**. Tap opens the correct detail route from both backgrounded **and** terminated states. Permission asked at a moment of value, never at first launch. | Two-device E2E per notification type; `onEventPublished` / `onAnnouncementPublished` timing recorded. |

## 2. Committee-outcome goals

| ID | Goal | Success criterion | How measured |
|---|---|---|---|
| **G9** | Publishing is faster than the WhatsApp message it replaces | An admin creates and publishes a complete trilingual event — title, description, speaker, venue, time, Hijri label — in **≤ 2 minutes** on a phone. | Timed run with a real committee member during closed testing. |
| **G10** | Enrollment to decision is quick and traceable | Admin notified of a new application **≤ 60 s** after submission. Committee SLA: **median decision < 48 h**, p90 < 7 days. Every decision carries `decidedBy`, `decidedAt` and an append-only `history[]`. | `applications/{uid}.submittedAt → decidedAt` deltas, reviewed weekly for the first month. *Client-owned metric — the app makes it measurable and fast, the committee makes it happen.* |
| **G11** | The membership roll becomes trustworthy | 100% of approved records have a valid E.164 phone that dials, a non-empty address, and a `yearOfBirth`. Uniqueness enforced by `phoneIndex` / `emailIndex` sentinels — **zero** duplicate accounts. | Validation on write + a one-off audit query before launch and at day 90. |
| **G12** | Adoption | **≥ 60%** of the committee's own membership roll registered within 90 days of production release; **≥ 40%** of registered accounts open the app at least once in the week of Ashura. | Firebase Auth account count vs. the roll (see `00-VISION.md` §9 V1 — the denominator must be supplied). *Client-owned.* |

## 3. Engineering-quality goals

| ID | Goal | Success criterion | How measured |
|---|---|---|---|
| **G13** | 60 fps on a sub-₹10,000 Android | Frame build+raster **p50 ≤ 10 ms, p95 ≤ 16 ms, p99 ≤ 24 ms**; **zero** frames > 40 ms during scroll; RSS **< 250 MB**; cold start **< 2.5 s**. Measured in `--profile` on the reference device, not an emulator. | `flutter drive` + `TimelineSummary` with thresholds enforced in CI (`average_frame_build_time_millis`, `missed_frame_build_budget_count`). |
| **G14** | Download under 25 MB | Play delivery size **≤ 25 MB** per ABI. Expectation from research: 12–20 MB. Nastaliq shipped as an on-demand Play Asset Pack; all content imagery from Storage. | Play Console app-size report on the release AAB; measured, not estimated. |
| **G15** | Graceful degradation is designed, not accidental | The device tier (A/B/C) is decided at startup and every effect is gated by it; a `SchedulerBinding` jank watchdog permanently demotes a tier under sustained jank. Reduce-motion zeroes all spatial motion while keeping the same information. | Forced-tier builds run through the full route set; `MediaQuery.disableAnimationsOf` pass. |
| **G16** | Security Rules are proven, not assumed | 100% of the allow/deny matrix passes against the emulator for all five principals: unauthenticated, authenticated-unverified, **verified-but-pending**, approved member, admin — for both Firestore and Storage. Deployment is gated on this. | `@firebase/rules-unit-testing` v5 in CI. A rule change without a matching test is not mergeable. |
| **G17** | Reliability | **≥ 99.5%** crash-free sessions in the first 30 days of production. Zero unhandled exceptions on the auth, enrollment or approval paths. | Crashlytics, reviewed daily during closed testing. |
| **G18** | Predictable cost | **≤ ₹400/month** at 1,000–5,000 users. Budget alerts at **$5 and $20** live from day one. No unbounded `snapshots()` listener without a `limit()`; no full-resolution image served to a list. | Cloud Billing budget alerts + a listener/index audit before release. |
| **G19** | The code stays buildable by the next agent | `flutter analyze` zero issues; no `FirebaseFirestore.instance` outside a repository; no raw hex, `Duration`, `Curve` or user-facing string outside `lib/theme/` and `lib/l10n/`; all Material imports behind `lib/ui/ui.dart`. | Enforced by `15-AI-EXECUTION-CONTRACT.md` §5 and by lint/review on every commit. |

## 4. Compliance and release goals

| ID | Goal | Success criterion | How measured |
|---|---|---|---|
| **G20** | Zero Play policy rejections | First production submission accepted with **no** policy rejection and no data-safety follow-up. Requires: `targetSdk 36` (deadline **31 Aug 2026**), developer verification (**30 Sep 2026**), in-app **and** web account deletion, zero media permissions, no `QUERY_ALL_PACKAGES`, IARC completed at **18+**, Financial features declared **none**, reviewer notes citing the tax-exempt-donation carve-out, and a permanent pre-approved reviewer account plus a pending one. | `11-RELEASE-PLAYBOOK.md` pre-submission checklist, signed off item by item. |
| **G21** | The closed-testing clock is not the critical path | Early build in closed testing by **Day 3–4** with **12 testers**, running the mandatory **14 continuous days** in parallel with the build — not after it. | Play Console testers dashboard. |
| **G22** | Declared behaviour equals actual behaviour | The Data safety form, the trilingual privacy notice and the app collect exactly the same items for exactly the same purposes: name, email, phone, address, year of birth, photos, FCM token — collected, **not shared**. | Line-by-line diff of the form against the code before submission. |
| **G23** | DPDP-ready ahead of 14 May 2027 | Unbundled per-purpose consent records (`users/{uid}/consents/{purposeId}` with `version` and `noticeVersionHash`), working erasure with cascade, data export, a named grievance contact, and a written 72-hour breach runbook. | `12-PRIVACY-COMPLIANCE.md` checklist; erasure verified end-to-end. |
| **G24** | Member data never leaves the members | Gallery, committee directory and any member data readable only by an authenticated account, per the tier in `05-SECURITY.md`. No analytics SDK carrying identifiers; no ad SDK at all. | Rules tests (G16) + dependency audit against the forbidden list. |

---

## 5. Non-goals — what Phase 1 explicitly does NOT do

**These are decisions, not omissions.** Building any of them without a recorded client decision is a
contract violation (`15-AI-EXECUTION-CONTRACT.md` §1–2). Each has a home in the longer arc — see
`00-VISION.md` §7.

| # | Not in Phase 1 | Why not |
|---|---|---|
| N1 | **Payment gateway / in-app donations** (Razorpay, UPI intent, any payment SDK or WebView checkout) | The donation screen is a **static QR image + copyable UPI ID + instructions**, and nothing else. It unlocks nothing, uses the words "Donate"/"Support" only, and carries no `upi://pay` deep link with a prefilled amount. This is what keeps us inside Play's tax-exempt-donations carve-out and Apple 3.2.2(iv) with no IAP and no nonprofit accreditation. A gateway forfeits that position and adds PCI-adjacent obligations. |
| N2 | **Live streaming / in-app video playback** | Phase 1 shows a YouTube thumbnail grid and opens the YouTube app. No WebView, no embedded player, no stream-URL extraction (a ToS violation and a forbidden dependency). Zero ToS surface, zero WebView memory cost. |
| N3 | **Duas / Amaal / Ziyarat / Tasbeeh / Qur'an / prayer times / Qibla** | Real work, real content-sourcing and — for prayer times and Qibla — new device permissions and a new Data safety declaration. Deferred as a coherent release, not smuggled in one screen at a time. |
| N4 | **QR attendance** | Needs a scanner permission, a hot-write data path and physical process design during a juloos. Nothing in Phase 1 blocks it; attendance will be a subcollection, never a counter on the event document. |
| N5 | **Digital membership cards** | Purely a rendering of data Phase 1 already collects. Cheap later; a distraction now. |
| N6 | **In-app chat, comments, ratings, or any user-generated content** | **The single largest store-policy risk reduction available to us.** One-way content means: no moderation system, no in-app reporting flow, no blocking/muting requirements, no CSAE obligations, no abuse queue for volunteers to staff, and no path for a member to publish something the Anjuman did not sanction under the Anjuman's name. Play's UGC policy requires all of that machinery; keeping content admin-only means none of it applies. WhatsApp remains where conversation happens; the app is where the record lives. |
| N7 | **Multi-Anjuman / white-label / tenancy** | Collection roots are single-organisation by design. Paying a tenancy tax on every rule, query and index to serve a customer who does not exist would make the shipped product worse. A deliberate v2 project if it ever happens. |
| N8 | **Advanced analytics, funnels, cohorts, behavioural tracking** | Membership of a Shia organisation is Article 9 special-category data for EU/UK members. Identifier-carrying analytics is inconsistent with our Data safety answer ("not shared") and with `00-VISION.md` §8.4. Crash reporting for stability only. |
| N9 | **Google / Apple / any social sign-in** | Email + password only. Adding a third-party login makes Sign in with Apple mandatory (Guideline 4.8), introduces private-relay addresses that break the admin approval and mail flow, and adds a data-sharing disclosure. |
| N10 | **SMS OTP** | Email OTP only. India's DLT/TRAI registration for transactional SMS is a weeks-long organisational process with per-message cost, for no gain over email. |
| N11 | **A second local database** (Isar, Hive, drift) | Isar and original Hive are unmaintained. Firestore offline persistence with `CACHE_SIZE_UNLIMITED` plus `shared_preferences` covers every Phase 1 need. Revisit only if full-text search across three scripts is required. |
| N12 | **A real-time 3D engine** (Unity, Filament, `flutter_scene`, `three_js`) | Unshippable at our size and stability budget. "Maximum 3D" is delivered GPU-procedurally: shaders on small rects, `Matrix4` perspective, scroll-scrub, `CustomPainter`. A single dedicated full-screen 3D Alam route is **deferred pending `docs/adr/0017-3d-alam-route.md`** (0016 is already taken by the Blaze-plan record), which must approve `webview_flutter` + `model_viewer_plus` **and** the religious review of the model; it is not in Phase 1 until that ADR is Accepted. |
| N13 | **Web or tablet-optimised layouts** | Phone-first Android, with the same codebase kept iOS-ready. A tablet layout is not blocked but is not designed, tested or claimed. |
| N14 | **Custom domain, org Play account, App Store release** | Free Firebase subdomain and a personal Play account now; organisation transfer and iOS release follow production. Sequencing, not scope reduction. |
| N15 | **Member-to-member visibility of the roll** | Members never see each other's contact details. The committee directory (`committee/`) is published; the membership roll is not, and is never exported. |

---

## 6. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | **G12's denominator is unknown** — the roll size has not been supplied (`00-VISION.md` §9 V1). | Obtain before launch; until then treat G12 as directional and report absolute registration counts. |
| Q2 | **Which physical device is "the reference budget device"** for G1, G13 and G14? Every performance number is meaningless without one. | Nominate **two** sub-₹10,000 Android devices on the Impeller GLES path (Snapdragon 4-class / Dimensity 6300-class, 720p or 1080p) on Day 0 and pin them in `09-QA-TEST-PLAN.md`. All numbers are quoted against the slower one. |
| Q3 | **Is the 48-hour approval SLA (G10) something the committee will actually commit to?** The pending experience is designed so that missing it is not fatal, but the number should be theirs, not ours. | Confirm with the committee; if they prefer 72 h, change the number here rather than letting the app imply a promise nobody made. |
| Q4 | **Whether a passive donation QR falls under Play's "Crowdfunding" financial feature** — Google's documentation does not address it (`16-RESEARCH-FINDINGS.md` §C — Donations, and its `Unresolved / to verify` item 2). | Conservative read: it does not. If in doubt at submission time, declare it and explain in the reviewer notes; a declared-and-explained feature is far cheaper than an undeclared one. |
