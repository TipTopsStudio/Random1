"""Publish only the tested Windows client. Never include the host's other files."""
from pathlib import Path
import hashlib
import os
import re
import shutil
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def publish(build, desktop):
    config = (ROOT / "addons/t6_runtime/t6.gdextension").read_text(encoding="utf8")
    match = re.search(r'^windows\.release\.x86_64\s*=\s*"res://[^"]+/(t6\.([0-9a-f]{16})\.windows\.template_release\.x86_64\.dll)"', config, re.M)
    if not match:
        raise ValueError("No Windows release DLL configured")
    dll = build / match[1]
    if hashlib.sha256(dll.read_bytes()).hexdigest()[:16] != match[2]:
        raise ValueError("Incorrect release DLL")
    lobby = ROOT / "build/export/lobby.txt"
    if not re.fullmatch(r"wss://[\w.-]+(:\d{1,5})?/?", lobby.read_text(encoding="ascii").strip()):
        raise ValueError("Missing public lobby address")
    files = [build / "CodMashUp.exe", dll, lobby, ROOT / "tools/HOW_TO_PLAY.txt",
             ROOT / "THIRD_PARTY_LICENSES.md", ROOT / "third_party/godot-cpp/LICENSE.md"]
    target = desktop / "CodMashUp-Friends.zip"
    with tempfile.NamedTemporaryFile(dir=desktop, suffix=".tmp", delete=False) as tmp:
        staged = Path(tmp.name)
    try:
        with zipfile.ZipFile(staged, "w", compression=zipfile.ZIP_STORED) as archive:
            for file in files:
                if not file.is_file() or file.stat().st_size == 0:
                    raise ValueError(f"Missing or empty release file: {file}")
                archive.write(file, "godot-cpp-LICENSE.md" if file.name == "LICENSE.md" else file.name)
        with zipfile.ZipFile(staged) as archive:
            if archive.testzip() is not None:
                raise ValueError("Friends ZIP verification failed")
        os.replace(staged, target)
    finally:
        staged.unlink(missing_ok=True)
    print(f"Verified and updated {target}")


def update_server(build, folder):
    """Start Matchmaking Server.bat runs the exe in this folder. A server older than the clients hangs up on them."""
    files = [build / "CodMashUp.exe", *build.glob("t6.*.template_release.x86_64.dll"), ROOT / "tools/Start Matchmaking Server.bat"]
    exe = folder / "CodMashUp.exe"
    for file in files:
        target = folder / file.name
        if file.resolve() == target.resolve() or (target.exists() and target.read_bytes() == file.read_bytes()):
            continue
        staged = folder / (file.name + ".new")
        shutil.copyfile(file, staged)
        if target == exe and exe.exists():
            # Windows lets a running exe be renamed, not replaced. The names are freed once that server has stopped.
            for name in ["CodMashUp.last-release.bak", "CodMashUp.last-release-2.bak"]:
                try:
                    os.replace(exe, folder / name)
                    break
                except PermissionError:
                    continue
        os.replace(staged, target)
    print(f"Updated the server in {folder}. Restart it if it is running.")


if __name__ == "__main__":
    publish(Path(sys.argv[1]), Path(sys.argv[2]))
    update_server(Path(sys.argv[1]), ROOT / "build/export")
