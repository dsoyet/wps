"""Compare the two prepared overlays without exporting user paths or log names."""
import csv
import json
from pathlib import Path, PureWindowsPath


def inventory(name):
    with Path("dist", name + ".csv").open(encoding="utf-8-sig") as stream:
        return list(csv.DictReader(stream))


def totals(rows):
    return dict(files=len(rows), bytes=sum(int(r["bytes"]) for r in rows),
                allocated=sum(int(r["allocated"]) for r in rows))


def pool(rows):
    return [r for r in rows if r["path"].lower().startswith("wps\\addons\\pool\\")]


local = inventory("final-local")
before = {r["path"]: r["sha256"] for r in local}
after = {r["path"]: r["sha256"] for r in inventory("drift-local")}
offline = inventory("isolated-roaming")
online = inventory("final-roaming")
added = pool(online)
hashes = {r["sha256"] for r in local}
groups = sorted({PureWindowsPath(r["path"]).parts[4] for r in added})
print(json.dumps(dict(
    install=totals(local), offlineRoaming=totals(offline), onlineRoaming=totals(online),
    offlinePool=totals(pool(offline)), onlinePool=totals(added), packages=groups,
    sameContentAsInstalled=totals([r for r in added if r["sha256"] in hashes]),
    laterChanges=[dict(path=p, before=before.get(p), after=after.get(p))
                  for p in sorted(before.keys() | after.keys()) if before.get(p) != after.get(p)],
    binaries=[{k: r[k] for k in ("path", "bytes", "version", "sha256")} for r in added
              if int(r["machine"])],
), indent=2))
