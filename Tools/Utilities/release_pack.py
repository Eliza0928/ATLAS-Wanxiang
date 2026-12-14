"""Rebuild the 4.7.2 project with the team's distributed runtime resources.
Only handles the unencrypted v4 Windows pack shipped by ATLAS v1.0.0.
"""
import argparse
import hashlib
import mmap
import re
import shutil
import struct
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "Godot Project/atlas-glitch"
ASSETS = GAME / "release_assets.pck"
SETUP_SHA256 = "e2514c0f1512597f87cd58f33ccf2cfb8b2399b9da4f42f88d0f9a66f00dbdeb"
HEADER = struct.Struct("<4sIIIIIQQ")
ENTRY = struct.Struct("<QQ16sI")
OFFSET = 112


def members(pack, start=0):
    magic, version, major, minor, patch, flags, base, directory = HEADER.unpack_from(pack, start)
    if (magic, version, major, minor, patch, flags) != (b"GDPC", 4, 4, 7, 2, 2):
        raise ValueError("Expected the plain 4.7.2 v4 ATLAS resource pack")
    cursor = start + directory
    count, = struct.unpack_from("<I", pack, cursor)
    cursor += 4
    for _ in range(count):
        length, = struct.unpack_from("<I", pack, cursor)
        cursor += 4
        key = pack[cursor:cursor+length].rstrip(b"\0").decode()
        cursor += length
        offset, size, digest, mode = ENTRY.unpack_from(pack, cursor)
        cursor += ENTRY.size
        pos = start + base + offset
        data = pack[pos:pos+size]
        if mode != 0 or len(data) != size or hashlib.md5(data).digest() != digest:
            raise ValueError(f"Unexpected payload for {key}")
        yield key, data


def write_pack(path, entries):
    index = {}
    temp = path.with_suffix(".pck.tmp")
    with temp.open("wb") as target:
        target.write(bytes(OFFSET))
        for key, data in entries:
            if key in index:
                raise ValueError(f"Duplicate resource {key}")
            index[key] = ENTRY.pack(target.tell()-OFFSET, len(data), hashlib.md5(data).digest(), 0)
            target.write(data)
            target.write(bytes(-target.tell() % 32))
        directory = target.tell()
        target.write(struct.pack("<I", len(index)))
        for key in sorted(index):
            name = key.encode()
            name += bytes(-len(name) % 4)
            target.write(struct.pack("<I", len(name)) + name + index[key])
        target.seek(0)
        target.write(HEADER.pack(b"GDPC", 4, 4, 7, 2, 2, OFFSET, directory))
    temp.replace(path)
    print(path, len(index), "resources")


def assets(exe):
    with exe.open("rb") as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as pack:
        length, magic = struct.unpack_from("<Q4s", pack, len(pack)-12)
        if magic != b"GDPC":
            raise ValueError("Missing ATLAS pack")
        for key, data in members(pack, len(pack)-12-length):
            if key == "icon.svg":
                (GAME / key).write_bytes(data)
            elif key.startswith(".godot/imported/icon.svg-"):
                continue  # project.godot imports this SVG directly
            elif key == ".godot/uid_cache.bin":
                # Keep resource IDs for compiled dependencies, never editor caches.
                count, = struct.unpack_from("<I", data)
                pos = 4
                ids = []
                for _ in range(count):
                    uid, size = struct.unpack_from("<QI", data, pos)
                    pos += 12
                    path = data[pos:pos+size].decode()
                    pos += size
                    if path.startswith(("res://models/", "res://ui/", "res://textures/", "res://audio/", "res://assets/")) or path.endswith((".png", ".tres")):
                        ids.append(f"{uid} {path}")
                yield "release_ids.txt", "\n".join(ids).encode()
            elif (key.startswith(("models/", "ui/", "audio/", "textures/", "assets/", ".godot/imported/"))
                  or key.endswith(".import") and key != "icon.svg.import"
                  or key == "shaders/abyss_luminance_v001.tres.remap"
                  or key.endswith("-abyss_luminance_v001.res")):
                yield key, data


def restore(setup, seven_zip):
    with setup.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != SETUP_SHA256:
            raise ValueError("Expected the Windows installer from the ATLAS v1.0.0 release")
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run([seven_zip, "e", str(setup), "-o"+folder, "ATLAS.exe", "Credits.txt"], check=True)
        write_pack(ASSETS, assets(Path(folder) / "ATLAS.exe"))
        shutil.copyfile(Path(folder) / "Credits.txt", ROOT / "Credits.txt")


