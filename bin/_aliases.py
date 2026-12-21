"""Work out alias lines for an app from the names that are set.

usage: _aliases.py <aliases.conf> <env-file>...   (later files win)
  default        print NAME=<raw value> lines for every alias that is not set itself
  --names        print "NAME<TAB>via SOURCE" for those same aliases, no values
"""
import re, sys

args = [a for a in sys.argv[1:] if a != "--names"]
names_only = "--names" in sys.argv
conf, files = args[0], args[1:]

raw = {}
for path in files:
    try:
        for line in open(path, encoding="utf-8"):
            m = re.match(r"^([A-Z][A-Z0-9_]*)=(.+)$", line.rstrip("\n"))
            if m and m.group(2) not in ("''", '""'):
                raw[m.group(1)] = m.group(2)
    except FileNotFoundError:
        pass

for line in open(conf, encoding="utf-8"):
    group = line.split("#")[0].split()
    source = next((n for n in group if n in raw), None)
    if not source:
        continue
    for name in group:
        if name not in raw:
            print(f"{name}\tvia {source}" if names_only else f"{name}={raw[source]}")
