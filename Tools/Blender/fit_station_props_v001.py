"""Offline Blender 5.2 prop reduction and structural checks. Use --work <temporary-directory> --install."""
import argparse
import hashlib
import io
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
ASSETS = {'orbit_beacon': ('OrbitBeacon', 'orbit_beacon_v001', 'OrbitBeacon', 0.53, 0), 'abyss_butter_fold': ('AbyssButterFold', 'abyss_butter_fold_v001', 'AbyssButterFold', 0.068, 0), 'eden_osmanthus_pot': ('EdenOsmanthusPot', 'eden_osmanthus_pot_v001', 'EdenOsmanthusPot', 0.163, 0), 'eden_osmanthus_cup': ('EdenOsmanthusCup', 'eden_osmanthus_cup_v001', 'EdenOsmanthusCup', 0.06, 0), 'eden_rain_spring': ('EdenRainSpring', 'eden_rain_spring_v001', 'EdenRainSpring', 0.211, 0), 'abyss_nacre_valve': ('AbyssNacreValve', 'abyss_nacre_valve_v001', 'AbyssNacreValve', 0.04, 0)}
RATIO = .088

def require(condition, msg):
    if not condition:
        raise ValueError(msg)


def read_glb(path):
    data = path.read_bytes()
    tag, version, size, n, kind = struct.unpack_from("<4sIII4s", data)
    require(tag == b"glTF" and version == 2 and size == len(data) and kind == b"JSON",
            f"Invalid glTF binary header on {path}")
    gltf = json.loads(data[20:20+n])
    length, kind = struct.unpack_from("<I4s", data, 20+n)
    require(kind == b"BIN\0" and len(data) == 28+n+length, "Expected one embedded binary buffer")
    return gltf, bytearray(data[28+n:])


def write_glb(path, gltf, binary):
    meta = json.dumps(gltf, separators=(",", ":")).encode("utf8")
    meta += b" " * (-len(meta) % 4)
    binary += b"\0" * (-len(binary) % 4)
    head = struct.pack("<4sIII4s", b"glTF", 2, len(meta)+len(binary)+28, len(meta), b"JSON")
    path.write_bytes(head + meta + struct.pack("<I4s", len(binary), b"BIN\0") + binary)


