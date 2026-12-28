"""Install a verified local OutRun build as outrun.zip on explicit request."""
import argparse
import json
import os
from pathlib import Path
import tempfile
import zipfile

from project import digest, require, run_mame
from test_performance import OUT, package
import py7zr


def verified_package():
    timing = json.loads(OUT.read_text())
    require(timing["status"] == "passed" and len(timing["cases"]) == 6, "timing suite")
    builds = timing["builds"]
    for tree in ("originals", "outrun-unlimited"):
        require(package(tree) == builds[tree], "rebuild or retest " + tree)
    for report, count in (("game-tests.json", 36), ("extended-tests.json", 8),
                          ("traffic-tests.json", 5)):
        data = json.loads((OUT.parent / report).read_text())
        require(data["status"] == "passed" and len(data["cases"]) == count, report)
        require(all(row["archive"] == builds[row["tree"]]["archive"]
                    for row in data["cases"]), "stale " + report)
    return builds["outrun-unlimited"]["archive"]


def prepare(work, expected):
    source = OUT.parent / "outrun.7z"
    require(digest(source.read_bytes()) == expected, "archive changed")
    files = work / "members"
    files.mkdir()
    with py7zr.SevenZipFile(source) as archive:
        names = archive.getnames()
        require(len(names) == len(set(names)), "duplicate archive entry")
        archive.extractall(files)
    dest = work / "outrun.zip"
    with zipfile.ZipFile(dest, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for name in names:
            archive.write(files / name, name)
    with zipfile.ZipFile(dest) as archive:
        require(archive.testzip() is None and len(archive.infolist()) == len(names), "ZIP integrity")
        for item in archive.infolist():
            path = files / item.filename
            require(item.is_dir() == path.is_dir(), item.filename)
            if not item.is_dir():
                require(archive.read(item) == path.read_bytes(), item.filename)
    print("Verified", len(names), "entries against the tested archive", flush=True)
    run_mame(work)
    return dest.read_bytes()


def install(folder):
    target = folder / "outrun.zip"
    require(folder.is_dir() and not target.is_symlink(), target)
    require(not (folder / "outrun.7z").exists(), "conflicting outrun.7z in destination")
    prior = target.read_bytes() if target.exists() else None
    version = verified_package()
    with tempfile.TemporaryDirectory(dir=OUT.parent) as temp:
        data = prepare(Path(temp), version)
    require(verified_package() == version, "build changed during ZIP check")
    if prior is not None:
        backup = Path("build", "outrun-before-" + digest(prior)[:12] + ".zip")
        if not backup.exists():
            with backup.open("xb") as stream:
                stream.write(prior)
        require(backup.read_bytes() == prior, "backup mismatch")
        print("Backup", backup.resolve(), flush=True)
    # Stage on the same volume. The running game can only see complete ZIPs.
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        candidate = Path(temp) / "outrun.zip"
        candidate.write_bytes(data)
        require(candidate.read_bytes() == data, "copy mismatch")
        require((target.read_bytes() if target.exists() else None) == prior,
                "destination changed during verification")
        os.replace(candidate, target)
        try:
            require(target.read_bytes() == data, "installed bytes differ")
            with zipfile.ZipFile(target) as archive:
                require(archive.testzip() is None, "installed ZIP integrity")
        except Exception:
            if prior is not None:
                candidate.write_bytes(prior)
                os.replace(candidate, target)
            else:
                os.replace(target, candidate)
            raise
    print("Verified installation", target, digest(data))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("roms", type=Path)
    install(parser.parse_args().roms)
