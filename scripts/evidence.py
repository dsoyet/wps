"""Summarize private guest evidence. Non-observation never earns a pass."""

import argparse
import csv
import hashlib
import ipaddress
import json
import re
import struct
from collections import Counter, defaultdict
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("root", type=Path)
parser.add_argument("capture", type=Path)
parser.add_argument("--pinned", type=Path, help="Trusted 23196.tsv from the build")
args = parser.parse_args()
root, capture = args.root, args.capture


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
    re.escape(candidate) + r"|kingsoft|wpscloud|wpsexternal|wpswake|wpsupdate|wpscenter|"
    r"\\(wps|et|wpp|updateself|ksomisc|kwinappinstaller|ksolaunch|kversionswitchdaemon|wpsoffice)\.exe",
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
service_keys = Counter()
service_events = []
task_events = []
rpc_calls = Counter()
rpc_subjects = Counter()
tokens = Counter()
consent = []
root_denials = []
pending = defaultdict(list)
mutations = []
settings_events = []
file_activity = defaultdict(list)
key_setting = re.compile(
    r"\\(forbiddenhost|disableglobalinfocollect|modopsend|forceupdateonstart)$|\\plgindex(\\|$)", re.I
)
first_start = None
lookups = Counter()
watch = re.compile(
    r"wpsupdate|updateself|forceupdateonstart|updatemode|versionswitch|ksolaunch|wpscenter|"
    r"ksomisc|wpsoffice\.exe|kwinappinstaller|kuninstallui|repair|plgindex|"
    r"forbiddenhost|disableglobalinfocollect|modopsend|kccsdkbak|updatepath|\.ini$|"
    r"\\pool(\\|$)|\\update|\\diffbase|klearningtips",
    re.IGNORECASE,
)
code = re.compile(r"\.(exe|dll|sys|ocx|com|cab|zip|msi|vbs|js|ps1|cmd|bat)$", re.IGNORECASE)
service = re.compile(r"\\services(\\|$)", re.IGNORECASE)
for row in rows("events.csv"):
    kind, target = row["kind"], row["detail"]
    if kind == "registry" and key_setting.search(target):
        settings_events.append(row)
    if kind in ("create", "delete", "rename", "setlink", "write") and target != "?":
        if row["subject"] or vendor.search(target):
            file_activity[target.lower()].append(row)
    if kind == "token":
        if row["subject"]:
            tokens[row["subject"] + "/elevated=" + row["status"]] += 1
        if target.lower().endswith(r"\consent.exe"):
            consent.append(row)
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
    if kind == "service" and 200 <= int(row["id"]) <= 205:
        service_events.append(row)
    if kind == "task" and row["id"] in ("106", "113", "116", "140", "141", "714"):
        task_events.append(row)
    if kind == "rpc" and target in ("SCMR", "TSCH", "ATSvc"):
        rpc_calls[target + "/" + row["status"]] += 1
        if row["subject"]:
            rpc_subjects[row["subject"] + "/" + target + "/" + row["status"]] += 1
    if kind == "start" and row["subject"] and first_start is None:
        first_start = when
    if kind == "module" and not row["subject"]:
        modules["other PID " + row["pid"]].add(target)
    if (
        kind in ("create", "delete", "rename", "setlink", "write")
        and (row["subject"] or first_start or candidate[2:].lower() not in target.lower())
        and (candidate[2:].lower() in target.lower() or code.search(target) or watch.search(target))
    ):
        mutations.append(row)
    if not row["subject"]:
        continue
    actions[kind] += 1
    if kind == "registry" and service.search(target):
        service_keys[" ".join((row["id"], row["status"], target))] += 1
        thread = row["pid"], row.get("tid")
        if target.lower().endswith("\\services"):
            if row["id"] == "1" and row["status"].startswith("0xc0000022"):
                root_denials.append(row)
                if row.get("tid"):
                    pending[thread].append(row)
        else:
            for denied in pending.pop(thread, []):
                denied["nextServiceKey"] = target
                denied["delayMs"] = round(1000 * (when - float(denied["utcSeconds"])), 3)
    if kind in ("lookup", "openResult", "registry") and watch.search(target):
        lookups[" ".join((kind, row["id"], row["status"], target))] += 1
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
manifest = {}
digest = None
if args.pinned:
    data = args.pinned.read_bytes()
    digest = hashlib.sha256(data).hexdigest().upper()
    guard = Path(__file__).with_name("verify-portable.ps1").read_text()
    if not re.search(rf"^\s*manifest='{digest}'$", guard, re.MULTILINE):
        profiles = Path(__file__).resolve().parents[1] / "profiles"
        if digest not in {read(profiles / f"portable-pinned-v{v}.json")["runtimeSha256"] for v in (2, 3)}:
            raise ValueError("Expected a trusted M25, M28 or M31 manifest")
    for name, size, sha in csv.reader(data.decode().splitlines(), delimiter="\t"):
        manifest[candidate + name] = size, sha
