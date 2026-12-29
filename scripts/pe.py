"""Run in the offline guest with pefile 2024.8.26."""
import csv
import hashlib
import json
import os
from pathlib import Path

import pefile

root = Path(os.environ["LOCALAPPDATA"]) / "Kingsoft"


def symbol(obj):
    return obj.name.decode("ascii", "replace") if obj.name else f"#{obj.ordinal}"


def analyze(row):
    path = root / row["path"]
    if hashlib.sha256(path.read_bytes()).hexdigest().upper() != row["sha256"]:
        raise ValueError(row["path"])
    with pefile.PE(str(path), fast_load=True) as pe:
        pe.parse_data_directories(directories=[0, 1, 13])
        node = {"path": row["path"], "machine": pe.FILE_HEADER.Machine}
        for kind in ("IMPORT", "DELAY_IMPORT"):
            node[kind] = {
                dep.dll.decode("ascii", "replace").lower(): [symbol(i) for i in dep.imports]
                for dep in getattr(pe, "DIRECTORY_ENTRY_" + kind, [])
            }
        node["exports"] = [symbol(i) for i in getattr(getattr(pe, "DIRECTORY_ENTRY_EXPORT", None), "symbols", [])]
        return node


with open("base-local.csv", encoding="utf-8-sig") as src:
    nodes = [analyze(r) for r in csv.DictReader(src) if int(r["machine"])]
Path("pe.json").write_text(json.dumps(nodes), encoding="utf-8")
