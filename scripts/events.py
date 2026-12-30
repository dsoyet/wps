# /// script
# dependencies = ["win32more"]
# ///
"""Decode PortableAudit ETL on x64 Windows 26300. Keep output private."""

import csv
import ctypes as c
import json
import re
import struct
import sys
from collections import Counter
from pathlib import Path, PureWindowsPath
from socket import AF_INET, AF_INET6, inet_ntop
from uuid import UUID

import win32more.Windows.Win32.System.Diagnostics.Etw as etw

root = Path(sys.argv[1])
candidate = json.loads(next(root.glob("*-begin.json")).read_text("utf-8-sig"))["candidate"]
fragment = candidate[2:].lower().rstrip("\\") + "\\"
proc, network, dns, afd, files, registry, scm, tasks = (
    0x22FB2CD6,
    0x7DD42A49,
    0x1C95126E,
    0xE53C6823,
    0xEDD08927,
    0x70EB4F03,
    0x0063715B,
    0xDE7B24EA,
)
tracked = {}
file_names = {}
pending_open = {}
counts = Counter()
errors = Counter()
rpc = 0x6AD52B32
interfaces = {
    "367abb81-9844-35f1-ad32-98f038001003": "SCMR",
    "86d35949-83c9-4044-b424-db363231fd0c": "TSCH",
    "1ff70682-0a51-30e8-076d-740be8cee98b": "ATSvc",
}
vendor = re.compile(
    re.escape(fragment)
    + r"|\\kingsoft\\|\\(wpsupdate|updateself|wpscenter|wpscloudsvr|ksomisc|kversionswitchdaemon|ksolaunch|"
    r"wpsoffice|kwinappinstaller)\.exe$",
    re.IGNORECASE,
)
pattern = re.compile(
    r"forbiddenhost|disableglobalinfocollect|modopsend|forceupdateonstart|plgindex|"
    r"kingsoft|wpscloud|wpsexternal|wpswake|wpsupdate|\\services\\|\\run(once)?$|\\taskcache\\", re.IGNORECASE
)


def wide(data, offset):
    return data[offset:].decode("utf-16le", errors="replace").partition("\0")[0]


