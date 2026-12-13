"""Build Windows Lite from the verified v1.0.2 or Residents ZIP.

Requires Python 3.11+, zstandard 0.26 and the Godot 4.7.2 console executable.
Usage from the root:
  python Tools/Utilities/lite_pack.py --godot <godot.exe> \
    --source Build/ATLAS-Residents-Windows-x64.zip --output Build
Choose a temporary directory with at least 2 GB free via TMPDIR.
"""
import argparse
import hashlib
import math
import mmap
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import zipfile

import zstandard as zstd

from release_pack import members, write_pack

SOURCE_SHA = "e375c9ced8569f0cc4e284e6b76f6ad7527625fc1a6ed013862479c601fc9b3b"
RESIDENTS_SHA = "d9c56d8a4a93526f62375b53924336cca887474abaad671244e860da53c54ff4"
SOURCES = {
    SOURCE_SHA: ("ATLAS", "ATLAS-v1.0.2-Lite-Windows-x64.zip"),
    RESIDENTS_SHA: ("ATLAS-Residents", "ATLAS-Residents-Lite-Windows-x64.zip"),
}
HEADER = struct.Struct("<4sIII")
TEXTURE = struct.Struct("<IHHII")
BLOCK_BYTES = {17: 8, 19: 16, 21: 16}
KEEP_DETAIL = ("review_moon_", "player_character_", "cloud_garden_v021_Cloud Garden tree")
NOTES = """ATLAS · 万象居所    v1.0.2 Lite    Windows x64

完整解压 ZIP 后，双击 ATLAS.exe。请把 ATLAS.pck 留在同一文件夹。
无需安装 Godot，无需登录。按 F1 查看操作，长按 Tab 选房，按 G 使用沙漏。
完整路线和存档说明见 Play.txt。三间居所和玩法均保留。
轻量版选用较小的 3D 贴图及模型细节层级，保留界面、音频和原有存档格式。
完整画质与工程下载 https://github.com/Eliza0928/ATLAS-Wanxiang/releases/tag/v1.0.2
"""


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def level_size(w, h, fmt):
    return math.ceil(w / 4) * math.ceil(h / 4) * BLOCK_BYTES[fmt]


def trim_mips(name, blob):
    """Select a precomputed S3TC mip chain. Leave 2D/WebP and non-mip textures untouched."""
    if blob[:8] != b"GST2\x01\x00\x00\x00":
        raise ValueError(f"Unexpected texture header: {name}")
    mode, w, h, mips, fmt = TEXTURE.unpack_from(blob, 36)
    # The planet fills the viewport during gravity reversal. Keep the original top mip.
    if mode or not mips or fmt not in BLOCK_BYTES or name.startswith("review_earth_"):
        return blob
    limit = 1024 if name.startswith(KEEP_DETAIL) else 512
    if max(w, h) <= limit:
        return blob
    if struct.unpack_from("<II", blob, 8) != (w, h):
        raise ValueError(f"Unexpected display size: {name}")
    sizes = [level_size(max(1, w >> i), max(1, h >> i), fmt) for i in range(mips + 1)]
    if 52 + sum(sizes) != len(blob):
        raise ValueError(f"Bad mip chain: {name}")
    skip = 0
    while max(w, h) > limit and skip < mips:
        w, h = max(1, w >> 1), max(1, h >> 1)
        skip += 1
    head = bytearray(blob[:52])
    struct.pack_into("<II", head, 8, w, h)
    TEXTURE.pack_into(head, 36, mode, w, h, mips - skip, fmt)
    return bytes(head) + blob[52 + sum(sizes[:skip]):]


def unpack_scene(blob):
    magic, codec, block, length = HEADER.unpack_from(blob)
    if (magic, codec, blob[-4:]) != (b"RSCC", 2, b"RSCC") or block == 0:
        raise ValueError("Expected Godot Zstandard scene blocks")
    sizes = struct.unpack_from(f"<{length // block + 1}I", blob, 16)
    pos = HEADER.size + 4 * len(sizes)
    data = bytearray()
    decoder = zstd.ZstdDecompressor()
    for size in sizes:
        if size:
            data.extend(decoder.decompress(blob[pos:pos+size], max_output_size=block))
        pos += size
    if len(data) != length or pos != len(blob)-4:
        raise ValueError("Unexpected scene length")
    return data