snapshots = {}
inventory = {}
live = defaultdict(dict)
differences = {}
baseline = None
external = False
for path in sorted(root.glob("*.json")):
    if not path.stem.endswith(("-snapshot", "-begin", "-end")):
        continue
    info = read(path)
    phase = path.stem
    files = list(rows(phase + "-files.csv"))
    inventory[phase] = {
        r["Path"].lower(): [r["Bytes"], r["SHA256"], r["Version"]]
        for r in files
        if r["Path"].lower().startswith(candidate.lower()) or vendor.search(r["Path"]) or code.search(r["Path"])
    }
    if (root / (phase + "-images.csv")).exists():
        for sample in rows(phase + "-images.csv"):
            # A 32-bit observer can see redirected System32 names. Never join those to x64 disk hashes.
            if not re.match(r"c:\\windows\\(system32|syswow64|winsxs|fonts)\\", sample["Path"], re.I):
                live[sample["Path"].lower()][phase] = sample
    installed = {r["Path"]: r["SHA256"] for r in files if r["Path"].lower().startswith(candidate.lower())}
    if installed or not phase.endswith("-begin"):
        snapshots[phase] = {r["Path"].lower(): r for r in files if r["Path"] in installed}
        if manifest:
            observed = {r["Path"]: (r["Bytes"], r["SHA256"]) for r in files if r["Path"] in installed}
            differences[phase] = sorted(
                p for p in manifest.keys() | observed.keys() if manifest.get(p) != observed.get(p)
            )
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

# Single-system-volume WPS-LAB. Reject ambiguous NT prefixes for path matching.
volumes = {
    m[0].lower()
    for e in events
    if e["kind"] == "start"
    if (m := re.match(r"\\Device\\HarddiskVolume\d+(?=\\)", e["detail"], re.IGNORECASE))
    and e["detail"][m.end() :].lower().startswith(candidate[2:].lower())
}
volume = next(iter(volumes)) if len(volumes) == 1 else None
printing = re.compile(r"\\(spool\\|[^\\]*(print|spool|mxdwdrv|splwow64)[^\\]*$)", re.IGNORECASE)
images = {}
categories = Counter()
for host, paths in modules.items():
    for raw in sorted(paths):
        path = raw.lower()
        if volume and path.startswith(volume + "\\"):
            path = candidate[:2].lower() + path[len(volume) :]
        if path not in images:
            image = {"path": raw, "hosts": [], "class": "external"}
            if path.startswith(candidate.lower()):
                image["class"] = "candidate"
                image["snapshots"] = {
                    phase: [files[path]["SHA256"], files[path].get("Version")] if path in files else None
                    for phase, files in snapshots.items()
                }
            elif (
                path.startswith(
                    (
                        "c:\\windows\\system32\\",
                        "c:\\windows\\syswow64\\",
                        "c:\\windows\\winsxs\\",
                        "c:\\windows\\fonts\\",
                    )
                )
                or path == r"c:\windows\splwow64.exe"
            ):
                image["class"] = "printPath" if printing.search(path) else "windowsPath"
            categories[image["class"]] += 1
            images[path] = image
        images[path]["hosts"].append(host)
        if path in live:
            images[path]["diskSamples"] = live[path]

