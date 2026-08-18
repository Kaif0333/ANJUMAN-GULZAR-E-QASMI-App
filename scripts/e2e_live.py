"""End-to-end against the LIVE backend.

Proves the deployed rules and callables behave the way the emulator suites say
they do — the one thing 54 rules tests and 71 function tests cannot tell us,
because they all run against emulators.
"""
import json
import time
import urllib.error
import urllib.request

KEY = json.load(
    open(r"c:/Anjuman App/android/app/src/prod/google-services.json", encoding="utf-8")
)["client"][0]["api_key"][0]["current_key"]
IDT = "https://identitytoolkit.googleapis.com/v1"
FN = "https://asia-south1-gulzaar-83b23.cloudfunctions.net"
FS = ("https://firestore.googleapis.com/v1/projects/gulzaar-83b23"
      "/databases/(default)/documents")

def post(url, body, token=None):
    h = {"Content-Type": "application/json"}
    if token:
        h["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=json.dumps(body).encode(), headers=h)
    try:
        return json.load(urllib.request.urlopen(req, timeout=90)), None
    except urllib.error.HTTPError as e:
        return None, e.read().decode()[:300]

def read(path, token):
    req = urllib.request.Request(f"{FS}/{path}",
                                 headers={"Authorization": f"Bearer {token}"})
    try:
        urllib.request.urlopen(req, timeout=60)
        return "ALLOWED"
    except urllib.error.HTTPError as e:
        return f"DENIED({e.code})"


def read_published(collection, token):
    """LIST the way a real client would: filtered to status == 'published'.

    A BARE list on a collection whose read rule tests `resource.data.status`
    is denied by Firestore's static analysis no matter what the collection
    holds -- the query could return drafts, so the rules refuse it outright.
    That denial is the anti-scraping design doing its job, not an outage.
    Only a query that provably stays inside the rule can be allowed, which
    is exactly the filter every client screen sends.
    """
    q = {"structuredQuery": {
        "from": [{"collectionId": collection}],
        "where": {"fieldFilter": {
            "field": {"fieldPath": "status"},
            "op": "EQUAL",
            "value": {"stringValue": "published"}}},
        "limit": 1}}
    body = json.dumps(q).encode()
    req = urllib.request.Request(FS.rsplit("/documents", 1)[0] + "/documents:runQuery",
                                 data=body,
                                 headers={"Authorization": f"Bearer {token}",
                                          "Content-Type": "application/json"})
    try:
        urllib.request.urlopen(req, timeout=60)
        return "ALLOWED"
    except urllib.error.HTTPError as e:
        return f"DENIED({e.code})"

ok = fail = 0
def check(label, got, want):
    global ok, fail
    good = got == want
    print(f"  [{'PASS' if good else 'FAIL'}] {label}: {got}")
    if good: ok += 1
    else: fail += 1

stamp = int(time.time())
email, pw = f"e2e.{stamp}@example.com", "TestPassw0rd!e2e"

print("1. A stranger registers")
r, err = post(f"{IDT}/accounts:signUp?key={KEY}",
              {"email": email, "password": pw, "returnSecureToken": True})
assert not err, err
uid, tok = r["localId"], r["idToken"]
print(f"   uid {uid[:10]}...")

r, err = post(f"{FN}/submitRegistration", {"data": {
    "displayName": "E2E Member", "phoneE164": f"+9198{stamp % 100000000:08d}",
    "phoneRaw": "98000 00000", "address": "Test address, Allahabad",
    "yearOfBirth": 1990, "isAdult": True, "localePref": "en"}}, tok)
check("application filed", "ALLOWED" if not err else f"FAILED {err}", "ALLOWED")

print("\n2. TIER 1 — what an unapproved member may read (ADR-0001)")
check("nohas (published, filtered)", read_published("nohas", tok), "ALLOWED")
check("nohas (unfiltered scrape)", read("nohas", tok), "DENIED(403)")
check("own record", read(f"users/{uid}", tok), "ALLOWED")

print("\n3. TIER 2 — must STILL be closed to an unapproved member")
check("events", read("events", tok), "DENIED(403)")
check("announcements", read("announcements", tok), "DENIED(403)")
check("committee (phone numbers!)", read("committee", tok), "DENIED(403)")
check("config/donation", read("config/donation", tok), "DENIED(403)")

print("\n4. PII — the roster is the crown jewel (threats T1/T2)")
check("list all members", read("users", tok), "DENIED(403)")
check("read the roles mirror of another", read("roles/other-uid", tok), "DENIED(403)")

print("\n5. PRIVILEGE — a member must not be able to decide or promote")
_, err = post(f"{FN}/decideApplication", {"data": {"uid": uid, "approve": True}}, tok)
check("self-approve via decideApplication", "DENIED" if err else "ALLOWED", "DENIED")
_, err = post(f"{FN}/setAdminRole", {"data": {"uid": uid, "admin": True}}, tok)
check("self-promote via setAdminRole", "DENIED" if err else "ALLOWED", "DENIED")

print("\n6. The member cleans up after itself (deleteAccount, Play A3)")
_, err = post(f"{FN}/deleteAccount", {"data": {}}, tok)
check("delete own account", "ALLOWED" if not err else f"FAILED {err}", "ALLOWED")

print(f"\n{'=' * 52}\nLIVE BACKEND: {ok} passed, {fail} failed")
