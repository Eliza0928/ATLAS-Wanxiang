"""Recover the reusable v1.0.2 runtime from the published Station Windows ZIP."""
import argparse
import hashlib
import mmap
import shutil
import tempfile
import zipfile
from pathlib import Path

from release_pack import ASSETS, ROOT, members, studio_files, write_pack

PACKAGE = "ATLAS-Station-Windows-x64.zip"
ZIP_SHA256 = "a92794c98ca9a15a2a0505125353230430d23a842900d498f0effcf1da38e270"
ASSET_SHA256 = "7c500c9ecb9b16d32f2043f37ffa958725ea71473f9923e00969112375bd7bd5"


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def base_files(pack):
    # Studio assets and room thumbnails are imported from the Git checkout.
    exclude = {path for name, outputs, _ in studio_files() for path in [name, *outputs]}
    data = {}
    for key, payload in members(pack):
        if key in {"project.godot", "icon.svg", "icon.svg.import", ".godot/global_script_class_cache.cfg"}:
            continue
        if key.endswith((".gd", ".gdshader", ".tscn")) or key in exclude:
            continue
        if key.rsplit("/", 1)[-1].startswith("journey_"):
            continue
        if key == "release_ids.txt":
            # Strip the script and studio UIDs appended by game_files().
            payload = payload.partition(b"\nuid://")[0]
        data[key] = payload
    # The original import replaced .godot/uid_cache.bin in place.
    for key in sorted(data, key=lambda k: ".godot/uid_cache.bin" if k == "release_ids.txt" else k):
        yield key, data.pop(key)


def restore(archive):
    if ASSETS.exists():
        if sha256(ASSETS) == ASSET_SHA256:
            print("Verified existing", ASSETS)
            return
        raise SystemExit(f"Will not overwrite different resources at {ASSETS}")
    if sha256(archive) != ZIP_SHA256:
        raise SystemExit(f"Expected the original v1.0.2-station release file {PACKAGE}")
    with tempfile.TemporaryDirectory(prefix="atlas-restore-") as folder:
        full = Path(folder) / "ATLAS.pck"
        base = Path(folder) / "base.pck"
        with zipfile.ZipFile(archive) as source, source.open("ATLAS-Station/ATLAS.pck") as pck:
            with full.open("wb") as target:
                shutil.copyfileobj(pck, target)
        with full.open("rb") as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as pack:
            write_pack(base, base_files(pack))
        if sha256(base) != ASSET_SHA256:
            raise SystemExit("Incorrect base pack. No files installed.")
        with base.open("rb") as source, ASSETS.open("xb") as target:
            shutil.copyfileobj(source, target)
        print("Restored", ASSETS, ASSET_SHA256)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, nargs="?", default=ROOT / "Build" / PACKAGE)
    restore(parser.parse_args().archive)
