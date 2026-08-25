# 11 — Release Playbook

> **Status:** Authoritative for everything between "the code compiles" and "a member has it on their
> phone": versioning, signing, build commands, CI (GitHub Actions for Android, Codemagic for iOS),
> the Play Console walkthrough in order, App content declarations, listing copy, screenshots,
> reviewer notes and demo accounts, rollout, rollback, and the later organization transfer. `§`
> references point into [16-RESEARCH-FINDINGS.md](16-RESEARCH-FINDINGS.md), which outranks this file.
> Privacy *answers* are owned by [12-PRIVACY-COMPLIANCE.md](12-PRIVACY-COMPLIANCE.md); this file only
> says where to paste them.

---

## 1. Versioning

`pubspec.yaml` line 9 is the single source of truth: `version: <build-name>+<build-number>`. Flutter
maps `build-name` → Android `versionName` / iOS `CFBundleShortVersionString`, and `build-number` →
Android `versionCode` / iOS `CFBundleVersion`.

| Component | Rule |
|---|---|
| `MAJOR` | Only a change a shipped client cannot tolerate — a `schemaVersion` bump, a removed field, a changed auth state machine. Always paired with raising `config/app.minSupportedVersion`. |
| `MINOR` | New screen, feature or capability. Backwards compatible. |
| `PATCH` | Fixes, copy, tuning, content. No new surface. |
| Pre-production | `0.x.y` for the whole closed-testing period. `1.0.0` is the first production release, nothing earlier. |
| `build-number` | **Monotonic forever, never reused, never reset.** Play permanently rejects a `versionCode` it has already seen — including one from a deleted draft. |

**CI owns the build number:** `1000 + github.run_number` in the `android-release` workflow. The offset
leaves room for the hand-made Day 0–3 builds and makes a CI artefact instantly distinguishable from a
laptop one. Consequence: **never rename or recreate that workflow file** — `run_number` resets with
the file name; if it must be recreated, raise the offset above the highest number Play has seen and
record it here. Local builds pass `--build-number=1` and are never uploaded to any track. The
hand-made Day-0 AAB in `build/` carries `versionCode 2001` and **must never be uploaded**; nothing has
reached Play, so CI starts cleanly at 1001.

**Force-update contract.** `config/app.minSupportedVersion` is a build-name string (`"1.2.0"`). The
client compares build-name only, numerically, segment by segment; the build number is ignored. Below
the minimum the app shows the blocking update screen and nothing else. This is the only true kill
switch we have (§13).

**Tagging.** A release is cut by tagging `v<build-name>` on `main`. `CHANGELOG.md` moves its
`## [Unreleased]` block to `## [1.0.0] — YYYY-MM-DD` in the same commit as the `pubspec.yaml` bump.
No tag, no release.

---

## 2. Signing and secrets

### 2.1 Generate the upload key — once, on a trusted machine, never in CI

```bash
keytool -genkeypair -v \
  -keystore agq-upload.jks -storetype PKCS12 \
  -keyalg RSA -keysize 4096 -validity 10000 \
  -alias agq-upload \
  -dname "CN=Anjuman Gulzar E Qasimi, OU=App, O=Anjuman Gulzar E Qasimi, L=Prayagraj, ST=Uttar Pradesh, C=IN"
```

`-validity 10000` ≈ 27 years, past Play's "valid beyond 22 Oct 2033" requirement. Passphrase ≥ 20
characters, generated, not remembered; the same value for store and key password is fine.

`android/app/build.gradle.kts` already reads `android/key.properties` (git-ignored) and falls back to
the debug keystore when absent, so a fresh clone still builds. Four lines:

```properties
storeFile=agq-upload.jks
storePassword=<from the password manager>
keyAlias=agq-upload
keyPassword=<from the password manager>
```

`storeFile` resolves via `file()` inside `:app`, so the keystore lives at `android/app/agq-upload.jks`.
`.gitignore` blocks `*.jks`, `*.keystore` and `**/android/key.properties` — **verify with
`git check-ignore -v android/app/agq-upload.jks` before the next commit.**

### 2.2 Into CI, as base64, never committed

