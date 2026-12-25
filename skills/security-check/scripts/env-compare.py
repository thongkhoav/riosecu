#!/usr/bin/env python3
"""env-compare.py: which secrets do two environments share? Values are never printed.

Usage:
  env-compare.py <env-file-a> <env-file-b>      compare two files on this machine
  env-compare.py --hashes <env-file>            print "NAME hash" lines for one file
  env-compare.py --from-hashes <a.txt> <b.txt>  compare two lists made with --hashes

Use --hashes when the files live on different machines: run it on each side,
copy only the hash lists, and compare them here. A hash is the first 12
characters of the value's SHA-256. It hides a long random secret, but a short
or common password can be guessed from it, so keep hash lists in the same
private place as the report and delete them after comparing.

Also reports the same value used under two different names inside one file
(for example one password for the database and the cache).
Reads files only. Changes nothing.
"""
import hashlib
import sys
from collections import defaultdict

# Names whose values are settings, not secrets: sharing them is expected.
PLAIN = ("PORT", "HOST", "NODE_ENV", "REGION", "TZ", "LOG_LEVEL", "ENABLED", "_URL", "URL", "DOMAIN", "BUCKET", "TTL", "TIMEOUT", "LIMIT", "LOCALE",
         "TYPE", "PATH", "PROXY", "NAME", "BUDGET", "CRON", "_MAX", "_MIN", "_MS", "_DAYS", "_HOURS", "MODE", "VERSION", "PREFIX")
# Parts that mark a setting wherever they appear in the name.
PLAIN_ANYWHERE = ("EXPIRES", "EXPIRY", "ENABLE", "DISABLE")


def parse(path):
    out = {}
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            if line.startswith("export "):
                line = line[7:]
            name, value = line.split("=", 1)
            name, value = name.strip(), value.strip()
            if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
                value = value[1:-1]
            out[name] = value
    return out


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()[:12]


def hashes(path):
    return {name: ("EMPTY" if value == "" else digest(value)) for name, value in parse(path).items()}


def read_hashes(path):
    out = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            parts = line.split()
            if len(parts) == 2:
                out[parts[0]] = parts[1]
    return out


def looks_plain(name):
    upper = name.upper()
    if any(part in upper for part in PLAIN_ANYWHERE):
        return True
    return any(upper.endswith(s) or upper == s for s in PLAIN)


def report(a, b, label_a, label_b):
    shared = sorted(n for n in a if n in b and a[n] == b[n] and a[n] != "EMPTY")
    differ = sorted(n for n in a if n in b and a[n] != b[n])
    only_a = sorted(n for n in a if n not in b)
    only_b = sorted(n for n in b if n not in a)
    secret_shared = [n for n in shared if not looks_plain(n)]
    plain_shared = [n for n in shared if looks_plain(n)]

    print(f"A = {label_a}\nB = {label_b}")
    print(f"\nSame value in both, likely secrets ({len(secret_shared)}):")
    for n in secret_shared:
        print(f"  {n}")
    print(f"\nSame value in both, likely settings ({len(plain_shared)}):")
    for n in plain_shared:
        print(f"  {n}")
    print(f"\nDifferent ({len(differ)}): " + ", ".join(differ))
    print(f"Only in A ({len(only_a)}): " + ", ".join(only_a))
    print(f"Only in B ({len(only_b)}): " + ", ".join(only_b))

    for label, env in ((label_a, a), (label_b, b)):
        groups = defaultdict(list)
        for n, h in env.items():
            if h != "EMPTY" and not looks_plain(n):
                groups[h].append(n)
        reused = [sorted(v) for v in groups.values() if len(v) > 1]
        if reused:
            print(f"\nOne value under several names in {label}:")
            for names in sorted(reused):
                print("  " + " = ".join(names))

    print(f"\n-- {len(secret_shared)} likely secrets shared between A and B")
    return 1 if secret_shared else 0


def main(argv):
    if len(argv) == 3 and argv[1] == "--hashes":
        for name, h in sorted(hashes(argv[2]).items()):
            print(name, h)
        return 0
    if len(argv) == 4 and argv[1] == "--from-hashes":
        return report(read_hashes(argv[2]), read_hashes(argv[3]), argv[2], argv[3])
    if len(argv) == 3 and not argv[1].startswith("-"):
        return report(hashes(argv[1]), hashes(argv[2]), argv[1], argv[2])
    print(__doc__.strip())
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
