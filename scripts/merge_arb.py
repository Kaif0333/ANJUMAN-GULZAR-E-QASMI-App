"""Union-merge ARB files that several branches appended to in parallel.

Git cannot merge three branches that each appended keys to the END of the
same JSON file — every one of them conflicts at the closing brace. The keys
themselves never collide (each branch uses its own prefix), so the right
merge is a set union, which is what this does.

    python scripts/merge_arb.py <ours.arb> <theirs.arb> [<theirs2.arb> ...]

Writes the union back to <ours.arb>, preserving `ours` ordering first and
appending each `theirs` key in its own order. A key present in both with
DIFFERENT values is reported and `ours` wins, so nothing is silently lost.
Also used by the conflict resolver: run it on the three conflict-marked
files after extracting both sides with `git show :2:` and `git show :3:`.
"""
import collections
import io
import json
import sys


def load(path):
    return json.load(io.open(path, encoding="utf-8"),
                     object_pairs_hook=collections.OrderedDict)


def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    ours_path, theirs_paths = argv[1], argv[2:]
    ours = load(ours_path)
    added, conflicts = 0, []
    for tp in theirs_paths:
        for k, v in load(tp).items():
            if k not in ours:
                ours[k] = v
                added += 1
            elif ours[k] != v:
                conflicts.append((k, tp))
    io.open(ours_path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(ours, ensure_ascii=False, indent=2) + "\n")
    print(f"{ours_path}: +{added} keys")
    for k, tp in conflicts:
        print(f"  DIFFERS (ours kept): {k}  <- {tp}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
