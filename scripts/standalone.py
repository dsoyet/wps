"""Repackage the verified fixed tree for local installation. Never publish this ZIP."""

import argparse
from pathlib import Path
import tempfile
import zipfile

from release import checked, digest, dist, profile, tools, usage

PINS = {
    4: (
        "49C5EB7C246B8388E2BCEBE84815AD283BA1D21AA62D42DCC0CF237E3CC5E029",
        "7F84212D41D5A949DA2B33B54560A8803AE63825CB16A86C78B57B82C9008ED3",
    ),
    5: (
        "398436E36CECBB5D2174383CAC5F994BD0635CA1C17F429A99A8951A3C2E77E3",
        "7A353A1C14524E11A48EA2AD16DA126FD73D438AF3369D6D6F0A86F7A84ECE91",
    ),
}
STARTUP = "Suite/office6/startup/"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--theme", action="store_true", help="Package the pinned.5 system theme build")
    p = profile("portable-pinned-v4" if parser.parse_args().theme else "portable-pinned-v3")
    kit, rows = tools(p)
    suffix = p["version"] + "-pinned." + str(p["revision"]) + ".zip"
    kit_name = "wps-tools-" + suffix
    name_out = "wps-" + suffix
    kit_hash, zip_hash = PINS[p["revision"]]
    checked((dist / kit_name).read_bytes(), kit_hash)
    with zipfile.ZipFile(dist / kit_name) as published:
        if published.namelist() != sorted(kit) or any(published.read(k) != v for k, v in kit.items()):
            raise ValueError("Tools differ from the pinned release")

    expected = {"Suite/" + n.replace("\\", "/"): sha for n, (_, sha) in rows.items()}
    expected.update({n: digest(data) for n, data in kit.items()})
    instructions = usage("standalone.txt", p["revision"])
    with tempfile.TemporaryDirectory(dir=dist) as temp:
        target = Path(temp) / name_out
        with zipfile.ZipFile(dist / (p["name"] + ".zip")) as src, zipfile.ZipFile(target, "w") as dst:
            if src.namelist() != sorted(expected):
                raise ValueError("Unexpected source members")
            for name, sha in sorted(expected.items()):
                data = checked(src.read(name), sha)
                if name != "expand-suite.ps1":
                    dst.writestr(
                        zipfile.ZipInfo(name), instructions if name == "USAGE.txt" else data,
                        zipfile.ZIP_DEFLATED, compresslevel=1,
                    )
            # Pre-create the allowed empty directory for global installs.
            dst.writestr(zipfile.ZipInfo(STARTUP), b"")

        del expected["expand-suite.ps1"]
        expected["USAGE.txt"] = digest(instructions)
        expected[STARTUP] = digest(b"")
        with zipfile.ZipFile(target) as result:
            if sorted(result.namelist()) != sorted(expected):
                raise ValueError("Unexpected standalone members")
            for name, sha in expected.items():
                checked(result.read(name), sha)
        checked(target.read_bytes(), zip_hash)
        sha = zip_hash.lower()
        target.replace(dist / name_out)
        (dist / (name_out + ".sha256")).write_bytes(f"{sha}  {name_out}\n".encode())
        print(f"{len(rows)} Suite files, {len(kit) - 1} support files, 1 empty directory")
        print(sha, name_out)


if __name__ == "__main__":
    main()
