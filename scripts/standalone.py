"""Repackage the verified pinned.4 tree for local installation. Never publish this ZIP."""

from pathlib import Path
import tempfile
import zipfile

from release import checked, digest, dist, profile, source, tools

VERSION = "12.2.0.23196-pinned.4"
KIT = "wps-tools-" + VERSION + ".zip"
KIT_HASH = "49C5EB7C246B8388E2BCEBE84815AD283BA1D21AA62D42DCC0CF237E3CC5E029"
NAME = "wps-" + VERSION + ".zip"
ZIP_HASH = "7F84212D41D5A949DA2B33B54560A8803AE63825CB16A86C78B57B82C9008ED3"
STARTUP = "Suite/office6/startup/"


def main():
    kit, rows = tools(profile("portable-pinned-v3"))
    checked((dist / KIT).read_bytes(), KIT_HASH)
    with zipfile.ZipFile(dist / KIT) as published:
        if published.namelist() != sorted(kit) or any(published.read(k) != v for k, v in kit.items()):
            raise ValueError("Tools differ from pinned.4")

    expected = {"Suite/" + n.replace("\\", "/"): sha for n, (_, sha) in rows.items()}
    expected.update({n: digest(data) for n, data in kit.items()})
    usage = source("standalone.txt")
    with tempfile.TemporaryDirectory(dir=dist) as temp:
        target = Path(temp) / NAME
        with zipfile.ZipFile(dist / "portable-pinned-v3.zip") as src, zipfile.ZipFile(target, "w") as dst:
            if src.namelist() != sorted(expected):
                raise ValueError("Unexpected source members")
            for name, sha in sorted(expected.items()):
                data = checked(src.read(name), sha)
                if name != "expand-suite.ps1":
                    dst.writestr(
                        zipfile.ZipInfo(name), usage if name == "USAGE.txt" else data,
                        zipfile.ZIP_DEFLATED, compresslevel=1,
                    )
            # Pre-create the allowed empty directory for global installs.
            dst.writestr(zipfile.ZipInfo(STARTUP), b"")

        del expected["expand-suite.ps1"]
        expected["USAGE.txt"] = digest(usage)
        expected[STARTUP] = digest(b"")
        with zipfile.ZipFile(target) as result:
            if sorted(result.namelist()) != sorted(expected):
                raise ValueError("Unexpected standalone members")
            for name, sha in expected.items():
                checked(result.read(name), sha)
        checked(target.read_bytes(), ZIP_HASH)
        sha = ZIP_HASH.lower()
        target.replace(dist / NAME)
        (dist / (NAME + ".sha256")).write_bytes(f"{sha}  {NAME}\n".encode())
        print(f"{len(rows)} Suite files, {len(kit) - 1} support files, 1 empty directory")
        print(sha, NAME)


if __name__ == "__main__":
    main()
