"""Run the Godot checks in disposable profiles. No player saves are used."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import os
import subprocess
import sys
import tempfile

GAME = Path(__file__).resolve().parents[2] / "Godot Project/atlas-glitch"


def temporary_profile():
    # D3D12 shader-cache paths can exceed MAX_PATH, including during cleanup.
    parent = os.path.abspath(tempfile.gettempdir())
    if os.name == "nt" and not parent.startswith("\\\\"):
        parent = "\\\\?\\" + parent
    return tempfile.TemporaryDirectory(prefix="AtlasChecks-", dir=parent)


def check(file):
    name = file.stem.removeprefix("check_")
    graphical = name == "orbit_cleanup"
    args = [options.godot, "--path", str(GAME), "--fixed-fps", "60", "--quit-after", "4500"]
    args += ["--audio-driver", "Dummy", "--windowed", "--disable-vsync"] if graphical else ["--headless"]
    args += ["--script", "res://tests/" + file.name]
    if graphical:
        args += ["--", "--small-window"]
    with temporary_profile() as folder:
        if os.name == "nt" and not folder.startswith("\\\\?\\UNC\\"):
            folder = folder.removeprefix("\\\\?\\")  # Godot uses normal drive paths.
        profile = dict(os.environ)
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "HOME"):
            profile[key] = folder
        try:
            run = subprocess.run(args, env=profile, capture_output=True, timeout=180)
        except subprocess.TimeoutExpired:
            return False, name + " timed out"
    lines = (run.stdout + b"\n" + run.stderr).decode("utf-8", "replace").splitlines()
    problems = [line for line in lines if "ERROR:" in line or "WARNING:" in line or line.startswith("FAIL")]
    # Standalone GDScript assertions can print an error without a nonzero exit.
    completed = any("PASS" in line or "failures: 0" in line or '"success":true' in line for line in lines)
    if name == "atlas_residents":
        completed = any(line.startswith("ATLAS RESIDENTS ") and line.endswith("checks / 0 failures") for line in lines)
    ok = run.returncode == 0 and completed and not problems
    result = name if ok else name + f" (exit {run.returncode})\n" + "\n".join((problems or lines)[:6])
    return ok, result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Use the console executable on Windows")
    parser.add_argument("--display", action="store_true", help="Also run the mouse-capture test in a window")
    parser.add_argument("--jobs", type=int, default=1)
    options = parser.parse_args()
    files = sorted((GAME / "tests").glob("check_*.gd"))
    if not options.display:
        files = [f for f in files if f.stem != "check_orbit_cleanup"]
    if not files:
        sys.exit("No tests found")
    passed = 0
    with ThreadPoolExecutor(max_workers=options.jobs) as pool:
        for success, result in pool.map(check, files):
            passed += int(success)
            print("PASS" if success else "FAIL", result, flush=True)
    print(f"{passed}/{len(files)} checks passed")
    sys.exit(int(passed != len(files)))