audit = {
    "manifest": digest,
    "differences": differences,
    "volume": volume,
    "categories": categories,
    "images": images,
    "lookups": lookups,
    "mutationCandidates": mutations,
    "serviceKeys": service_keys,
    "rootDenials": root_denials,
    "services": service_events,
    "tasks": task_events,
    "rpcCalls": rpc_calls,
    "subjectCalls": rpc_subjects,
    "tokens": tokens,
    "consent": consent,
}
(root / "audit.json").write_text(json.dumps(audit, indent=2))
with (root / "audit.md").open("w", encoding="utf-8") as out:
    print("# Version and background observations\n", file=out)
    print(
        f"Manifest SHA256 = {digest or 'not supplied'}. Distinct module paths = {dict(categories)}.\n"
        f"Process tokens = {dict(tokens)}. System-wide consent.exe starts = {len(consent)}.\n",
        file=out,
    )
    for label, diff in differences.items():
        print(f"- {label} has {len(diff)} differences.", file=out)
    for path, image in images.items():
        if image["class"] == "external":
            print(f"- Review external image {path}", file=out)
    print(
        f"\nServices root CreateKey denials = {len(root_denials)}. "
        f"SCM events 200–205 = {len(service_events)}. Task changes and warnings = {len(task_events)}. "
        f"RPC client start events (all interfaces) = {trace['counts'].get('6ad52b32/5/1', 'unknown')}. "
        f"Tracked SCMR, TSCH and ATSvc calls = {dict(rpc_subjects)}.\n\n"
        "See audit.json and events.csv for names, caller PIDs, opnums and thread sequences. "
        "Path categories do not establish publishers. Hashes and versions come from disk snapshots, "
        "not memory. Lookups and write candidates require review. RPC transport status cannot establish "
        "application results. Check trace.json for coverage and losses before drawing conclusions.",
        file=out,
    )


# Private, manual review. Event IDs 30 and 26 can reveal a file missed by every snapshot.
# A write, rename or delete event alone does not establish that the operation succeeded.
def scope(path):
    if path.startswith(candidate.lower()):
        return "candidate"
    if code.search(path) or re.search(r"\\(pool|plgindex|startup|update|plugins?)(\\|$)", path):
        return "externalReview"
    if "\\kingsoft\\" in path:
        return "vendorData"
    return "other"


changes = []
last = None
for phase in ordered:
    files = inventory[phase]
    if last is not None:
        for path in sorted(last.keys() | files.keys()):
            old, new = last.get(path), files.get(path)
            if old == new:
                continue
            if not old or not new:
                kind = "appeared" if new else "disappeared"
            elif old[1] and new[1] and old[1] != new[1]:
                kind = "hashChanged"
            elif old[0] != new[0]:
                kind = "sizeChanged"
            else:
                kind = "metadataOrCoverage"
            changes.append(dict(phase=phase, path=path, scope=scope(path), kind=kind, before=old, after=new))
    last = files

transient = []
activity = {}
for raw, history in sorted(file_activity.items()):
    path = raw
    if volume and path.startswith(volume + "\\"):
        path = candidate[:2].lower() + path[len(volume) :]
    created = None
    for event in history:
        if event["kind"] == "create":
            created = event
        elif event["kind"] == "delete" and created:
            transient.append(dict(path=path, scope=scope(path), create=created, delete=event))
            created = None
    if scope(path) in ("candidate", "externalReview") or path in images or watch.search(path):
        activity[path] = dict(scope=scope(path), image=images.get(path), events=history)

runtime = {
    "phases": list(ordered),
    "fileColumns": ["bytes", "sha256", "version"],
    "changes": changes,
    "createDeletePairs": transient,
    "activity": activity,
    "settings": settings_events,
    "images": images,
    "sampleOnly": {k: v for k, v in live.items() if k not in images},
    "unresolvedWrites": writes["?"],
    "externalWithoutHash": {
        phase: [p for p, value in inventory[phase].items() if not value[1]] for phase in ordered
    },
}
(root / "runtime.json").write_text(json.dumps(runtime, indent=2))
with (root / "runtime.md").open("w", encoding="utf-8") as out:
    print("# Runtime review\n", file=out)
    print(
        f"Snapshot changes = {len(changes)}. Create/delete pairs = {len(transient)}. "
        f"Key setting events = {len(settings_events)}. Unmapped writes = {writes['?']}.\n",
        file=out,
    )
    for row in changes:
        print(f"- {row['phase']} {row['scope']} {row['kind']} {row['path']}", file=out)
    for row in transient:
        print(f"- Create/delete {row['scope']} {row['path']}", file=out)
    for path, item in activity.items():
        print(f"- Inspect {path} ({len(item['events'])} events, image event = {bool(item['image'])})", file=out)
    for path, image in images.items():
        if image["class"] == "external":
            print(f"- External image {path} in {image['hosts']}, disk samples {image.get('diskSamples')}", file=out)
    print(
        "\nSee runtime.json for times, stages and hashes, audit.json for open results and service attempts. "
        "Samples measure disk at snapshot time only. Unmapped paths, process exits, locked files, "
        "other volumes and delegated writes can leave gaps. No path category confers trust.",
        file=out,
    )