```bash
base64 -w 0 agq-upload.jks > agq-upload.jks.b64                                    # Git Bash
```
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("agq-upload.jks")) | Out-File -Encoding ascii agq-upload.jks.b64
```

Paste the single line into the GitHub secret, then delete the `.b64`. Decode at build time only, into
`android/app/` or `build/`, never a tracked directory.

| Secret | Contents |
|---|---|
| `ANDROID_KEYSTORE_BASE64` / `_PASSWORD` / `ANDROID_KEY_ALIAS` / `_PASSWORD` | the keystore and its credentials |
| `GOOGLE_SERVICES_JSON_PROD` · `GOOGLE_SERVICES_JSON_DEV` | base64 of each flavor's `google-services.json` |
| `FIREBASE_OPTIONS_DART_PROD` | base64 of `lib/firebase_options_prod.dart` |
| `PROD_CONFIG_JSON` | base64 of `config/prod.json`, the `--dart-define-from-file` payload |
| `PLAY_SERVICE_ACCOUNT_JSON` | Play Developer API service-account key for automated upload |

Firebase client config is **public by design** — it is in every shipped binary; it is kept out of git
only so dev and prod can never be crossed. `--dart-define` is **not** a secret store (§J): values are
recoverable from the binary. Server secrets live in Google Secret Manager.

### 2.3 Back it up — twice, offline

Losing the upload key is recoverable (Play resets it) but costs days; losing it without Play App
Signing is terminal. **Copy A** on an encrypted USB held by the technical lead; **Copy B** on an
encrypted USB held by a named committee office-holder at a different address. Each copy holds the
`.jks`, a plain-text file with alias and both passwords, the two SHA-256 fingerprints from §2.4, and
a dated note explaining what they are. Never in the password manager's file store, Drive, WhatsApp or
email. Record custodians and date in `docs/14-ADMIN-GUIDE.md` the day it is done.

### 2.4 Play App Signing — two keys, and the one everybody forgets

Enrol at app creation (§6 step 6). Google then holds the **app signing key**; we hold the **upload
key**. Two different SHA-256 fingerprints exist — ours from
`keytool -list -v -keystore agq-upload.jks -alias agq-upload`, Google's from *App integrity → App
signing*. **Both go into the Firebase Android app** (App Check / Play Integrity) **and into
`assetlinks.json`.** Using only the upload key is the single most common cause of "App Links work in
debug and break in production" (§D).

---

## 3. Build commands

`config/prod.json` is git-ignored; `config/prod.example.json` is committed and documents every key
(`FLAVOR`, `FIREBASE_PROJECT_ID`, `HOSTING_BASE_URL`, `APP_CHECK_ENFORCED`).

```bash
flutter build appbundle --release --flavor prod --target lib/main_prod.dart \
  --dart-define-from-file=config/prod.json \
  --obfuscate --split-debug-info=build/symbols/$VERSION \
  --build-number=$BUILD_NUMBER
```

`$VERSION` is `<build-name>+<build-number>` (`build/symbols/1.0.0+1014`). Output:
`build/app/outputs/bundle/prodRelease/app-prod-release.aab`. **`--obfuscate` without
`--split-debug-info` is refused by the tool; `--split-debug-info` without archiving the output is
worse than not obfuscating — every crash report for that build becomes permanently unreadable (§4.3).**

iOS is the same shape with `flutter build ipa … --export-options-plist=ios/ExportOptions.plist`.
Flutter flavors on iOS are **Xcode schemes**: schemes literally named `prod` and `dev` must exist in
`ios/Runner.xcodeproj`, each with its own xcconfig and `GoogleService-Info.plist` copy phase, or
`--flavor prod` fails unhelpfully. Deployment target **15.0** (§B); uploads must be built with
**Xcode 26 / iOS 26 SDK** (§A4).

| Purpose | Command |
|---|---|
| Size against the 25 MB budget | `flutter build appbundle --analyze-size --target-platform android-arm64 --flavor prod --target lib/main_prod.dart` |
| Install the AAB on a real device (mandatory R8 smoke test) | `bundletool build-apks --bundle=…aab --connected-device --ks=android/app/agq-upload.jks --ks-key-alias=agq-upload` → `install-apks` |
| Permission audit | `bundletool dump manifest --bundle=…aab \| grep -i permission` → expect `INTERNET` and `POST_NOTIFICATIONS` **only**; no `READ_MEDIA_*` (`16 §C — Permissions`), no `com.google.android.gms.permission.AD_ID`, no `QUERY_ALL_PACKAGES` |
| Donation guardrail | `grep -rn "upi://" lib/` must return nothing (`AC-DON-1`) |

**Always smoke-test the release AAB on a real device** (§J). R8 with `isShrinkResources = true` is on;
aggressive shrinking breaks plugins in ways no debug build reveals.

---

## 4. CI — Android on GitHub Actions

Linux runners, effectively free (§J). Three jobs, gated in order.

```yaml
# .github/workflows/android-release.yml
name: android-release
on:
  push: { tags: ['v*'] }
  workflow_dispatch:
    inputs: { track: { description: internal | alpha | production, default: internal } }
env:
  FLUTTER_VERSION: '3.44.9'      # pinned; never 'stable', never a beta (§B)
  JAVA_VERSION: '17'
