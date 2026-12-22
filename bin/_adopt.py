"""Move an app's common secrets into shared.env, then drop identical copies from every app.

usage: _adopt.py <root> <app>
Prints names only, never values. Signing keys and per-app hooks are left where they are.
"""
import os, re, sys, glob

root, app = sys.argv[1], sys.argv[2]
KEEP_PER_APP = re.compile(r"(SEED|WIF|KMS|KEY_ENC|MASTER|SIGNING|PRIVATE|WEBHOOK|TELEGRAM|BOT|^HME_ECOSYSTEM$)")
LINE = re.compile(r"^([A-Z][A-Z0-9_]*)=(.*)$")

def norm(v):
    v = v.strip()
    return v[1:-1] if len(v) >= 2 and v[0] == v[-1] and v[0] in "'\"" else v

def read(path):
    try:
        return open(path, encoding="utf-8").read().splitlines()
    except FileNotFoundError:
        return []

def values(lines):
    out = {}
    for l in lines:
        m = LINE.match(l)
        if m and norm(m.group(2)):
            out[m.group(1)] = m.group(2)
    return out

def write(path, lines):
    tmp = path + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + ("\n" if lines else ""))
    os.replace(tmp, path)

shared_path = os.path.join(root, "shared.env")
shared_lines = read(shared_path)
shared = values(shared_lines)
src = values(read(os.path.join(root, "apps", app, "app.env")))

moved, kept_key, kept_diff = [], [], []
for name, raw in sorted(src.items()):
    if KEEP_PER_APP.search(name):
        kept_key.append(name)
    elif name in shared:
        if norm(shared[name]) != norm(raw):
            kept_diff.append(name)
    else:
        shared_lines.append(f"{name}={raw}")
        shared[name] = raw
        moved.append(name)
write(shared_path, shared_lines)

# every app: a line identical to the shared value is now redundant
for path in sorted(glob.glob(os.path.join(root, "apps", "*", "app.env"))):
    lines, out, dropped = read(path), [], []
    for l in lines:
        m = LINE.match(l)
        if m and m.group(1) in shared and not KEEP_PER_APP.search(m.group(1)) \
                and norm(m.group(2)) == norm(shared[m.group(1)]):
            dropped.append(m.group(1))
        else:
            out.append(l)
    if dropped:
        write(path, out)
    name = os.path.basename(os.path.dirname(path))
    print(f"{name}: {len(dropped)} now come from the shared list, {len(values(out))} stay its own")

print()
print(f"moved to the shared list ({len(moved)}): " + (" ".join(moved) or "-"))
if kept_key:
    print(f"left with {app} only, by design ({len(kept_key)}): " + " ".join(kept_key))
if kept_diff:
    print(f"left with {app}: the shared list already has a different value ({len(kept_diff)}): " + " ".join(kept_diff))