def array(gltf, binary, index):
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    dtype = np.dtype({5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[acc["componentType"]])
    width = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[acc["type"]]
    offset = acc.get("byteOffset", 0) + view.get("byteOffset", 0)
    return np.ndarray((acc["count"], width), dtype, binary, offset=offset,
                      strides=(view.get("byteStride", width*dtype.itemsize), dtype.itemsize))


def images(gltf, binary):
    for image in gltf["images"]:
        view = gltf["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        yield Image.open(io.BytesIO(binary[start:start+view["byteLength"]]))


def maps(gltf, binary):
    return [[im.width, im.height, im.mode] for im in images(gltf, binary)]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def vector(v):
    return [round(float(k), 7) for k in v]


def topology(points, uv, triangles):
    # Test shared geometry after resolving the vertex duplication caused by UV seams.
    unique, labels = np.unique(points, axis=0, return_inverse=True)
    indices = labels.reshape(-1)[triangles]
    edges = np.stack([indices, indices[:, [1, 2, 0]]], axis=2).reshape(-1, 2)
    order = edges[:, 0] > edges[:, 1]
    edges.sort(axis=1)
    _, group, counts = np.unique(edges, axis=0, return_inverse=True, return_counts=True)
    winding = (counts == 2) & (np.bincount(group.reshape(-1), weights=order) != 1)
    a, b, c = triangles.T
    normals = np.cross(points[b] - points[a], points[c] - points[a])
    areas = np.linalg.norm(normals, axis=1)
    u, v = uv[b]-uv[a], uv[c]-uv[a]
    uv_area = np.abs(u[:, 0]*v[:, 1] - u[:, 1]*v[:, 0])*.5
    return {
        "welded_vertices": len(unique),
        "welded_boundary_edges": int(np.sum(counts == 1)),
        "welded_nonmanifold_edges": int(np.sum(counts > 2)),
        "inconsistent_winding_edges": int(winding.sum()),
        "signed_volume_m3": float((points[a]*normals).sum()/6),
        "zero_area_faces": int(np.sum(areas == 0)),
        "zero_area_uv_faces": int(np.sum(uv_area == 0)),
        "near_zero_uv_body_area_fraction": float(areas[uv_area < 1e-8].sum()/areas.sum()),
    }


def skill(scripts, name, *args):
    cmd = [sys.executable, "-B", "-X", "utf8", scripts / (name+".py"), *args, "--json"]
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf8")
    if proc.returncode:
        raise RuntimeError(f"{name} failed. {proc.stderr}\n{proc.stdout}")
    return json.loads(proc.stdout)


def normals_and_indices(points, uv, faces):
    """Weld flat-shaded corners on gentle slopes, preserving hard edges and UV islands."""
    _, welded = np.unique(points, axis=0, return_inverse=True)
    welded = welded.reshape(-1)
    corners = faces.ravel()
    a, b, c = faces.T
    normals = np.cross(points[b]-points[a], points[c]-points[a]).astype(np.float64)

    def unit(v):
        return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-14)

    per_vertex = np.zeros((welded.max()+1, 3), dtype=np.float64)
    for group in (a, b, c):
        np.add.at(per_vertex, welded[group], normals)
    smooth = unit(per_vertex)[welded[corners]]
    flat = unit(normals).repeat(3, axis=0)
    safe = (smooth*flat).sum(axis=1) > math.cos(math.radians(38))
    corner_normal = np.where(safe[:, None], smooth, flat)
    attrs = np.column_stack((points[corners], corner_normal, uv[corners])).astype("<f4")
    unique, indices = np.unique(attrs, axis=0, return_inverse=True)
    ids = indices.astype("<u2" if len(unique) < 65535 else "<u4").reshape(-1, 3)
    return unique[:, :3], unique[:, 3:6], unique[:, 6:8], ids


def repack(gltf, binary, primitive, points, normals, uv, faces):
    attributes = primitive["attributes"]
    out = bytearray()
    accessors = gltf["accessors"]
    views = gltf["bufferViews"]
    replacements = {}
    for index, data in ((attributes["POSITION"], points), (attributes["NORMAL"], normals),
                        (attributes["TEXCOORD_0"], uv), (primitive["indices"], faces.ravel())):
        acc = accessors[index]
        acc["count"] = len(data)
        acc["componentType"] = 5126 if data.dtype.kind == "f" else (5123 if data.itemsize == 2 else 5125)
        if index == attributes["POSITION"]:
            acc.update(min=points.min(0).tolist(), max=points.max(0).tolist())
        require(not acc.get("byteOffset"), "Unexpected interleaved geometry")
        replacements[acc["bufferView"]] = data.tobytes()
    for i, view in enumerate(views):
        start = view.get("byteOffset", 0)
        payload = replacements[i] if i in replacements else binary[start:start+view["byteLength"]]
        out += b"\0"*(-len(out) % 4)
        view.update(byteOffset=len(out), byteLength=len(payload))
        out.extend(payload)
    gltf["buffers"][0]["byteLength"] = len(out)
    return out


def fit(path, output, kind):
    _, name, node, height, yaw = ASSETS[kind]
    gltf, binary = read_glb(path)
    if len(gltf["nodes"])==2 and gltf["nodes"][1]=={"children":[0],"name":"world"} and gltf["nodes"][0].get("mesh")==0:
        gltf["nodes"]=gltf["nodes"][:1]
        gltf["scenes"][0]["nodes"]=[0]
    require(len(gltf["meshes"]) == len(gltf["nodes"]) == len(gltf["materials"]) == 1,
            "Expected a single mesh, material and node")
    root = gltf["nodes"][0]
    require(not set(root).intersection(("matrix", "scale", "rotation", "translation")),
            "Apply node transforms before fitting")
    mesh = gltf["meshes"][0]
    primitive, = mesh["primitives"]
    attr = primitive["attributes"]
    require(set(attr) == {"POSITION", "NORMAL", "TEXCOORD_0"}, "Unexpected vertex layout")
    points = array(gltf, binary, attr["POSITION"])
    uv = array(gltf, binary, attr["TEXCOORD_0"])
    triangles = array(gltf, binary, primitive["indices"]).reshape(-1, 3)
    require(12000 <= len(triangles) <= 60000, "Unexpected triangle budget")
    theta = math.radians(yaw)
    c, s = math.cos(theta), math.sin(theta)
    points[:] = points @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T
    span = np.ptp(points[:, 1])
    foot = points[points[:, 1] <= points[:, 1].min() + .033*span]
    anchor = .5*(points.min(0) + points.max(0))
    anchor[1] = points[:, 1].min()
    points[:] = (points-anchor)*(height/span)
    root["name"], mesh["name"] = node, node+"Glaze"
    material = gltf["materials"][0]
    material["name"] = name+"_finish"
    pbr = material["pbrMetallicRoughness"]
    map_ids = [gltf["textures"][pbr[channel+"Texture"]["index"]]["source"]
               for channel in ("baseColor", "metallicRoughness")]
    require(map_ids == [0, 1], "Unexpected PBR channels")
    for i, item in enumerate(gltf["images"]):
        item["name"] = f"{name}_map{i}"
    textures = maps(gltf, binary)
    require(len(textures) == 2 and all(max(im[:2]) <= 2048 for im in textures), "Texture size mismatch")
    emission = None
    points, normals, uv, triangles = normals_and_indices(points, uv, triangles)
    require(np.isfinite(points).all() and np.allclose(np.linalg.norm(normals, axis=1), 1., atol=.001),
            "Non-finite geometry or invalid normals")
    require(abs(points[:, 1].min()) < 1e-5 and abs(points[:, 1].max()-height) < 1e-5, "Height mismatch")
    details = topology(points, uv, triangles)
    require(details["zero_area_faces"] == 0, "Degenerate geometry")
    write_glb(output, gltf, repack(gltf, binary, primitive, points, normals, uv, triangles))
    return {
        "axes": "Godot / glTF: +Y up, +Z front.", "units": "metres",
        "origin": "Grounded center of the box, Y = 0 at bottom.",
        "yaw_baked_degrees": yaw,
        "game_tris": len(triangles), "game_vertices": len(points),
        "low": vector(points.min(0)), "high": vector(points.max(0)), "size": vector(np.ptp(points, axis=0)),
        "images": textures, "material_maps": ["baseColor", "metallicRoughness"],
        "emission": emission, "topology": details, "runtime_sha256": digest(output),
        "bytes": output.stat().st_size,
    }


def build(kind, work, scripts, install):
    folder, stem, _, _, _ = ASSETS[kind]
    source = Path("Project Assets/03-3D-Assets") / folder / (stem.replace("_v001","_source_v001")+".glb")
    runtime = Path("Godot Project/atlas-glitch/models") / (stem+".glb")
    manifest = source.with_name(stem.replace("_v001", "_fit_v001")+".json")
    print(f"Inspecting {source}", flush=True)
    info = skill(scripts, "info", ROOT/source, "--skip-uv-overlap-check")
    require(info["blender_version"].startswith("5.2."), "Use Blender 5.2 LTS")
    original, = info["meshes"]["per_object"]
    require(original["has_uv"] and info["materials"]["count"] == 1, "Unexpected source geometry")
    reduced = work / (kind+"_opt.glb")
    output = work / runtime.name
    report = work / manifest.name
    print(f"Decimating {original['triangles']} triangles", flush=True)
    skill(scripts, "optimize", ROOT/source, "-o", reduced, "--weld-doubles",
          "--decimate-ratio", str(RATIO), "--texture-max", "2048")
    details = fit(reduced, output, kind)
    budget = skill(scripts, "check", output, "--target", "godot")
    require(budget["overall"] == "PASS", f"Godot budget check: {budget}")
    data = {
        "source": source.as_posix(), "runtime": runtime.as_posix(),
        "blender": info["blender_version"], "decimate_ratio": RATIO,
        "original_tris": original["triangles"], "original_vertices": original["vertices"],
        "source_images": maps(*read_glb(ROOT/source)), "src_sha256": digest(ROOT/source),
        **details,
        "godot_budget_checks": {row["check"]: row["status"] for row in budget["checks"]},
    }
    report.write_text(json.dumps(data, indent=2)+"\n", encoding="utf8")
    if install:
        targets = ((output, ROOT/runtime), (report, ROOT/manifest))
        for new, dest in targets:
            if dest.exists() and digest(new) != digest(dest):
                raise FileExistsError(f"Existing output differs, review {new} before replacing {dest}")
        for new, dest in targets:
            dest.parent.mkdir(parents=True, exist_ok=True)
            if not dest.exists():
                with dest.open("xb") as file:
                    file.write(new.read_bytes())
            require(digest(new) == digest(dest), f"Verification failed for {dest}")
    print(report, details["game_tris"], "triangles", details["game_vertices"], "vertices",
          details["emission"], flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True, help="Parent directory for staged files")
    parser.add_argument("--scripts", type=Path,
                        default=Path.home() / ".codex/skills/blender-skill/scripts")
    parser.add_argument("--asset", choices=ASSETS)
    parser.add_argument("--install", action="store_true")
    options = parser.parse_args()
    options.work.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="station_fit_", dir=options.work.resolve()))
    for variable in ("TEMP", "TMP", "TMPDIR"):
        os.environ[variable] = str(work)
    print("Staging in", work)
    for kind in [options.asset] if options.asset else ASSETS:
        build(kind, work, options.scripts.resolve(), options.install)


if __name__ == "__main__":
    main()
