"""Join guest PE metadata and sampled modules without assuming a unique DLL search path."""
import csv
import json
from collections import defaultdict
from pathlib import Path, PureWindowsPath

out = Path("profiles")
with (out / "files.csv").open(encoding="utf-8-sig") as stream:
    files = list(csv.DictReader(stream))
nodes = json.loads(Path("dist/pe.json").read_text())
names = defaultdict(list)
for node in nodes:
    names[PureWindowsPath(node["path"]).name.lower()].append(node["path"])
runtime = defaultdict(set)
for path in Path("dist/control").glob("runtime-*.csv"):
    with path.open(encoding="utf-8-sig") as stream:
        for row in csv.DictReader(stream):
            parts = row["path"].split("\\Kingsoft\\", 1)
            if len(parts) == 2:
                runtime[parts[1].lower()].add(row["name"] + "@" + path.stem)
consumers = defaultdict(set)
edges = []
for node in nodes:
    for kind in ("IMPORT", "DELAY_IMPORT"):
        for name, symbols in node[kind].items():
            targets = names.get(name, [])
            for path in targets:
                consumers[path].add(PureWindowsPath(node["path"]).name + ":" + kind)
            edges.append([node["path"], kind, name, len(symbols), targets])
    for use in sorted(runtime[node["path"].lower()]):
        edges.append([use, "LOADED", node["path"], None, []])

groups = {
    "editor": "wps.exe et.exe wpp.exe wpscore.dll etcore.dll wppcore.dll wpsmain.dll etmain.dll wppmain.dll",
    "runtime": "kso.dll msvcp140.dll vcruntime140.dll",
    "ui": "kshell.dll skins mui qt",
    "cloud": "qing wpscloudsvr.exe wpscloudlaunch.exe kcloudfiledialog",
    "account": "kqingaccountsdk kqingdlg",
    "browser": "cef kcef promecefpluginhost.exe kpromebrowser",
    "update": "wpsupdate.exe",
    "online": "kstartpage kdocercore knewdocs kmessagepushcenter",
    "ai": "kaiwpp kwppcopilot kwpsaigc kwpscopilot kpubaigcbox",
    "pdf": "pdfcore.dll pdfmain.dll wpspdf.exe advancedexportpdf",
    "language": "dicts",
}
index = {key: group for group, keys in groups.items() for key in keys.split()}
pe = {n["path"]: n for n in nodes}
with (out / "components.csv").open("w", encoding="utf-8", newline="") as stream:
    w = csv.writer(stream, lineterminator="\n")
    w.writerow(["path", "group", "decision", "exports", "consumers", "observations"])
    for f in files:
        path = f["path"]
        parts = path.lower().split("\\")
        unit = parts[4] if len(parts) > 4 and parts[3] == "addons" else parts[3] if len(parts) > 3 else parts[-1]
        group = index.get(unit, "unknown")
        decision = "unknown"
        if group in ("editor", "runtime", "ui"):
            decision = "retain"
        elif group in ("browser", "cloud", "account", "online", "pdf"):
            decision = "conditional"
        elif group in ("ai", "update") or (group == "language" and not parts[5].startswith("en_")):
            decision = "candidate"
        elif group == "language":
            decision = "retain"
        w.writerow([path, group, decision, len(pe.get(path, {}).get("exports", [])),
                    "|".join(sorted(consumers[path])), "|".join(sorted(runtime[path.lower()]))])
with (out / "edges.jsonl").open("w", encoding="utf-8") as stream:
    for edge in edges:
        print(json.dumps(edge, separators=(",", ":")), file=stream)
print(len(edges), "edges", sum(bool(runtime[p.lower()]) for p in pe), "observed images")
