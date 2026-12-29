"""Summarize private guest evidence. Non-observation never earns a pass."""

import csv
import ipaddress
import json
import re
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

root, capture = map(Path, sys.argv[1:3])


def read(path):
    return json.loads(path.read_text("utf-8-sig"))


def rows(name):
    with (root / name).open(encoding="utf-8-sig") as stream:
        yield from csv.DictReader(stream)


def matches(row):
    return vendor.search(" ".join(row.values()))


def packets():
    # QEMU filter-dump, Ethernet / IPv4, default user network
    with capture.open("rb") as f:
        if f.read(4) != b"\xd4\xc3\xb2\xa1" or struct.unpack("<I", f.read(20)[16:])[0] != 1:
            raise ValueError("Expected little-endian Ethernet pcap")
        while head := f.read(16):
            sec, us, size, _ = struct.unpack("<IIII", head)
            p = f.read(size)
            if len(p) != size:
                raise ValueError("Truncated capture")
            if len(p) < 42 or p[12:14] != b"\x08\x00" or p[23] not in (6, 17):
                continue
            guest = b"\x0a\x00\x02\x0f"
            out = p[26:30] == guest
            if not out and p[30:34] != guest:
                continue
            ip = str(ipaddress.ip_address(p[30:34] if out else p[26:30]))
            seg = p[14 + 4 * (p[14] & 15) :]
            src, dst = struct.unpack_from("!HH", seg)
            local, peer = (src, dst) if out else (dst, src)
            if local == 22:
                continue
            yield sec + us / 1e6, ("tcp" if p[23] == 6 else "udp", ip, f"{local}/{peer}"), out, seg


trace = read(root / "trace.json")
begin = read(next(root.glob("*-begin.json")))
end = read(next(root.glob("*-end.json")))
candidate = begin["candidate"].rstrip("\\") + "\\"
vendor = re.compile(
    re.escape(candidate) + r"|kingsoft|wpscloud|wpsexternal|wpswake|wpsupdate|wpscenter|\\(wps|et|wpp)\.exe",
    re.IGNORECASE,
)
actions = Counter()
events = []
modules = defaultdict(set)
background = Counter()
writes = Counter()
flows = defaultdict(Counter)
other = set()
probes = {}
for row in rows("events.csv"):
    kind, target = row["kind"], row["detail"]
    when = float(row["utcSeconds"])
    if (
        kind == "tcp"
        and target == "1.1.1.1"
        and row["id"] == "12"
        and int(row["pid"]) in (begin["observer"], end["observer"])
    ):
        probes[row["status"]] = when
    if kind in ("tcp", "udp") and not row["subject"]:
        other.add((kind, target, row["status"]))
    if kind in ("task", "service"):
        background[kind] += 1
        if vendor.search(target):
            events.append(row)
            background[kind + "Matches"] += 1
    if not row["subject"]:
        continue
    actions[kind] += 1
    if kind == "module":
        modules[row["subject"]].add(target)
    if kind == "write":
        writes[target] += 1
    if kind in ("tcp", "udp"):
        key = kind, target, row["status"]
        flows[key]["etw" + row["id"]] += 1
        flows[key]["pid"] = row["pid"]
        flows[key].setdefault("firstETW", when)
    if kind in ("start", "stop", "dns", "afd"):
        events.append(row)

wire = set()
probe_packets = {}
inside = False
for ts, key, out, seg in packets():
    kind, ip, ports = key
    if kind == "tcp" and ip == "1.1.1.1" and out and seg[13] & 2 and ports in probes:
        probe_packets[ports] = ts
        inside = probes[ports] == min(probes.values())
        continue
    if not inside:
        continue
    if key not in flows:
        if out and (kind == "udp" or seg[13] & 2):
            wire.add(key)
        continue
    flow = flows[key]
    flow["outPackets" if out else "inPackets"] += 1
    if kind == "tcp":
        if seg[13] & 2:
            flow["syn" if out else "synAck"] += 1
            if out:
                flow["synTime"] = ts
        payload = seg[(seg[12] >> 4) * 4 :]
        if len(payload) >= 6 and payload[:2] == b"\x16\x03":
            if out and payload[5] == 1:
                sni = re.search(rb"\x00\x00..\x00.\x00\x00.([A-Za-z0-9.-]{4,})", payload, re.DOTALL)
                if sni:
                    flow["sni"] = sni[1].decode()
            elif not out and payload[5] == 2:
                flow["serverHello"] += 1


