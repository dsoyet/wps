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
objects = {}
counts = Counter()
errors = Counter()
pattern = re.compile(
    r"kingsoft|wpscloud|wpsexternal|wpswake|wpsupdate|\\services\\|\\run(once)?$|\\taskcache\\", re.IGNORECASE
)


def wide(data, offset):
    return data[offset:].decode("utf-16le", errors="replace").partition("\0")[0]


def decode(r):
    h = r.EventHeader
    k, i, v = h.ProviderId.Data1, h.EventDescriptor.Id, h.EventDescriptor.Version
    counts[f"{k:x}/{i}/{v}"] += 1
    pid = h.ProcessId
    if k == files and pid not in tracked:
        return
    if k == afd and i not in (4, 5, 6, 1017, 1018, 1020, 1021):
        return
    d = c.string_at(r.UserData, r.UserDataLength)

    def number(offset=0):
        return struct.unpack_from("<I", d, offset)[0]

    def emit(kind, detail="", status=""):
        writer.writerow(
            (round(h.TimeStamp / 1e7 - 11644473600, 6), pid, tracked.get(pid, ""), kind, i, detail, status)
        )

    if k == proc:
        if i == 1 and v == 4:
            pid, parent = number(), number(20)
            image = wide(d, 56 + d[49] * 4)
            tracked.pop(pid, None)
            if fragment in image.lower() or "\\kingsoft\\" in image.lower() or parent in tracked:
                tracked[pid] = PureWindowsPath(image).name
            emit("start", image, parent)
        elif i == 2:
            pid = number()
            emit("stop")
            tracked.pop(pid, None)
        elif i == 5 and number(16) in tracked:
            pid = number(16)
            emit("module", wide(d, 36))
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
        if i in (12, 30) and v == 1:
            name = wide(d, 32)
            objects[pid, d[8:16]] = name
            if i == 30:
                emit("create", name)
        elif i == 16:
            emit("write", objects.get((pid, d[16:24]), "?"), number(36))
    elif k == registry and i in (1, 3, 5, 6):
        offset = {1: 24, 3: 12, 5: 20, 6: 12}[i]
        name = wide(d, offset)
        if i == 1:
            name += "\\" + wide(d, offset + len(name.encode("utf-16le")) + 2)
        if pid in tracked or pattern.search(name):
            if i in (5, 6):
                name += "\\" + wide(d, offset + len(name.encode("utf-16le")) + 2)
            status = hex(number(16 if i == 1 else 8))
            if i == 1:
                status += "/" + str(number(20))  # disposition, only meaningful on success
            emit("registry", name, status)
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
    writer.writerow(("utcSeconds", "pid", "subject", "kind", "id", "detail", "status"))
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
