#!/usr/bin/env python3
"""Trace flagged NuGet packages back to the project-file reference that pulls them in.

usage:
  dep-chains.py --packages Pkg.A Pkg.B  <project.assets.json> [...]
  dep-chains.py --from-scan <vulnerable-packages.txt> <project.assets.json> [...]

Reads obj/project.assets.json (produced by dotnet restore) for each project and prints, per
flagged package, the shortest chain to every direct reference that reaches it. Read a chain
right to left: the rightmost name is in the .csproj.
"""
import json, re, sys
from collections import deque

def flagged_from_scan(path):
    names = set()
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"\s*>\s+(\S+)\s", line)
        if m: names.add(m.group(1))
    return sorted(names)

def main(argv):
    if len(argv) < 3 or argv[0] not in ("--packages", "--from-scan"):
        print(__doc__); return 2
    if argv[0] == "--from-scan":
        targets = flagged_from_scan(argv[1]); assets = argv[2:]
    else:
        split = next((i for i, a in enumerate(argv) if a.endswith(".json")), len(argv))
        targets = argv[1:split]; assets = argv[split:]
    for path in assets:
        a = json.load(open(path, encoding="utf-8"))
        tfm = next(iter(a["targets"])); libs = a["targets"][tfm]
        fw = next(iter(a["project"]["frameworks"]))
        direct = {d.split()[0] for d in a["project"]["frameworks"][fw]["dependencies"]}
        name = {k.split("/")[0]: k for k in libs}
        parents = {}
        for k, v in libs.items():
            for d in v.get("dependencies", {}):
                parents.setdefault(d, set()).add(k.split("/")[0])
        proj = a["project"]["restore"]["projectName"]
        print(f"\n===== {proj}  ({tfm}, {len(direct)} direct references)")
        for t in targets:
            if t not in name: continue
            roots = {}; q = deque([(t, [t])]); seen = {t}
            while q:
                n, path_ = q.popleft()
                if n in direct and n != t:
                    roots.setdefault(n, path_); continue
                for p in parents.get(n, ()):
                    if p not in seen: seen.add(p); q.append((p, path_ + [p]))
            tag = "DIRECT" if t in direct else "transitive"
            print(f"\n{t} {name[t].split('/')[1]} [{tag}]")
            for r, chain in sorted(roots.items(), key=lambda x: len(x[1])):
                print("   " + " <- ".join(chain))
            if not roots and t not in direct: print("   (no path to a direct reference; project reference?)")
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
