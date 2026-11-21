"""Package all Factorio mods in this repository.

Every subdirectory containing an info.json is treated as a mod.  Zips are
written to build/ as {mod-name}_{version}.zip (the naming the mod portal
requires).  A zip is only regenerated when the mod's file contents change
since the last run; the hash of each mod is tracked in
build/.package_state.json.
"""

import argparse
import hashlib
import json
import re
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
BUILD_DIR = ROOT / "build"
STATE_FILE = BUILD_DIR / ".package_state.json"

VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
FACTORIO_VERSION_RE = re.compile(r"^\d+\.\d+$")
GENERATORS = [
    (ROOT / "ionicons" / "factorio-mod.py", ROOT / "ionicons" / "out" / "ionicons"),
]
STALE_ZIP_RE = re.compile(r"^(.+)_\d+\.\d+\.\d+\.zip$")


def mod_files(mod_dir: Path):
    """Yield (relative posix path, absolute path) for every file in the mod."""
    for path in sorted(mod_dir.rglob("*")):
        if path.is_file():
            yield path.relative_to(mod_dir).as_posix(), path


def content_hash(mod_dir: Path) -> str:
    """Stable sha256 over every file in the mod (path + bytes)."""
    h = hashlib.sha256()
    for rel, path in mod_files(mod_dir):
        h.update(rel.encode("utf-8") + b"\0")
        with open(path, "rb") as f:
            for chunk in iter(lambda: f.read(65536), b""):
                h.update(chunk)
    return h.hexdigest()


def make_zip(mod_dir: Path, name: str, version: str, out: Path) -> None:
    """Zip the mod into out as {name}_{version}/... and replace atomically."""
    root = f"{name}_{version}"
    tmp = out.with_suffix(out.suffix + ".tmp")
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
        for rel, path in mod_files(mod_dir):
            z.write(path, f"{root}/{rel}")
    tmp.replace(out)


def run_generators(force: bool) -> None:
    for script, _ in GENERATORS:
        cmd = [sys.executable, str(script)] + (["--force"] if force else [])
        print(f"  generating {script.parent.name}")
        subprocess.run(cmd, check=True, cwd=script.parent)


def find_mods(root: Path):
    for d in sorted(root.iterdir()):
        if d.is_dir() and (d / "info.json").is_file():
            yield d
    for _, out_dir in GENERATORS:
        if (out_dir / "info.json").is_file():
            yield out_dir


def warn(mod_dir: Path, info: dict) -> None:
    name, version = info.get("name"), info.get("version")
    if not VERSION_RE.match(version or ""):
        print(f"  WARNING: {name or mod_dir.name}: version {version!r} is not "
              f"'N.N.N' - the mod portal will reject it", file=sys.stderr)
    fv = info.get("factorio_version")
    if fv is not None and not FACTORIO_VERSION_RE.match(fv):
        print(f"  WARNING: {name or mod_dir.name}: factorio_version {fv!r} is "
              f"not 'N.N' - the mod portal will reject the mod", file=sys.stderr)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--build-dir", type=Path, default=BUILD_DIR,
                    help="directory the zips are written to (default: build/)")
    ap.add_argument("--force", action="store_true",
                    help="regenerate every zip even if nothing changed")
    ap.add_argument("--no-clean", action="store_true",
                    help="do not delete zips of old versions of known mods")
    args = ap.parse_args()

    build_dir = args.build_dir.resolve()
    build_dir.mkdir(parents=True, exist_ok=True)
    state_file = build_dir / STATE_FILE.name

    state = {}
    if state_file.is_file():
        state = json.loads(state_file.read_text(encoding="utf-8"))

    run_generators(args.force)

    expected_zips = {}
    packaged = skipped = 0
    for mod_dir in find_mods(ROOT):
        info = json.loads((mod_dir / "info.json").read_text(encoding="utf-8"))
        name, version = info["name"], info["version"]
        warn(mod_dir, info)
        if name != mod_dir.name:
            print(f"  WARNING: {mod_dir.name}/: info.json name is {name!r}, "
                  f"expected {mod_dir.name!r}", file=sys.stderr)

        zip_path = build_dir / f"{name}_{version}.zip"
        expected_zips[name] = zip_path.name
        h = content_hash(mod_dir)
        st = state.get(name)
        if not args.force and zip_path.is_file() and st and st.get("hash") == h:
            print(f"  unchanged  {zip_path.name}")
            skipped += 1
            continue
        make_zip(mod_dir, name, version, zip_path)
        state[name] = {"hash": h, "zip": zip_path.name}
        print(f"  packaged   {zip_path.name}")
        packaged += 1

    if not args.no_clean:
        for z in sorted(build_dir.glob("*.zip")):
            m = STALE_ZIP_RE.match(z.name)
            if m and m.group(1) in expected_zips and z.name != expected_zips[m.group(1)]:
                z.unlink()
                print(f"  deleted    {z.name} (old version of {m.group(1)})")

    state_file.write_text(json.dumps(state, indent=2), encoding="utf-8")
    print(f"Done: {packaged} packaged, {skipped} unchanged, "
          f"state in {state_file.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