jobs:
  verify:                        # checkout + setup-java@temurin + subosito/flutter-action, then:
    runs-on: ubuntu-latest
    steps:
      - run: flutter pub get && flutter gen-l10n
      - run: dart format --output=none --set-exit-if-changed .
      - run: flutter analyze --fatal-infos
      - run: flutter test --coverage
  rules:                         # checkout + setup-node@22 — the highest-value tests we have (§I)
    runs-on: ubuntu-latest
    steps:
      - run: npm ci --prefix functions && npm ci --prefix test/rules
      - run: npx firebase-tools emulators:exec --only firestore,storage "npm test --prefix test/rules"
  build:
    needs: [verify, rules]
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with: { distribution: temurin, java-version: '${{ env.JAVA_VERSION }}' }
      - uses: subosito/flutter-action@v2
        with: { flutter-version: '${{ env.FLUTTER_VERSION }}', channel: stable, cache: true }
      - name: Materialise secrets
        run: |
          echo "${{ secrets.ANDROID_KEYSTORE_BASE64 }}" | base64 -d > android/app/agq-upload.jks
          printf 'storeFile=agq-upload.jks\nstorePassword=%s\nkeyAlias=%s\nkeyPassword=%s\n' \
            "${{ secrets.ANDROID_KEYSTORE_PASSWORD }}" "${{ secrets.ANDROID_KEY_ALIAS }}" \
            "${{ secrets.ANDROID_KEY_PASSWORD }}" > android/key.properties
          echo "${{ secrets.GOOGLE_SERVICES_JSON_PROD }}" | base64 -d > android/app/src/prod/google-services.json
          echo "${{ secrets.FIREBASE_OPTIONS_DART_PROD }}" | base64 -d > lib/firebase_options_prod.dart
          mkdir -p config && echo "${{ secrets.PROD_CONFIG_JSON }}" | base64 -d > config/prod.json
      - name: Resolve version
        run: |
          echo "BUILD_NAME=$(grep '^version:' pubspec.yaml | sed 's/version: *//' | cut -d+ -f1)" >> $GITHUB_ENV
          echo "BUILD_NUMBER=$(( 1000 + ${{ github.run_number }} ))" >> $GITHUB_ENV
      - run: flutter pub get && flutter gen-l10n
      - run: |
          flutter build appbundle --release --flavor prod --target lib/main_prod.dart \
            --dart-define-from-file=config/prod.json \
            --obfuscate --split-debug-info=build/symbols/$BUILD_NAME+$BUILD_NUMBER \
            --build-number=$BUILD_NUMBER
      - run: cd build/symbols && zip -r ../../symbols-$BUILD_NAME+$BUILD_NUMBER.zip .
      - uses: softprops/action-gh-release@v2      # Release assets never expire; artifacts do
        with:
          files: |
            build/app/outputs/bundle/prodRelease/app-prod-release.aab
            symbols-*.zip
