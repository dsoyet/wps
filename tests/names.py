# /// script
# dependencies = ["scapy==2.8.0", "cryptography"]
# ///
"""Count public TLS ClientHello names only for audited WPS TCP connections."""
import csv
import json
import sys
from collections import Counter
from pathlib import Path

from scapy.layers.inet import IP, TCP
from scapy.layers.l2 import Ether
from scapy.layers.tls.handshake import TLSClientHello
from scapy.layers.tls.extensions import TLS_Ext_ServerName
from scapy.utils import RawPcapReader

path = Path(sys.argv[1])
with path.with_suffix(".csv").open(encoding="utf-8-sig") as stream:
    flows = {(int(r["localPort"]), r["ip"], int(r["port"])): r["exe"]
             for r in csv.DictReader(stream)
             if r["exe"] != "powershell.exe" and r["port"] == "443" and r["protocol"] == "6"}
names = {}
for packet, _ in RawPcapReader(str(path)):
    frame = Ether(packet)
    if IP not in frame or TCP not in frame:
        continue
    tcp = frame[TCP]
    key = (tcp.sport, frame[IP].dst, tcp.dport)
    if key not in flows or key in names:
        continue
    data = bytes(tcp.payload)
    if len(data) < 10 or data[0] != 22 or data[5] != 1:
        continue
    end = 5 + int.from_bytes(data[3:5], "big")
    if len(data) < end:
        continue
    hello = TLSClientHello(data[5:end])
    for extension in hello.ext or []:
        if isinstance(extension, TLS_Ext_ServerName) and extension.servernames:
            names[key] = extension.servernames[0].servername.decode("ascii")
counts = Counter((exe, names.get(k, "unresolved")) for k, exe in flows.items())
print(json.dumps([dict(process=p, name=n, count=c) for (p, n), c in sorted(counts.items())], indent=2))
