#!/usr/bin/env bash
# Stand the whole backend up again on a DIFFERENT Firebase project.
#
# Written 2026-08-15, while the original project (anjuman-gulzar-e-qasimi) was
# suspended along with the Google account that owned it. It is the "if the
# appeal fails" path, and it exists so that path costs an hour rather than a
# week.
#
# It is safe to read and safe to dry-run. It changes nothing until you pass a
# project id, and it refuses to run against the suspended project by accident.
#
#   bash scripts/migrate_to_new_project.sh --dry-run
#   bash scripts/migrate_to_new_project.sh agq-app-2026
#
# WHAT IT CANNOT DO, and you must not expect it to:
#   * It cannot recover Auth accounts. Members re-register; the committee
#     re-approves. At the time of writing that is 2 admins and 1 test member,
#     because all real content was always going to be entered through the CMS.
#   * It cannot recover the old project id, so the *.web.app URL changes and
#     the printed QR code must be regenerated (step 7).
#   * It cannot attach billing. Blaze is required for Cloud Functions and
#     Storage; do that in the console first.
set -euo pipefail
cd "$(dirname "$0")/.."

DEAD_PROJECT=anjuman-gulzar-e-qasimi
DRY=0
PROJECT=""

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    -*)        echo "unknown flag: $arg" >&2; exit 2 ;;
    *)         PROJECT="$arg" ;;
  esac
done

say()  { printf '\n\033[1m%s\033[0m\n' "$*"; }
run()  { if [ "$DRY" = 1 ]; then printf '   would run: %s\n' "$*"; else "$@"; fi; }

if [ "$DRY" = 0 ] && [ -z "$PROJECT" ]; then
  echo "usage: $0 <new-firebase-project-id> [--dry-run]" >&2
  exit 2
fi
if [ "$PROJECT" = "$DEAD_PROJECT" ]; then
  echo "refusing: $DEAD_PROJECT is the SUSPENDED project. Pass the new id." >&2
  exit 2
fi

say "0. Preconditions"
cat <<'EOF'
   Do these in the console FIRST, signed in as the NEW owner account:
     a. Create the Firebase project.
     b. Attach the Blaze plan  (Functions and Storage require it).
     c. Set a budget alert at USD 5 and USD 20  (docs/16, constraint C4).
     d. Firestore -> Create database -> production mode -> region asia-south1.
        The region is PERMANENT and docs/04 assumes Mumbai.
     e. Storage -> Get started -> same region.
     f. Authentication -> Sign-in method -> enable Email/Password ONLY.
        Do NOT enable Google sign-in: ADR-0001 keeps Sign in with Apple out of
        scope precisely because no third-party login is offered.
     g. Add an Android app with applicationId  com.anjumangulzareqasimi.app
        and a second with  com.anjumangulzareqasimi.app.dev
        Register the release signing SHA-1 and SHA-256 for both.

   The new account should be an ESTABLISHED Google account with real history,
   never a Gmail created minutes ago -- that is what got the last one flagged.
EOF
[ "$DRY" = 1 ] || read -rp "   Done all of the above? [y/N] " ok
[ "$DRY" = 1 ] || [ "$ok" = y ] || { echo "stopping."; exit 1; }

say "1. Sign the CLI in as the new owner"
run npx --yes firebase-tools login --reauth

say "2. Point the working tree at the new project"
run npx --yes firebase-tools use --add "$PROJECT"

say "3. Regenerate firebase_options for both flavours"
# flutterfire writes lib/firebase_options_*.dart, which carry the API key, the
# app ids and the bucket. Nothing else in lib/ hardcodes them.
run npx --yes flutterfire_cli configure \
  --project="$PROJECT" \
  --out=lib/firebase_options_prod.dart \
  --android-package-name=com.anjumangulzareqasimi.app \
  --platforms=android,ios
run npx --yes flutterfire_cli configure \
  --project="$PROJECT" \
  --out=lib/firebase_options_dev.dart \
  --android-package-name=com.anjumangulzareqasimi.app.dev \
  --platforms=android,ios

say "4. Deploy the authorization boundary FIRST"
# Before any data exists. A database that is briefly world-writable while the
# functions deploy is not a risk worth taking for thirty seconds of ordering.
run npx --yes firebase-tools deploy --project "$PROJECT" \
  --only firestore:rules,firestore:indexes,storage

say "5. Deploy the callables"
run npm --prefix functions ci
run npm --prefix functions run build
run npx --yes firebase-tools deploy --project "$PROJECT" --only functions

say "6. Update the build config"
cat <<EOF
   Edit config/prod.json and config/dev.json:
     AGQ_WEB_BASE_URL = https://$PROJECT.web.app
   And the fallback literal in
     lib/features/admin/data/admin_config_repository.dart  (_fallbackSite)
   Then re-run:  grep -rn "$DEAD_PROJECT" config lib docs public
   Every hit is a URL that still points at the suspended project.
EOF

say "7. Hosting, then the QR code"
run npx --yes firebase-tools deploy --project "$PROJECT" --only hosting
cat <<EOF
   The download URL has CHANGED, so any printed QR code is now wrong.
   Regenerate it against  https://$PROJECT.web.app/get  and reprint before
   the event. public/app/install-qr.png is the file members scan.
EOF

say "8. Rebuild, verify, publish"
cat <<'EOF'
   flutter build apk --release --flavor prod -t lib/main_prod.dart \
     --dart-define-from-file=config/prod.json --split-per-abi \
     --obfuscate --split-debug-info=build/symbols/1.0.0
   bash scripts/publish_apk.sh
   python scripts/e2e_live.py        # 12 live checks against the NEW backend
EOF

say "9. Re-create the committee"
cat <<'EOF'
   a. Register the first admin through the app like any member.
   b. Promote them by hand ONCE, in the Firestore console:
        roles/{uid}   ->  { approved: true, admin: true }
      The rules read this mirror, so the portal opens on the next launch.
   c. From then on use the in-app admin portal for everyone else --
      setAdminRole enforces the two-admin minimum and writes the audit trail.
EOF

say "10. Turn the alarm back on"
cat <<EOF
   .github/workflows/uptime.yml hardcodes the API key, project id and site.
   Update all three to the new project, or the probe will keep reporting the
   suspended one as down forever and you will learn to ignore it.
EOF

say "Done."