def studio_files():
    # Use the exact import outputs declared by Godot, never stale cache matches.
    for model in ("abyss_return_lamp_v001", "abyss_scallop_cup_v001",
                  "abyss_tide_radio_v001", "abyss_water_samples_v001", "abyss_sea_fan_v001",
                  "eden_firefly_bloom_v001", "eden_weather_orb_v001",
                  "abyss_humpback_v001", "abyss_canopy_v001", "abyss_window_trim_v001",
                  "abyss_gill_cover_v001", "abyss_hourglass_v001", "abyss_feeder_dial_v001",
                  "abyss_eelgrass_v001", "abyss_shell_pull_v001", "abyss_fish_press_v001"):
        files = sorted((GAME / "models").glob(model + "*.import"))
        if len(files) != 3:
            raise ValueError(f"Import {model} and its two textures with Godot 4.7.2 first")
        yield from imported_resources(files)
    shell = sorted((GAME / "models").glob("lambis_shell_2k_v001*.import"))
    if len(shell) != 4:
        raise ValueError("Import the shell and its three PBR maps first")
    yield from imported_resources(shell)
    for slug in ("orbit_beacon", "abyss_butter_fold", "eden_osmanthus_pot", "eden_osmanthus_cup",
                 "eden_rain_spring", "abyss_nacre_valve", "orbit_floor", "orbit_wall"):
        items = sorted((GAME / "models").glob(slug+"_v001*.import"))
        if len(items) != 3:
            raise ValueError(f"Import {slug} and its two textures before packaging")
        yield from imported_resources(items)
    # These three GLBs contain material colours, with no external maps.
    names = ("five_arm_starfish_7028", "giant_clam_7022", "tall_tube_sponge_cluster_7017")
    yield from imported_resources(GAME / f"models/reef_{name}_v001.glb.import" for name in names)
    maps = ("terlenka_nor_gl", "terlenka_rough", "book_pattern_nor_gl", "book_pattern_rough",
            "oak_veneer_01_diff", "oak_veneer_01_nor_gl", "oak_veneer_01_rough")
    yield from imported_resources(GAME / f"textures/{name}_1k.jpg.import" for name in maps)


def imported_resources(files):
    for file in files:
        text = file.read_text(encoding="utf-8")
        paths = re.findall(r'^path(?:\.\w+)?="res://(\.godot/imported/[^"]+)"', text, re.M)
        uid = re.search(r'^uid="(uid://\w+)"', text, re.M)
        if not paths or not uid:
            raise ValueError(f"Invalid Godot import file {file}")
        yield file.relative_to(GAME).as_posix(), paths, uid[1]


def game_files():
    studio = list(studio_files())
    # Godot's runtime expects a class list, even with no class_name declarations.
    yield ".godot/global_script_class_cache.cfg", b"list=[]\n"
    with ASSETS.open("rb") as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as pack:
        for key, data in members(pack):
            if key == "release_ids.txt":
                for sidecar, _, uid in studio:
                    data += f"\n{uid} res://{sidecar.removesuffix('.import')}".encode()
                for uid in sorted(GAME.glob("scripts/*.gd.uid")):
                    name = uid.with_suffix("").relative_to(GAME).as_posix()
                    data += f"\n{uid.read_text().strip()} res://{name}".encode()
            if not key.startswith(".godot/imported/icon.svg-"):
                yield key, data
    for sidecar, paths, _ in studio:
        for path in [sidecar, *paths]:
            yield path, (GAME / path).read_bytes()
    for pattern in ("project.godot", "scripts/*.gd", "shaders/*.gdshader", "scenes/*.tscn",
                    "icon.svg", "icon.svg.import", ".godot/imported/icon.svg-*.ctex",
                    "ui/journey_*_v002.png.import", ".godot/imported/journey_*_v002.png-*.ctex"):
        for file in sorted(GAME.glob(pattern)):
            yield file.relative_to(GAME).as_posix(), file.read_bytes()


def build(template, target=None):
    target = target or ROOT / "Build/ATLAS-Station"
    target.mkdir(parents=True, exist_ok=True)
    write_pack(target / "ATLAS.pck", game_files())
    shutil.copyfile(template, target / "ATLAS.exe")
    shutil.copyfile(ROOT / "Credits.txt", target / "Credits.txt")
    shutil.copyfile(ROOT / "Play.txt", target / "Play.txt")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--setup", type=Path, help="Original ATLAS Windows installer")
    parser.add_argument("--seven-zip", default="7z")
    parser.add_argument("--template", type=Path, help="Godot 4.7.2 windows_release_x86_64.exe")
    parser.add_argument("--output", type=Path, help="Separate Windows game folder for this build")
    args = parser.parse_args()
    if args.setup:
        restore(args.setup, args.seven_zip)
    if args.template:
        build(args.template, args.output)
    if not (args.template or args.setup):
        parser.error("Provide --setup or --template")
