#!/usr/bin/env python3
"""Fresh checkout import + package smoke check. Does not publish a release."""
from __future__ import annotations

import argparse
import os
import pathlib
import subprocess
import sys


def run(cmd: list[str], log: pathlib.Path, *, cold_import: bool = False, env: dict[str, str] | None = None) -> None:
    print("Preflight:", " ".join(cmd), flush=True)
    with log.open("w", encoding="utf-8") as output:
        try:
            proc = subprocess.run(cmd, stdout=output, stderr=subprocess.STDOUT,
                                  text=True, timeout=300, env=env)
        except subprocess.TimeoutExpired as exc:
            raise SystemExit(f"Preflight timed out: {log}") from exc
    text = log.read_text(encoding="utf-8", errors="replace")
    # Godot may return zero despite skipped resource/script errors.
    errors = [line for line in text.splitlines() if
              "SCRIPT ERROR:" in line or "Parse Error:" in line or
              line.lstrip().startswith("ERROR:")]
    # The editor's Dummy renderer reports a known exit-only temporary
    # texture RID. Preserve the log, but don't treat that as a missing
    # resource or runtime parse error. All other errors remain fatal.
    if "--import" in cmd or "--export-pack" in cmd:
        errors = [line for line in errors if not (
            "RID allocations" in line and "RendererDummy" in line
            and "leaked at exit" in line)]

    # Initial Godot class scanning may report missing imported resources
    # before the importer has actually populated a cold checkout. A
    # second independent editor invocation must be clean; don't ignore
    # errors during verification or packaging.
    if proc.returncode or (errors and not cold_import):
        print("\n".join(errors[-20:]), file=sys.stderr)
        raise SystemExit(f"Preflight failed (exit {proc.returncode}): {log}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Path to Godot 4.8 editor binary")
    parser.add_argument("--project", type=pathlib.Path, default=pathlib.Path(__file__).resolve().parents[1])
    parser.add_argument("--output", required=True, type=pathlib.Path, help="Separate diagnostic output directory")
    parser.add_argument("--pack-only", action="store_true", help="Skip runtime smoke checks")
    args = parser.parse_args()
    project = args.project.resolve()
    output = args.output.resolve()
    if project == output or project in output.parents:
        parser.error("Choose an output directory outside the project.")
    output.mkdir(parents=True, exist_ok=True)
    # Separate HOME/XDG directories keep the diagnostic from loading or
    # editing an ordinary Linux player's Documents profile. Windows uses
    # system known folders: never run the game automatically there.
    env = os.environ.copy()
    if sys.platform.startswith("linux"):
        profile = output / "isolated-profile"
        for key, subdir in {"HOME": "home", "XDG_DATA_HOME": "data",
                            "XDG_CONFIG_HOME": "config", "XDG_CACHE_HOME": "cache"}.items():
            folder = profile / subdir
            folder.mkdir(parents=True, exist_ok=True)
            env[key] = str(folder)
        (profile / "home" / "Documents").mkdir(exist_ok=True)
    common = [args.godot, "--headless", "--path", str(project)]
    run(common + ["--import"], output / "import-cold.log", cold_import=True, env=env)
    run(common + ["--import"], output / "import-verified.log", env=env)
    pack = output / "BlackLotus-diagnostic.pck"
    run(common + ["--export-pack", "Windows Desktop", str(pack)], output / "pack.log", env=env)
    if not pack.is_file() or pack.stat().st_size == 0:
        raise SystemExit("No exported data pack was produced.")
    if args.pack_only or not sys.platform.startswith("linux"):
        print(f"PASS: imported project and diagnostic PCK ({pack.stat().st_size} bytes)")
        print("Runtime smoke omitted to preserve the ordinary profile.")
        return
    # Run the packed data from a directory *without* the source project.
    # Host editor executable is not the Windows export template.
    run([args.godot, "--headless", "--path", str(output), "--main-pack", str(pack),
         "--quit-after", "120"], output / "smoke.log", env=env)
    run([args.godot, "--headless", "--path", str(output), "--main-pack", str(pack),
         "--fixed-fps", "60", "--quit-after", "600",
         "res://world/missions/mission_world.tscn"], output / "mission.log", env=env)
    print(f"PASS: imported project, packed menu and mission started ({pack.stat().st_size} bytes)")
    print("Native Windows export/graphics driver still requires a Windows run.")


if __name__ == "__main__":
    main()