phases = {}
baseline = None
external = False
for path in sorted(root.glob("*.json")):
    if not path.stem.endswith(("-snapshot", "-begin", "-end")):
        continue
    info = read(path)
    phase = path.stem
    files = list(rows(phase + "-files.csv"))
    installed = {r["Path"]: r["SHA256"] for r in files if r["Path"].lower().startswith(candidate.lower())}
    data = [r for r in files if "\\kingsoft\\" in r["Path"].lower() and r["Path"] not in installed]
    settings = list(rows(phase + "-reg.csv"))
    external |= bool(data or any("\\kingsoft" in r["Path"].lower() for r in settings))
    info.update(
        treeBytes=sum(int(r["Bytes"]) for r in files if r["Path"] in installed),
        files=len(installed),
        vendorFiles=len(data),
        vendorBytes=sum(int(r["Bytes"]) for r in data),
        vendorValues=sum("\\kingsoft" in r["Path"].lower() for r in settings),
        run=[r["Name"] for r in settings if r["Command"] and matches(r)],
        startup=[r["Path"] for r in files if "\\startup\\" in r["Path"].lower() and matches(r)],
        processes=[r["ProcessId"] for r in rows(phase + "-process.csv") if matches(r)],
        services=[r["Name"] for r in rows(phase + "-services.csv") if matches(r)],
        tasks=[r["TaskName"] for r in rows(phase + "-tasks.csv") if matches(r)],
    )
    phases[phase] = info, installed

ordered = {}
for label, (info, installed) in sorted(phases.items(), key=lambda p: p[1][0]["utc"]):
    if installed and baseline is None:
        baseline = installed
    if baseline:
        info["changed"] = sorted(
            k for k in baseline.keys() | installed.keys() if baseline.get(k) != installed.get(k)
        )
    ordered[label] = info

verdict = {f"P{i:02}": "unknown" for i in range(1, 9)}
if any(
    ipaddress.ip_address(k[1]).is_global and k[0] == "tcp" and f["etw12"] and f["syn"]
    for k, f in flows.items()
):
    verdict["P01"] = "fail"
if any(p["services"] for p in ordered.values()):
    verdict["P02"] = "partial"
if any(p["tasks"] for p in ordered.values()):
    verdict["P03"] = "partial"
if actions["start"] and actions["stop"]:
    verdict["P04"] = "partial"
if external:
    verdict["P06"] = "fail"
if any(p.get("changed") or p["pool"] or p["index"] for p in ordered.values()):
    verdict["P08"] = "fail"

calibrated = len(probes) == 2 and probes.keys() == probe_packets.keys()
offsets = [probes[p] - t for p, t in probe_packets.items()]
if calibrated:
    for flow in flows.values():
        if "synTime" in flow:
            flow["deltaSeconds"] = round(flow["synTime"] + offsets[0] - flow["firstETW"], 5)
report = {
    "probePair": calibrated,
    "clockOffsets": offsets,
    "phases": ordered,
    "actions": actions,
    "events": events,
    "flows": {" ".join(k): v for k, v in flows.items()},
    "probes": probes,
    "probePackets": probe_packets,
    "otherWire": len(wire & other),
    "unmatchedWire": len(wire - other),
    "background": background,
    "unresolvedWrites": writes["?"],
    "trace": trace,
    "screening": verdict,
}
(root / "summary.json").write_text(json.dumps(report, indent=2))
(root / "modules.json").write_text(json.dumps({k: sorted(v) for k, v in modules.items()}, indent=2))
(root / "writes.json").write_text(json.dumps(writes, indent=2))
with (root / "summary.md").open("w", encoding="utf-8") as out:
    print("# PortableAudit\n", file=out)
    print(
        f"{candidate} on {begin['build']} as {begin['user']}. "
        f"Probe pair matched = {calibrated}. ETW losses = {trace['eventsLost']} events, "
        f"{trace['buffersLost']} buffers.\n",
        file=out,
    )
    print(
        "|Phase|Guest UTC|Files|Vendor bytes outside root|Services|Tasks|Processes|Pool|\n"
        "|---|---|---:|---:|---:|---:|---:|---:|",
        file=out,
    )
    for label, p in ordered.items():
        print(
            f"|{label}|{p['utc']}|{p['files']}|{p['vendorBytes']}|{len(p['services'])}|"
            f"{len(p['tasks'])}|{len(p['processes'])}|{p['pool']}|",
            file=out,
        )
    print(
        "\nScreening only. Zero matches do not exclude failed calls, delegated activity or boot gaps. "
        "Compare events.csv, modules.json, writes.json, summary.json, the phase CSVs and GUI checks before grading.\n",
        file=out,
    )
    print(
        f"Observed events by type = {dict(actions)}. Other matched flows = {len(wire & other)}. "
        f"Unattributed flows = {len(wire - other)}. Unresolved writes = {writes['?']}.\n",
        file=out,
    )
    for key, value in verdict.items():
        print(f"- {key} {value}", file=out)
print(verdict)
