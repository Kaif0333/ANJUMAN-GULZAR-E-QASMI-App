"""Regenerate firestore.rules and storage.rules from docs/05-SECURITY.md.

The document is authoritative (docs/15 §1). The two deployed files are the
fenced blocks in §5 and §6 with a header that says so. Editing the .rules
files by hand puts the deployed authorization boundary out of step with its
specification, which is the one thing a security document exists to prevent.

    python scripts/extract_rules.py          # rewrite both files
    python scripts/extract_rules.py --check  # exit 1 if either is stale
"""
import io
import re
import sys

DOC = "docs/05-SECURITY.md"
HEADER = {
    "firestore.rules": (
        "// GENERATED FROM docs/05-SECURITY.md §5 — that document is authoritative.\n"
        "// Edit the doc first, then run scripts/extract_rules.py. Hand-editing this\n"
        "// file puts the deployed authorization boundary out of step with its\n"
        "// specification.\n"
    ),
    "storage.rules": (
        "// GENERATED FROM docs/05-SECURITY.md §6 — that document is authoritative.\n"
        "// Edit the doc first, then run scripts/extract_rules.py. Hand-editing this\n"
        "// file puts the deployed authorization boundary out of step with its\n"
        "// specification.\n"
    ),
}
SERVICE = {
    "firestore.rules": "service cloud.firestore",
    "storage.rules": "service firebase.storage",
}


def block(doc: str, service: str) -> str:
    pat = re.compile(
        r"```[a-z]*\n(rules_version = '2';\n" + re.escape(service) + r".*?)```",
        re.S,
    )
    m = pat.search(doc)
    if not m:
        sys.exit(f"no fenced block for {service} in {DOC}")
    return m.group(1)


def main() -> int:
    check = "--check" in sys.argv
    doc = io.open(DOC, encoding="utf-8").read()
    stale = []
    for path, header in HEADER.items():
        want = header + block(doc, SERVICE[path])
        try:
            have = io.open(path, encoding="utf-8").read()
        except FileNotFoundError:
            have = ""
        if have == want:
            continue
        stale.append(path)
        if not check:
            io.open(path, "w", encoding="utf-8", newline="\n").write(want)
            print(f"wrote {path}")
    if check and stale:
        print("STALE (docs/05 changed, rules not regenerated):", ", ".join(stale))
        return 1
    if not stale:
        print("rules match docs/05")
    return 0


if __name__ == "__main__":
    sys.exit(main())