def decode(r):
    h = r.EventHeader
    k, i, v = h.ProviderId.Data1, h.EventDescriptor.Id, h.EventDescriptor.Version
    counts[f"{k:x}/{i}/{v}"] += 1
    pid = h.ProcessId
    if k == files and pid not in tracked and i not in (10, 11, 16, 26, 27, 28, 30):
        return
    if k == registry and i == 2 and pid not in tracked:
        return
    if k == afd and i not in (4, 5, 6, 1017, 1018, 1020, 1021):
        return
    d = c.string_at(r.UserData, r.UserDataLength)

    def number(offset=0):
        return struct.unpack_from("<I", d, offset)[0]

    def emit(kind, detail="", status="", flags=""):
        writer.writerow(
            (
                round(h.TimeStamp / 1e7 - 11644473600, 6),
                pid,
                tracked.get(pid, ""),
                kind,
                i,
                detail,
                status,
                h.ThreadId,
                flags,
            )
        )

    if k == proc:
        if i == 1 and v == 4:
            pid, parent = number(), number(20)
            image = wide(d, 56 + d[49] * 4)
            tracked.pop(pid, None)
            if vendor.search(image) or parent in tracked:
                tracked[pid] = PureWindowsPath(image).name
            emit("start", image, parent)
            if pid in tracked or image.lower().endswith(r"\consent.exe"):
                # Version 4: token elevation type, followed by ProcessTokenIsElevated.
                emit("token", image, number(44))
        elif i == 2:
            pid = number()
            emit("stop")
            tracked.pop(pid, None)
        elif i == 5:
            pid = number(16)
            image = wide(d, 36)
            if pid in tracked or vendor.search(image):
                emit("module", image)
        elif i == 1:
            raise ValueError("Unsupported process event")
    elif k == network:
        if i in (17, 49):
            emit("failure", d.hex())
        elif i in (10, 12, 26, 28, 42, 58):
            pid = number()
            n = 16 if i in (26, 28, 58) else 4
            addr = inet_ntop(AF_INET if n == 4 else AF_INET6, d[8 : 8 + n])
            remote, local = struct.unpack_from("!HH", d, 8 + 2 * n)
            if local != 22 and (pid in tracked or i not in (10, 26)):
                emit("udp" if i >= 42 else "tcp", addr, f"{local}/{remote}")
    elif k == dns and i in (3006, 3008):
        name = wide(d, 0)
        offset = len(name.encode("utf-16le")) + 2
        emit("dns", name, number(offset + 12) if i == 3008 else number(offset))
    elif k == afd and pid in tracked:
        emit("afd", d[16:].hex() if i <= 6 else d[44:].hex(), hex(number(36)) if i in (1018, 1021) else "")
    elif k == files:
        if i == 10 and v == 0:
            file_names[d[:8]] = wide(d, 8)
        elif i == 11 and v == 0:
            file_names.pop(d[:8], None)
        elif i in (12, 30) and v == 1:
            name = wide(d, 32)
            if pid not in tracked and not vendor.search(name):
                return
            if i == 30:
                emit("create", name)
            else:
                emit("lookup", name)
                key = pid, d[:8]
                pending_open.pop(key, None)
                if pid in tracked:
                    pending_open[key] = h.TimeStamp, name
        elif i == 24 and v == 0:
            # Optional OP_END. Report only close-in-time matches in the same process.
            opened = pending_open.pop((pid, d[:8]), None)
            if opened and 0 <= h.TimeStamp - opened[0] <= 20_000_000:
                emit("openResult", opened[1], hex(number(16)))
        elif i in (26, 27, 28) and v == 1:
            name = wide(d, 40)
            if pid in tracked or vendor.search(name):
                emit({26: "delete", 27: "rename", 28: "setlink"}[i], name)
        elif i == 16 and v == 1:
            # The FileObject from an earlier open may already have been reused.
            name = file_names.get(d[24:32], "?")
            if pid in tracked or vendor.search(name):
                emit("write", name, number(36), hex(number(40)))
    elif k == registry and i in (1, 2, 3, 5, 6):
        offset = {1: 24, 2: 24, 3: 12, 5: 20, 6: 12}[i]
        name = wide(d, offset)
        if i in (1, 2):
            name += "\\" + wide(d, offset + len(name.encode("utf-16le")) + 2)
        if i in (5, 6):
            name += "\\" + wide(d, offset + len(name.encode("utf-16le")) + 2)
        if pid in tracked or pattern.search(name):
            status = hex(number(16 if i in (1, 2) else 8))
            if i == 1:
                status += "/" + str(number(20))  # disposition, only meaningful on success
            emit("registry", name, status)
    elif k == rpc and i == 5 and v == 1:
        uuid = str(UUID(bytes_le=d[:16]))
        if pid in tracked or uuid in interfaces:
            emit("rpc", interfaces.get(uuid, uuid), number(16))
    elif k == rpc and i == 7 and v == 1 and pid in tracked:
        emit("rpcEnd", "", hex(number()))  # Transport status only.
    elif k == scm and v == 0 and 200 <= i <= 205:
        # The last two DWORDs are ClientProcessId, ParentProcessId.
        name = wide(d, 0)
        if i in (200, 202, 203, 204):
            name += " " + wide(d, 2 + len(name.encode("utf-16le")))
        emit("service", name, number(len(d) - 8))
    elif k == tasks and i in (106, 113, 116, 140, 141, 714) and v == 0:
        emit("task", wide(d, 0), number(len(d) - 4) if i in (113, 116, 714) else "")
    elif k in (scm, tasks):
        emit(
            "service" if k == scm else "task",
            " ".join(re.findall(r"[\x20-\x7e]{4,}", d.decode("utf-16le", errors="ignore"))),
        )


def consume(ptr):
    try:
        decode(ptr.contents)
    except Exception as exc:  # noqa: BLE001 - exceptions must not escape the native callback
        errors[str(exc)] += 1


trace = etw.EVENT_TRACE_LOGFILEW()
trace.LogFileName = str((root / "events.etl").resolve())
trace.ProcessTraceMode = 0x10000000  # EVENT_RECORD, convert QPC to FILETIME
callback = etw.PEVENT_RECORD_CALLBACK(consume)
trace.EventRecordCallback = callback
api = c.windll.advapi32
api.OpenTraceW.restype = c.c_ulonglong
handle = c.c_ulonglong(api.OpenTraceW(c.byref(trace)))
with (root / "events.csv").open("w", newline="", encoding="utf-8") as stream:
    writer = csv.writer(stream)
    writer.writerow(("utcSeconds", "pid", "subject", "kind", "id", "detail", "status", "tid", "ioFlags"))
    rc = api.ProcessTrace(c.byref(handle), 1, None, None)
api.CloseTrace(handle)
summary = {
    "rc": rc,
    "counts": counts,
    "errors": errors,
    "eventsLost": trace.LogfileHeader.EventsLost,
    "buffersLost": trace.LogfileHeader.BuffersLost,
    "active": tracked,
}
(root / "trace.json").write_text(json.dumps(summary, indent=2))
if rc or errors or not counts:
    raise SystemExit("Incomplete trace; inspect trace.json")
