"""Install the optional voice skill and attach a separate Gremlin profile.

No modification of active game mappings, drivers or existing source profile.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile
import uuid
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
NAME = "blackreach_hosas_voice"
VOICE_XML = "BlackReach-Native-Advanced-Voice-Gremlin.xml"
ROLES = ("Pilot", "Navigation", "Mining", "Salvage", "Tractor", "Turret")
MODES = {m for r in ROLES for m in (r, r + " Shift")}
# Exact immutable files from the published 0.1.0 GitHub package.
V010_HASHES = {
    "main.py": "0387759f26e6c9d40c81afd7f3825b049a07a57a244b83d7c34254d64179be21",
    "default_config.yaml": "41d9fe875bf751effb8f16c7d704e9e1e0a2f80079c44a2d78b1d1f9cad74504",
    "logo.png": "87257d3d8c1c633f4c00607ca3c89a020a93564a1fc66fa439ba6aab1c9218bc",
}


def wingman_root():
    appdata = os.environ.get("APPDATA")
    if not appdata:
        return None
    root = Path(appdata) / "ShipBit" / "WingmanAI"
    return root if root.is_dir() else None


def install_skill(root):
    """Upgrade only known unmodified 0.1.0 files with a separate backup."""
    target = root / "custom_skills" / NAME
    target.parent.mkdir(parents=True, exist_ok=True)
    source = HERE / NAME
    files = ("main.py", "default_config.yaml", "logo.png")
    upgrading = False
    if target.exists():
        if target.is_dir() and all((target / f).is_file() and
                (target / f).read_bytes() == (source / f).read_bytes() for f in files):
            return "Wingman AI skill already installed."
        if (target.is_dir() and not target.is_symlink()
                and {p.name for p in target.iterdir()} <= set(files) | {"__pycache__"}
                and all((target / f).is_file() and not (target / f).is_symlink()
                        and hashlib.sha256((target / f).read_bytes()).hexdigest() == V010_HASHES[f]
                        for f in files)):
            upgrading = True
        else:
            raise FileExistsError("A different or customised BlackReach voice skill exists. Back it up and remove its folder before installing this version.")
    with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
        stage = Path(tmp) / NAME
        stage.mkdir()
        for name in files:
            shutil.copyfile(source / name, stage / name)
        if upgrading:
            backup = root / "BlackReach-HOSAS-Backups" / (NAME + "-0.1.0-" + uuid.uuid4().hex)
            backup.parent.mkdir(parents=True, exist_ok=True)
            target.rename(backup)
            try:
                stage.rename(target)
            except OSError:
                if not target.exists():
                    backup.rename(target)
                raise
            return f"Wingman AI skill upgraded to 0.2.0; previous files backed up at {backup}. Restart Wingman AI."
        stage.rename(target)
    return f"Wingman AI skill installed: {target}. Restart Wingman AI and enable it on your Star Citizen Wingman."


def voice_files(xml_bytes, final_dir):
    """Attach only a script to a separate copy of a Native Advanced profile."""
    if len(xml_bytes) > 20_000_000 or b"<!DOCTYPE" in xml_bytes.upper() or b"<!ENTITY" in xml_bytes.upper():
        raise ValueError("Unsafe or oversized XML")
    root = ET.fromstring(xml_bytes)
    if root.tag != "profile" or root.get("version") != "14":
        raise ValueError("Expected a Gremlin R16.2 profile v14")
    if {m.text for m in root.findall("./modes/mode")} != MODES:
        raise ValueError("Expected the original BlackReach twelve Native Advanced layers")
    if root.findtext("./settings/startup-mode") != "Pilot":
        raise ValueError("Expected Pilot startup mode")
    scripts = root.find("scripts")
    if scripts is None or len(scripts):
        raise ValueError("Source profile must be the unmodified Native Advanced profile without scripts")
    devices = {}
    for item in root.findall("./inputs/input"):
        if item.findtext("input-type") == "button":
            device = str(uuid.UUID(item.findtext("device-id")))
            button = int(item.findtext("input-id"))
            if not 1 <= button <= 128:
                raise ValueError("Invalid button ID")
            devices.setdefault(device, set()).add(button)
    if len(devices) != 2 or not all(devices.values()):
        raise ValueError("Expected two mapped physical joysticks")
    script = ET.SubElement(scripts, "script", id=str(uuid.uuid5(uuid.NAMESPACE_URL, "BlackReach/HOSAS/voice/v1")))
    for name, typ, val in (("path", "path", str((final_dir / "gremlin_bridge.py").resolve())),
                           ("name", "string", "BlackReach HOSAS Voice Companion")):
        p = ET.SubElement(script, "property", type=typ)
        ET.SubElement(p, "name").text = name
        ET.SubElement(p, "value").text = val
    ET.indent(root, space="  ")
    return {VOICE_XML: ET.tostring(root, encoding="utf-8", xml_declaration=True),
            "gremlin_bridge.py": (HERE / "gremlin_bridge.py").read_bytes(),
            "bridge-config.json": json.dumps({"protocol": 1, "devices": {k: sorted(v) for k, v in devices.items()}}, indent=2).encode()}


def attach(source):
    source = Path(source).resolve()
    if source.name != "BlackReach-Native-Advanced-Gremlin.xml":
        raise ValueError("Select the original generated BlackReach-Native-Advanced-Gremlin.xml")
    dest = source.parent / "Voice-Companion"
    if dest.exists():
        raise FileExistsError("Voice-Companion already exists; existing files were not changed.")
    data = voice_files(source.read_bytes(), dest)
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        stage = Path(tmp) / dest.name
        stage.mkdir()
        for name, value in data.items():
            (stage / name).write_bytes(value)
        stage.rename(dest)
    return dest / VOICE_XML


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--profile", type=Path, help="Existing generated Native Advanced Gremlin XML")
    p.add_argument("--skill-only", action="store_true", help="Install only the Wingman AI skill")
    args = p.parse_args()
    if os.name != "nt":
        p.error("Run on Windows")
    root = wingman_root()
    if root is None:
        p.error("Wingman AI user data folder was not detected. Start Wingman AI once and retry.")
    if not args.skill_only and args.profile is None:
        import tkinter as tk
        from tkinter import filedialog
        top = tk.Tk()
        top.withdraw()
        try:
            selected = filedialog.askopenfilename(title="Select the original generated BlackReach Gremlin profile", filetypes=[("Gremlin XML", "*.xml")])
        finally:
            top.destroy()
        if not selected:
            return 1
        args.profile = Path(selected)
    try:
        print(install_skill(root))
        if not args.skill_only:
            profile = attach(args.profile)
            print(f"Voice profile created: {profile}")
            print("Close the current Gremlin profile, load the new voice profile and activate it. Do not run both.")
    except (OSError, ValueError, ET.ParseError) as exc:
        print(f"Stopped: {exc}. Existing profile and game mappings were not changed.")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