```

**§4.1 Why symbols go on the Release, not the artifact.** Actions artifacts expire after 90 days;
obfuscated crash reports arrive for years. Attaching `symbols-<version>.zip` to the GitHub Release
makes it permanent and version-addressed. Deleting a symbols archive is data destruction — treat it
like the keystore.

**§4.2 Upload to Play.** Final step uses `PLAY_SERVICE_ACCOUNT_JSON`, `track` from
`inputs.track`, `status: inProgress`, `userFraction` per §12. Pin any third-party action to a commit
SHA. **The first upload to any track must be done by hand** — the service account cannot create a
release on a track that has never been used.

**§4.3 Symbol archive rule (non-negotiable).** Every artefact that leaves CI for *any* track has its
`build/symbols/<build-name>+<build-number>/` archived to the matching Release **in the same run**. If
the archive step fails, the release fails. There is no "we will upload them later".

---

## 5. CI — iOS on Codemagic (no Mac required)

Free tier: **500 macOS M2 minutes/month** ≈ 25–40 builds of this size (§J). Prerequisites: the
**$99/yr** Apple Developer Program membership, and an **App Store Connect API key** (Users and Access
→ Integrations, *App Manager* role) whose `.p8` is **downloadable exactly once** — store it beside the
keystore backups with its Issuer ID and Key ID.

```yaml
# codemagic.yaml
workflows:
  ios-release:
    name: AGQ iOS release
    instance_type: mac_mini_m2
    max_build_duration: 45
    integrations: { app_store_connect: AGQ_ASC_KEY }
    environment:
      flutter: 3.44.9
      xcode: 26.0                                   # iOS 26 SDK, required since 28 Apr 2026 (§A4)
      cocoapods: default
      groups: [firebase-ios, agq-config]
      ios_signing: { distribution_type: app_store, bundle_identifier: org.anjumangulzareqasmi.app }
    scripts:
      - name: Materialise config
        script: |
          echo $GOOGLE_SERVICE_INFO_PLIST | base64 --decode > ios/Runner/GoogleService-Info.plist
          mkdir -p config && echo $PROD_CONFIG_JSON | base64 --decode > config/prod.json
      - script: flutter pub get && flutter gen-l10n
      - name: Build IPA
        script: |
          flutter build ipa --release --flavor prod --target lib/main_prod.dart \
            --dart-define-from-file=config/prod.json \
            --obfuscate --split-debug-info=build/symbols/$FCI_BUILD_ID \
            --build-number=$(($PROJECT_BUILD_NUMBER + 1000))
    artifacts: [build/ios/ipa/*.ipa, build/symbols/**]
    publishing:
      app_store_connect: { auth: integration, submit_to_testflight: true, beta_groups: [Committee] }
```

Keep Android and iOS build numbers **independent** — separate stores, separate histories;
synchronising them creates gaps Play later rejects.

---

## 6. Play Console setup — in order

Steps 1–7 are **Day 0**. Step 12 is **Day 3** and is the most schedule-critical action in the project.

| # | Step | Detail |
|---|---|---|
| 1 | Create the developer account | **Personal**, $25 one-time (client decision 6). Legal name must match the ID. |
| 2 | Identity verification | Government ID + address; can take 48 h. Nothing else starts until it clears. |
| 3 | **Developer verification** | Separate from step 2. Must be complete by **30 Sep 2026** or face global removal (§A2). Confirm *both* show verified. |
| 4 | Account details | Developer name `Anjuman Gulzar E Qasimi`; support email a mailbox the committee actually reads; website = the Firebase Hosting URL. |
| 5 | Create app | Default language **English (India) – en-IN**, type **App**, **Free** (irreversible — a free app can never become paid). |
| 6 | **Enrol in Play App Signing** | Now, at creation. Copy both SHA-256 fingerprints into Firebase and `assetlinks.json` (§2.4). |
| 7 | Recruit testers | **≥ 16 people** for a 12-tester requirement (§6.1). Collect exact Google account addresses. |
| 8 | Create the closed track | `Closed testing → Create track`. Manage the list via a Google Group; email lists rot. |
| 9 | Store listing (draft) | §8. Draftable before any binary exists. |
| 10 | App content declarations | §7. All must be complete before *any* track reaches production — do them early. |
| 11 | Content rating (IARC) | §7.4. Mandatory since 15 Jul 2026 (§C). |
| 12 | **Day 3 — first closed-testing upload** | Starts the 14-day clock. Must install, open, register and not crash; it need not be finished. |
| 13 | Send opt-in links | Each tester opens the URL, accepts, **and installs from Play**. Confirm installs; do not assume. |
| 14 | Days 4–17 | Ship updates freely to the same track — the clock does not restart on a new build, only (we assume, §6.1) on a tester-count drop. |
| 15 | Apply for production access | Google reviews the application; allow several days. |
| 16 | Production release | Staged rollout, §12. |

### 6.1 The 12 testers × 14 continuous days requirement

Personal accounts created after 13 Nov 2023 need **at least 12 testers opted in continuously for 14
days** before production access (§A5). Organization accounts are exempt — which is why we transfer
later, not now (§14). What "continuous" costs in practice:

- The counter measures **opted-in testers**, not installs and not active users. A tester who opts out,
  or is removed from the list, drops the count.
- Assume the 14 days **restart** if the count falls below 12 at any point (`UNVERIFIED` — `08` R-Q2;
  Google does not document it). Plan on that basis: it is what turns a 3-week launch into a 6-week
  launch. **Therefore recruit 16** — four spares is the cheapest insurance here.
- Testers must opt in with the **same Google account signed in on their device**. In this community
  that is the number-one cause of "I clicked the link and nothing happened" — walk each tester through
  it once, in person or on a call, on Day 3.
- Keep a tracked list (name, Google account, opt-in date, install date) in `docs/14-ADMIN-GUIDE.md`,
  not in someone's head.
- Nothing about the 14 days depends on a finished build. **Upload on Day 3 whatever exists** — the
  shell with onboarding, auth and the Noha Library is exactly what Day 3 of the roadmap delivers.

---

## 7. App content declarations

Play Console → **Policy → App content**. An incomplete section blocks production even when everything
else is ready.

| Section | Our answer |
|---|---|
| Privacy policy | `https://<site>.web.app/privacy` — live before answering |
| App access | **All or some functionality is restricted** → three instruction sets (§10.2) |
| Ads | **No.** No ad SDK is approved and `google_mobile_ads` is forbidden ([15-AI-EXECUTION-CONTRACT.md](15-AI-EXECUTION-CONTRACT.md) §4) |
| Content rating | IARC questionnaire, §7.4 |
| Target audience and content | **18 and over only.** No other age band ticked (§C) |
| News apps · COVID-19 · Government apps · Health apps | No |
| Data safety | §7.1; canonical answers in [12-PRIVACY-COMPLIANCE.md](12-PRIVACY-COMPLIANCE.md) §12 |
| **Financial features** | **"My app doesn't provide any financial features."** §7.3 |
| Advertising ID | **Not used.** Confirm no `AD_ID` permission in the merged manifest (§3) |
| Data deletion | **Yes** + `https://<site>.web.app/delete-account` (§A3) |

**7.1 Data safety — the exact field list.** Declared **collected, not shared**, purposes *App
functionality* and *Account management*, all required except the photo: `displayName` (Name) ·
`email` (Email address) · `phoneE164`/`phoneRaw` (Phone number) · `address` (Address) · `yearOfBirth`
(Other info) · `photoUrl` (Photos, *optional*) · FCM registration token (Device or other IDs). Plus
*encrypted in transit* → **Yes**; *users can request deletion* → **Yes** + the URL. No analytics, no
crash reporting and no ad SDK ship in Phase 1, so nothing is declared under Analytics, Advertising or
Crash logs. **Google actively audits declared versus actual behaviour** (§C) — the form, the policy
and the binary must agree, and adding a field to `users/{uid}` changes this form in the same release.

**7.2 Evidence.** Screenshot every completed App content page into `docs/store/play-app-content/` and
commit it. Eleven months later this is the only record of what was answered.

**7.3 Financial features — declare none.** The Donate screen is a static QR image plus a copyable UPI
ID: no SDK, no WebView checkout, no `upi://` URI, and it unlocks nothing (`16 §C — Donations`,
guardrail 3). Play's Payments policy explicitly excludes **tax-exempt donations** from Play Billing.
**UNVERIFIED** (`16 §C — Donations`, unresolved item): whether a passive donation QR falls under
Play's *Crowdfunding* category — Google's docs are silent; the
conservative reading is that it does not, since the app neither collects nor routes funds. If a
reviewer asks, answer with §10.4 verbatim rather than amending the app. Never claim the UPI badge —
that is for NPCI-accredited implementations only.

**7.4 IARC — expected answers.** No violence, sexuality, language, controlled substances or gambling.
**Users interact / UGC shared with others: No** — members never publish, only committee admins do, and
a profile photo is visible only to its owner and admins. Shares location: No. Digital purchases: No.
Expected outcome is the lowest band (Everyone / PEGI 3). A low content rating alongside an 18+ target
audience is normal: the rating describes content, the audience describes who we build for.

---

## 8. Store listing copy

Play's default listing is **English (India)**; add a localised **Urdu (ur)** listing. If Urdu is
absent from the store-listing language picker (`UNVERIFIED` — check at submission), keep the Urdu
paragraph inside the en-IN description instead. Roman Urdu has no store locale anywhere (§E) and
stays an in-app preference.

**App name** (30 max): `Anjuman Gulzar E Qasimi` *(22)* · **Short description** (80 max) *(78)*:
`Majlis timings, noha library and notices for the Anjuman, Allahabad — est. 2024`

**Full description (en-IN)**
```
The official app of Anjuman Gulzar E Qasimi, Allahabad (Prayagraj) — serving the community since 2024.

MAJALIS AND EVENTS — Timings, venues and Hijri dates for every majlis, with the day's programme at the
top of the home screen throughout the azadari season. Directions open in your maps app.

NOHA LIBRARY — Read nohas in Urdu (Nastaliq) or Roman Urdu and switch between the two without losing
your line. Search by title, poet or reciter. Keep favourites available offline.

GALLERY — Photographs and video from the Anjuman's programmes, organised by album.

NOTICES — Announcements from the committee, delivered as a notification and kept in a permanent
history so nothing is missed.

COMMITTEE — Contact the right office-holder directly.

THREE LANGUAGES — English, Urdu and Roman Urdu, switched with one tap on any screen. Urdu is set in
Nastaliq, right-to-left, as it should be.

MEMBERSHIP — Registering in the app is your membership application, which the committee reviews.
While your application is under review you can use the Noha Library and the Gallery in full.

The app is free, carries no advertising and asks for no payment. Donations, if you choose to make one,
are made outside the app using the UPI details shown on the Donate screen.

Anjuman Gulzar E Qasimi · Allahabad (Prayagraj), Uttar Pradesh, India · Established 2024
```

**Urdu (ur)** — name `انجمن گلزارِ قاسمی`, short description
`مجالس کے اوقات، نوحہ لائبریری اور انجمن کی اطلاعات — الہ آباد، قیام 2024`
```
انجمن گلزارِ قاسمی، الہ آباد (پریاگ راج) کی سرکاری ایپ — قیام 2024۔

مجالس اور پروگرام — ہر مجلس کے اوقات، مقام اور ہجری تاریخ۔ ایامِ عزا میں دن کا پروگرام ہمیشہ ہوم
اسکرین پر سرِفہرست۔

نوحہ لائبریری — نوحے اردو (نستعلیق) اور رومن اردو میں پڑھیے، ایک ہی جگہ دونوں کے درمیان تبدیلی کیجیے،
عنوان، شاعر یا نوحہ خواں سے تلاش کیجیے، اور پسندیدہ نوحے آف لائن محفوظ رکھیے۔

گیلری — انجمن کے پروگراموں کی تصاویر اور ویڈیو، البم کے اعتبار سے۔

اطلاعات — کمیٹی کے اعلانات، نوٹیفکیشن کے ساتھ اور مکمل ریکارڈ ایپ کے اندر محفوظ۔

کمیٹی — متعلقہ عہدیدار سے براہِ راست رابطہ۔

تین زبانیں — انگریزی، اردو اور رومن اردو، کسی بھی اسکرین پر ایک ٹیپ سے۔

رکنیت — ایپ میں رجسٹریشن ہی رکنیت کی درخواست ہے، جس کا جائزہ کمیٹی لیتی ہے۔ جائزے کے دوران بھی نوحہ
لائبریری اور گیلری مکمل طور پر استعمال کی جا سکتی ہیں۔

یہ ایپ مفت ہے، اس میں کوئی اشتہار نہیں، اور کسی ادائیگی کا مطالبہ نہیں کیا جاتا۔
```

**App Store (English only** — App Store Connect offers no Urdu localisation, `UNVERIFIED`; append the
Urdu paragraph to the English description**)**

| Field | Value |
|---|---|
| Name (30) / Subtitle (30) | `Anjuman Gulzar E Qasimi` / `Majalis, nohas and notices` *(26)* |
| Keywords (100, comma-separated, **no spaces**, never repeat the app name) | `majlis,noha,azadari,muharram,shia,anjuman,allahabad,prayagraj,ahlulbayt,imambargah,urdu` *(87)* |
| Promotional text (170, updatable without review) | `Muharram 1448 programme is now live in the app.` |
| Category | Primary **Lifestyle**, secondary **Reference** |

---

## 9. Screenshots

| Asset | Spec |
|---|---|
| Play icon | 512 × 512 PNG, 32-bit, ≤ 1 MB |
| Play feature graphic | 1024 × 500 PNG/JPEG, **no alpha**, required |
| Play phone | 2–8 accepted; we ship **8** at **1080 × 2400** (9:16). Min edge ≥ 320 px, max edge ≤ 3840 px, long edge ≤ 2× short |
| Play tablet | Only if tablet support is claimed. **Phase 1 is phone-only** — skip, accept the "not designed for tablets" note |
| App Store | 6.9″ iPhone set (1290 × 2796 or 1320 × 2868), up to 10. Re-confirm the required device classes in App Store Connect at submission — Apple changes them (`UNVERIFIED`) |

**The eight frames, in order:** (1) Home in season, today's majlis and countdown · (2) Majalis list
with Hijri labels and the "approx." marker visible · (3) Event detail · (4) Noha Library search ·
(5) Noha reader mid-way through the Urdu ⇄ Roman control · (6) Gallery grid · (7) the language
chooser with all three scripts on screen — this one frame explains the product · (8) About, with the
Alam and `Allahabad · Est. 2024`. Captured for **en** and **ur** on Play, en only on the App Store.

**Rules.** Real seeded content only — no lorem, no placeholder names, no "coming soon". The Donate
screen is **not** in the set; it is described in the reviewer notes instead. No device frames implying
another OS, no store badges, no overlay promising a feature the build lacks (Play removes listings for
this). Check Nastaliq at capture: no clipping, no RTL ellipsis, no `letterSpacing` (§E). Capture on a
real 1080 × 2400 device so the shaders and perf tier shown are the ones users get.

---

## 10. Reviewer notes and demo accounts

The app is entirely behind a login and adds a second gate on top. **A reviewer who does not understand
the tiering will report the locked features as a broken app.** Both stores require working credentials
(§C: Play *App access*; Apple Guideline 2.1) that are reusable, non-expiring, valid from any country
and able to **bypass OTP** — which they do naturally, because OTP is a *registration* step, not a
login step: a pre-seeded account with `emailVerified: true` signs straight into its resolved state.

### 10.1 The three seeded accounts

Written directly by `scripts/seed_reviewer_accounts.ts` (Admin SDK) against **prod** before submission.

| Account | State | Purpose |
|---|---|---|
| `agq.review.member@gmail.com` | `users/{uid}.status='approved'`, `role='member'`, `roles/{uid}={admin:false,approved:true}`, Auth `emailVerified:true` | The full member experience. **Permanently approved; never enters the admin queue.** |
| `agq.review.pending@gmail.com` | `status='pending'`, `roles/{uid}={admin:false,approved:false}`, `applications/{uid}.status='pending'` | Shows the tiered browsing state so the reviewer sees it is intentional |
| `agq.review.admin@gmail.com` | `status='approved'`, `role='admin'`, admin claim | The committee portal. Promoted at submission, demoted when review completes (§10.5) |

One password for all three, ≥ 16 characters, in the password manager, rotated after each review cycle.
These UIDs are on the "do not delete" list in `docs/14-ADMIN-GUIDE.md`.

### 10.2 Play — App access instruction sets

**1 — Approved member (start here)**
```
Username: agq.review.member@gmail.com   Password: <password>
1. Open the app, choose any language, tap through the three intro screens, tap "Sign in".
2. Enter the credentials above. No OTP or verification code is required for this account.
3. This account is permanently approved and reaches every member feature: Majalis, Noha Library,
   Gallery, Announcements, Committee, Donate, Profile and Settings.
```

**2 — Pending member (the approval gate)**
```
Username: agq.review.pending@gmail.com   Password: <password>
This account demonstrates intended behaviour, not a fault. Anjuman Gulzar E Qasimi is a membership
organisation established in 2024. Registering in the app IS the membership application, and a
committee administrator approves or rejects it.

While an application is under review the member enters the real app and can use the Noha Library and
the Gallery in full. Other sections show a lock icon; tapping one opens an explanatory sheet naming
the feature and the review status. This is deliberate, is explained to the user on the home screen,
and is not an error state or a dead end. To see the full app, use instruction set 1.
```

**3 — Committee administrator**
```
Username: agq.review.admin@gmail.com   Password: <password>
Sign in as above, then Settings → "Admin portal" (visible only to administrators). The portal manages
events, nohas, announcements, gallery albums, committee members and membership applications. It is a
committee-only area of the same app; ordinary members never see it.
```

### 10.3 Apple — App Review Information notes

Put the approved member in the demo-account fields and the other two in the notes, then add:

```
Anjuman Gulzar E Qasimi is a religious community organisation in Allahabad (Prayagraj), India,
established 2024. The app serves its members.

WHY THE APP REQUIRES AN ACCOUNT — The app publishes the organisation's programme, member directory
and photographs of community gatherings. That material concerns identifiable members of a religious
community, and we are required — by Indian data-protection law and by GDPR Article 9(2)(d) for our
members abroad — to keep it available only to members. It is not an artificial wall around otherwise
public content.

SIGN IN WITH APPLE — The app uses only our own email-and-password account system and no third-party
or social login, so Guideline 4.8 does not apply.
```

### 10.4 The donation note — required for both stores

```
DONATE SCREEN — Anjuman Gulzar E Qasimi is a registered non-profit religious organisation. The Donate
screen displays a static UPI QR image and a copyable UPI ID alongside the organisation's legal name
and registration number.

The app does not process, initiate, route or record any payment. There is no payment SDK, no web
checkout, no deep link that pre-fills an amount, and no receipt. Funds are collected entirely outside
the app by the donor's own banking application. Nothing is unlocked, granted or changed by donating:
no badge, no tier, no content, no removal of ads (the app has none).

Google Play: the Payments policy excludes tax-exempt donations from Play Billing, so Play Billing is
not used and no financial feature is declared.

Apple: Guideline 3.2.2(iv) requires apps raising money for charitable purposes to be free and to
collect funds outside the app. This app is free and collects funds outside the app.
```

### 10.5 Operating rules

1. The approved and admin accounts never pass through the normal application queue; they are written
   directly and are exempt from the approval workflow.
2. Promote `agq.review.admin` at submission and demote it the moment review passes — the min-2-admins
   invariant guarantees the demotion never leaves the organisation without administrators.
3. Schedule submissions when the pending queue holds only seeded synthetic applications. A reviewer
   exploring the portal must not be able to reject a real member.
4. Rotate the shared password after every review cycle.
5. **Residual risk, accepted and recorded:** a reviewer holds admin rights over production content for
   the review's duration. Guideline 2.1 requires access to all functionality, and a dev-project build
   is not a substitute because the reviewer must review the shipped binary. The audit log
   ([05-SECURITY.md](05-SECURITY.md) §11) records everything they do.

---

## 11. Pre-submission checklist

| ✔ | Check |
|---|---|
| ☐ | `flutter analyze --fatal-infos` zero issues; `flutter test` and the rules unit tests green on the emulator |
| ☐ | Version bumped, `CHANGELOG.md` section dated, tag pushed |
| ☐ | AAB built with `--obfuscate --split-debug-info`; **symbols attached to the GitHub Release** |
| ☐ | AAB installed via `bundletool` on a real budget Android device and exercised (R8 smoke test) |
| ☐ | Manifest: `INTERNET` + `POST_NOTIFICATIONS` only — no `READ_MEDIA_*`, `AD_ID` or `QUERY_ALL_PACKAGES` |
| ☐ | `grep -rn "upi://" lib/` empty; app size measured against the 25 MB budget |
| ☐ | Three locales walked end to end, RTL mirroring correct, no overflow at 200 % text scale |
| ☐ | Pseudo-locale build shows zero unbracketed strings |
| ☐ | **Both** SHA-256 fingerprints in Firebase and `assetlinks.json`; App Links verified on a production-signed build |
| ☐ | App Check in enforcement with clean metrics for ≥ 1 week (§D) |
| ☐ | Privacy policy and deletion URLs live, reachable without login, matching actual behaviour |
| ☐ | Three reviewer accounts seeded and signed into on a clean device; OTP confirmed bypassed |
| ☐ | Pending queue holds only synthetic applications |
| ☐ | Data safety, Financial features, Target audience, Content rating, Data deletion saved and screenshotted into `docs/store/` |
| ☐ | Reviewer notes §10.2–10.4 pasted into both consoles |
| ☐ | Screenshots regenerated from **this** build |
| ☐ | Firebase budget alerts at $5 and $20 still active (§D) |
| ☐ | `config/app.minSupportedVersion` does not lock out the build being shipped |

---

## 12. Staged rollout

| Stage | Fraction | Hold | Promote when |
|---|---|---|---|
| 1 | **1 %** | 24 h | No new crash cluster; Android vitals stable |
| 2 | **5 %** | 24 h | Same, plus no spike in failed application submissions |
| 3 | **20 %** | 48 h | Same |
| 4 | **50 %** | 48 h | Same |
| 5 | **100 %** | — | — |

Play's bad-behaviour thresholds are a user-perceived crash rate of **1.09 %** and a user-perceived ANR
rate of **0.47 %**; exceeding either risks demotion in Play's surfaces, so treat them as ceilings, not
targets. **Halt immediately** on: crash-free sessions below **99.0 %**; any crash in the auth state
machine, the approval path or `deleteAccount`; any report of a member seeing another member's data
(that is a breach event under [05-SECURITY.md](05-SECURITY.md) §12, not a bug); any report of Nastaliq
rendering wrongly on an untested device class. **Never start a rollout in the 72 hours before
Ashura** — the app is at peak use and there is no room to fix anything.

---

## 13. Rollback

**There is no rollback on Google Play.** A published version cannot be withdrawn from devices that
already have it. In order of reach:

1. **Halt the staged rollout.** Stops further distribution; does nothing for devices already updated.
2. **Raise `config/app.minSupportedVersion`** to the last good build name — every device on the bad
   build hits the blocking update screen on next launch. Instantaneous and server-side, and our real
   kill switch. It only helps if a good build is still live, so never halt a rollout without one.
3. **Roll forward.** Fix, bump the patch, build with a **new, higher** build number, release at 1 %
   again. Re-uploading the old AAB is impossible — its `versionCode` is consumed.
4. **Lockdown rules** ([05-SECURITY.md](05-SECURITY.md) §12) if the defect exposes data rather than
   crashing. They deliberately keep `config/app` readable so step 2 still works.
5. **Delete the offending Cloud Function** if the defect is server-side; the client already treats a
   missing callable as a recoverable error.

Every rollback is written into `CHANGELOG.md` and gets a regression test in the same PR as the fix.

---

## 14. Later: transfer to an organization account

After production is stable, never during launch.

| Prerequisite | Note |
|---|---|
| **D-U-N-S number** | Required for organization Play accounts. Free from Dun & Bradstreet; allow **up to 30 days**. Organization name and address must match the D-U-N-S record exactly. |
| Registration evidence | The Anjuman's society/trust certificate. `UNVERIFIED` (§Unresolved item 1): whether a religious trust/society certificate is on Google's accepted India organization-verification list. **Check before starting the D-U-N-S effort.** |
| $25 registration fee | The transfer flow requires the receiving account's **transaction ID** for it |
| Both accounts in good standing | No policy strikes on either side |

Installs, ratings, reviews and the Play App Signing key move with the app; users see nothing. Once on
an organization account the 12 × 14 requirement no longer applies (§A5). The **Firebase / Google Cloud
project is a separate transfer** — move billing and IAM ownership in the same window, Cloud project
first, Play listing second, or app and backend end up owned by different people. On **Apple** an
individual membership cannot be converted in place: the organization enrols separately ($99/yr, its
own D-U-N-S) and the app moves via App Store Connect's app-transfer flow (`UNVERIFIED` — confirm the
current preconditions first). Update the developer name, contact address and the privacy policy's
data-fiduciary identity in the same week ([12-PRIVACY-COMPLIANCE.md](12-PRIVACY-COMPLIANCE.md) §6).

---

## 15. Open questions

1. **Play Urdu store locale** (§8). *Recommendation:* check on Day 0 while drafting; if absent, ship
   the Urdu paragraph inside the en-IN description — permitted, and costs nothing.
2. **Crowdfunding declaration** (§7.3). *Recommendation:* declare no financial features; if Play
   queries it, reply with §10.4 verbatim rather than amending the app.
3. **Organization verification documents** (§14). *Recommendation:* resolve before committing to
   D-U-N-S; a rejected document after a 30-day wait costs a month.
4. **Automated Play upload** (§4.2). *Recommendation:* stay manual for the first three releases so the
   console flow is understood; a broken upload automation during a season release is worse than a
   manual one.
5. **Apple membership timing.** iOS is "ready", not shipped, in Phase 1. *Recommendation:* buy the $99
   membership only when an iOS release is scheduled — the App Store Connect API key cannot exist
   before it, and the download-once `.p8` makes early creation a liability.

## Sideload releases (the live channel since 2026-08-21)

The launched APKs carry `versionCode 1001` (armeabi-v7a) and `2001` (arm64)
because they were built with `--split-per-abi`, which adds `abi × 1000` to the
build number. **Every later sideload build must use the same recipe**, or the
installer refuses it as a downgrade on every phone that has the app:

```
flutter build apk --release --flavor prod -t lib/main_prod.dart   --dart-define-from-file=config/prod.json --split-per-abi   --obfuscate --split-debug-info=build/symbols/$VERSION
bash scripts/publish_apk.sh        # refuses unsigned or stale files
firebase deploy --only hosting
```

Bump `version:` in `pubspec.yaml` (both halves) and `kAppVersion` in
`lib/core/notifications/push_repository.dart` together; `test/push_token_test.dart`
fails if they drift.