def repack_scene(blob):
    if len(blob) < 128 * 1024 or blob[:4] != b"RSCC":
        return blob
    data = unpack_scene(blob)
    block = 1024 * 1024
    encoder = zstd.ZstdCompressor(level=19)
    blocks = [encoder.compress(data[p:p+block]) for p in range(0, len(data)+1, block)]
    lengths = struct.pack(f"<{len(blocks)}I", *map(len, blocks))
    out = HEADER.pack(b"RSCC", 2, block, len(data)) + lengths + b"".join(blocks) + b"RSCC"
    if unpack_scene(out) != data:
        raise ValueError("Scene re-encoding mismatch")
    return min(blob, out, key=len)


def convert(pack, folder):
    small_tex = scenes = 0
    with pack.open("rb") as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as mem:
        for key, data in members(mem):
            if key.endswith(".ctex"):
                orig = len(data)
                data = trim_mips(Path(key).name, data)
                small_tex += len(data) < orig
            elif key.endswith(".scn"):
                alt = folder / Path(key).name
                if alt.exists():
                    data = alt.read_bytes()
                    scenes += 1
                data = repack_scene(data)
            yield key, data
    print(f"Optimized {scenes} scenes and {small_tex} textures")


def convert_scenes(godot, source, folder):
    folder.mkdir()
    profile = folder.parent / "profile"
    profile.mkdir()
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        env[key] = str(profile)
    tool = Path(__file__).resolve().with_name("lite_scenes.gd")
    job = subprocess.run([godot, "--headless", "--main-pack", source, "--script", tool, "--", folder],
                         env=env, capture_output=True, timeout=300)
    log = (job.stdout + job.stderr).decode("utf-8", errors="replace")
    print(log)
    if job.returncode or "ATLAS_LITE" not in log or "ERROR:" in log or "WARNING:" in log:
        raise RuntimeError("Godot scene build failed")


def bundle(folder, target):
    with zipfile.ZipFile(target, "x", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for filename in ("ATLAS.exe", "ATLAS.pck", "Play.txt", "Credits.txt", "Lite.txt"):
            z.write(folder / filename, folder.name + "/" + filename)
    with zipfile.ZipFile(target) as z:
        if z.testzip() is not None:
            raise ValueError("ZIP checksum mismatch")
    print(target.name, target.stat().st_size, sha256(target))


def make_lite(source, godot, output):
    checksum = sha256(source)
    if checksum not in SOURCES:
        raise ValueError("Expected a verified ATLAS v1.0.2 or Residents Windows ZIP")
    prefix, archive_name = SOURCES[checksum]
    output.mkdir(exist_ok=True, parents=True)
    dest = output / archive_name
    if dest.exists():
        raise FileExistsError(dest)
    with tempfile.TemporaryDirectory(prefix="AtlasLite-") as scratch:
        scratch = Path(scratch)
        scenes = scratch / "scenes"
        folder = scratch / (prefix + "-Lite")
        folder.mkdir()
        with zipfile.ZipFile(source) as z:
            for filename in ("ATLAS.exe", "Play.txt", "Credits.txt", "ATLAS.pck"):
                out = scratch / "original.pck" if filename == "ATLAS.pck" else folder / filename
                with z.open(prefix + "/" + filename) as src, out.open("wb") as dst:
                    shutil.copyfileobj(src, dst, 1024 * 1024)
        pack = scratch / "original.pck"
        convert_scenes(godot, pack, scenes)
        write_pack(folder / "ATLAS.pck", convert(pack, scenes))
        notes = NOTES
        if checksum == RESIDENTS_SHA:
            notes = NOTES.replace("v1.0.2", "v1.0.2-residents")
            notes += "\n按 Home 回到 Luna 的家，按 O 进入造物工作室，按 K 查看摆件或挂牌。\n"
            notes += "三位居民在同一台电脑上切换，造物从六款预生成模型中匹配。\n"
            with (folder / "Credits.txt").open("a", encoding="utf-8") as credits:
                credits.write("\nATLAS Residents: the return lamp and scallop cup use the team's pre-generated V2Fun assets.\n")
        (folder / "Lite.txt").write_text(notes, encoding="utf-8-sig")
        bundle(folder, dest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", required=True)
    args = parser.parse_args()
    make_lite(args.source, args.godot, args.output)
