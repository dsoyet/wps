"""Build local Suite and public tooling separately. Only the allowlisted tools may leave the build host."""

import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
dist = root / "dist"
scripts = root / "scripts"


def profile(name):
    return json.loads((root / "profiles" / (name + ".json")).read_bytes())


def digest(data):
    return hashlib.sha256(data).hexdigest().upper()


def checked(data, expected):
    if digest(data) != expected:
        raise ValueError(f"Expected {expected}, found {digest(data)}")
    return data


def source(name):
    return (scripts / name).read_bytes().replace(b"\r\n", b"\n")


def usage(name, revision):
    data = source(name)
    if revision == 5:
        data = data.replace(b"Revision 4.", b"Revision 5.").replace(b"-pinned.4", b"-pinned.5")
        data += (
            b"\nWPS follows the Windows app color mode by default. Only missing WPS skin\n"
            b"preferences are initialized. Restart all editors if a change is delayed.\n"
            b"The document and print colors are independent of the editor interface.\n"
        )
    return data


def tools(p):
    base = profile(p["base"])
    data = checked((root / base["manifest"]).read_bytes().replace(b"\r\n", b"\n"), base["manifestSha256Lf"])
    rows = {}
    for row in csv.DictReader(data.decode().splitlines()):
        if row["platform"] not in ("both", base["platform"]) or not row["path"].startswith(base["prefix"]):
            continue
        name = row["path"][len(base["prefix"]) :]
        if not name.startswith(tuple(base["include"])):
            continue
        if any(name.startswith(x) if x.endswith("\\") else name == x for x in base["exclude"]):
            continue
        rows[name] = int(row["bytes"]), row["sha256"]

    def manifest():
        return "".join(f"{n}\t{s}\t{h}\n" for n, (s, h) in rows.items()).encode()

    checked(manifest(), base["runtimeSha256"])
    setup = p["setup"]
    rows[setup["path"]] = setup["bytes"], setup["sha256"]
    if len(rows) != p["files"] or sum(s for s, _ in rows.values()) != p["bytes"]:
        raise ValueError("Unexpected runtime closure")
    worker = source("verify-portable.ps1").replace(
        b"4DA0A29A597192E44DF917B0B313BD7EB7CC5328202B57FCF783A9840BB20B0D", p["runtimeSha256"].encode()
    )
    worker = worker.replace(digest(source("pinned-state.ps1")).encode(), p["stateSha256"].encode())
    entry = source("start-pinned-v2.ps1").replace(base["workerSha256"].encode(), p["workerSha256"].encode())
    state = source("pinned-state-v4.ps1" if p["revision"] == 5 else "pinned-state-v3.ps1")
    files = {
        "Guard/23196.tsv": checked(manifest(), p["runtimeSha256"]),
        "Guard/pinned-state.ps1": checked(state, p["stateSha256"]),
        "Guard/verify-portable.ps1": checked(worker, p["workerSha256"]),
        "Guard/start-pinned.ps1": checked(entry, p["entrySha256"]),
        "launch.ps1": source("launch-v4.ps1" if p["revision"] == 5 else "launch.ps1"),
        "USAGE.txt": usage("USAGE.txt", p["revision"]),
        "expand-suite.ps1": source("expand-suite.ps1"),
    }
    if (
        p["entrySha256"].encode() not in files["launch.ps1"]
        or p["runtimeSha256"].encode() not in files["expand-suite.ps1"]
    ):
        raise ValueError("Unexpected launcher or extractor pin")
    for app in ("wps", "et", "wpp"):
        files[app + ".cmd"] = (
            '@setlocal\r\n@set "PSModulePath="\r\n@"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" '
            f'-NoLogo -NoProfile -File "%~dp0launch.ps1" {app} %*\r\n'
        ).encode()
    return files, rows


def archive(work, name, contents):
    target = work / name
    with zipfile.ZipFile(target, "w") as z:
        for path in sorted(contents):
            z.writestr(
                zipfile.ZipInfo(path), (work / path).read_bytes(), zipfile.ZIP_DEFLATED, compresslevel=1
            )
    with zipfile.ZipFile(target) as z:
        if z.namelist() != sorted(contents):
            raise ValueError("Wrong archive members")
        for path, sha in contents.items():
            checked(z.read(path), sha)
    sha = digest(target.read_bytes()).lower()
    target.replace(dist / name)
    (dist / (name + ".sha256")).write_bytes(f"{sha}  {name}\n".encode())
    print(sha, name, flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--theme", action="store_true", help="Build pinned.5 with native system theme support")
    parser.add_argument("--installer", type=Path, default=dist / "WPSOffice_23196.exe")
    parser.add_argument("--seven-zip", default=shutil.which("7z.exe"))
    args = parser.parse_args()
    p = profile("portable-pinned-v4" if args.theme else "portable-pinned-v3")
    files, rows = tools(p)
    dist.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dist) as temp:
        work = Path(temp)
        (work / "Guard").mkdir()
        for path, content in files.items():
            (work / path).write_bytes(content)
        subprocess.run(
            [
                "powershell.exe",
                "-NoProfile",
                "-File",
                str(work / "expand-suite.ps1"),
                "-Installer",
                str(args.installer.resolve()),
                "-Manifest",
                str(work / "Guard/23196.tsv"),
                "-Suite",
                str(work / "Suite"),
                "-SevenZip",
                args.seven_zip,
            ],
            check=True,
            env={k: v for k, v in os.environ.items() if k.upper() != "PSMODULEPATH"},
        )
        public = {k: digest(v) for k, v in files.items()}
        private = {"Suite/" + n.replace("\\", "/"): h for n, (_, h) in rows.items()}
        archive(work, p["name"] + ".zip", private | public)
        archive(work, "wps-tools-" + p["version"] + "-pinned." + str(p["revision"]) + ".zip", public)


if __name__ == "__main__":
    main()
