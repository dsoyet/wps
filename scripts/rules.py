"""Materialize fixed experimental groups from the reviewed installation manifest."""
import csv
import json
from pathlib import Path

base = Path("profiles")
lock = json.loads((base / "installer.json").read_text(encoding="utf-8-sig"))
files = list(csv.DictReader((base / "files.csv").open(encoding="utf-8-sig")))
prefix = "WPS Office\\12.2.0.23196\\office6\\"
base_path = Path("dist/post")
tasks = []
for row in csv.DictReader((base_path / "tasks.csv").open(encoding="utf-8-sig")):
    if row["TaskName"].startswith(("WpsExternal_", "WpsUpdateTask_", "WpsWakeWnsLogonTask")):
        action = json.loads(row["actions"])
        exe = action["Execute"].strip('"').split("\\Kingsoft\\")[1].replace("\\\\", "\\")
        tasks.append({"exe": exe, "args": action["Arguments"]})
assert len(tasks) == 4
groups = []


def group(name, paths, reason, tests, deps):
    rows = [{"path": r["path"], "sha256": r["sha256"], "bytes": int(r["bytes"])}
            for r in files if r["path"][len(prefix):] in paths and r["path"].startswith(prefix)]
    assert len(rows) == len(paths)
    groups.append(dict(id=name, reason=reason, coverage=tests, dependencies=deps, files=rows))


def tree(path):
    return {r["path"][len(prefix):] for r in files if r["path"].startswith(prefix + path + "\\")}


group("cef", tree("addons\\cef"), "Test shared browser isolation", "O01 W02 I01", "jscefservice")
group("update", {"wpsupdate.exe"}, "Scheduled and observed update client", "O02 O03 S01", "WpsUpdateTask")
group("cloud", {"wpscloudsvr.exe", "wpscloudlaunch.exe"}, "Cloud user processes and scheduled plugin launcher", "O01 O02 O03 W02 E01", "WpsExternal")
group("dictionaries", {p for p in tree("dicts") if not p.split("\\")[2].startswith("en_")},
      "Non-English spellcheck and thesaurus data", "W01 W02 W03 I02 R01", "English resources retained")
result = dict(version=lock["version"], baseline=lock["filesSha256"], action="zip-quarantine",
              restore="verify hash, decompress and restore attributes and timestamps",
              evidence="research/components.md", taskAction="disable", taskRestore="restore Enabled",
              tasks=tasks, groups=groups)
Path("dist/trial.json").write_text(json.dumps(result, indent=2), encoding="utf-8")

