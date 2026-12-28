"""BlackReach user script for WhiteMagic Joystick Gremlin R16.2.

Generated alongside a voice-enabled profile, with a sibling bridge-config.json.
All mode operations run on Gremlin's Qt thread, never its periodic worker.
"""
import json
import logging
import os
from pathlib import Path
import time
import uuid

from PySide6 import QtCore
from dill import DILL, GUID
from gremlin import event_handler, mode_manager, shared_state, user_script

BASE = Path(__file__).resolve().parent
ROOT = Path(os.environ["LOCALAPPDATA"]) / "BlackReach-HOSAS" / "VoiceCompanion"
LOG = logging.getLogger("system")
ROLES = ("Pilot", "Navigation", "Mining", "Salvage", "Tractor", "Turret")
MODES = {m for r in ROLES for m in (r, r + " Shift")}
SESSION = uuid.uuid4().hex
last_error = 0.0


def atomic(path, value):
    tmp = path.with_name("." + path.name + "." + uuid.uuid4().hex)
    try:
        tmp.write_text(json.dumps(value), encoding="utf-8")
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def allowed_switch(state, target, request, now, buttons_clear):
    """Pure validation, independent of Qt and physical input drivers."""
    if target not in ROLES:
        return "Only installed base roles can be selected by voice."
    if request.get("session") != state["session"] or request.get("revision") != state["revision"]:
        return "Controls changed; please ask again."
    age = now - request.get("created", 0)
    if not 0 <= age <= 1.5:
        return "Request expired."
    if state["temporary"] or state["mode"].endswith(" Shift") or not buttons_clear:
        return "Release the HOSAS buttons and Shift modifier before switching."
    return None


class Bridge(QtCore.QObject):
    wake = QtCore.Signal()

    def __init__(self):
        super().__init__()
        self.wake.connect(self.tick, QtCore.Qt.ConnectionType.QueuedConnection)
        self.revision = 0
        self.mode = None
        self.origin = "physical"
        self.last_write = 0
        self.config = None

    def active(self):
        profile = shared_state.current_profile
        return (
            event_handler.EventListener().gremlin_active
            and event_handler.EventHandler().process_callbacks
            and profile is not None and profile.fpath is not None
            and Path(profile.fpath).resolve() == BASE / "BlackReach-Native-Advanced-Voice-Gremlin.xml"
            and set(profile.modes.mode_names()) == MODES
        )

    def buttons_clear(self):
        # Direct hardware read, including the mapped Shift and selectors;
        # fail closed for missing devices, invalid IDs or unreadable inputs.
        for device, buttons in self.config["devices"].items():
            guid = GUID.from_uuid(uuid.UUID(device))
            if not DILL.device_exists(guid):
                return False
            info = DILL.get_device_information_by_guid(guid)
            if any(not 1 <= b <= info.button_count for b in buttons):
                return False
            if any(DILL.get_button(guid, b) for b in buttons):
                return False
        return True

    def observe(self, origin="physical"):
        mode = mode_manager.ModeManager().current
        if mode.name not in MODES:
            return None
        if self.mode != mode.name:
            self.mode = mode.name
            self.origin = origin
            self.revision += 1
        return {"protocol": 1, "session": SESSION, "revision": self.revision,
                "mode": mode.name, "temporary": mode.is_temporary, "origin": self.origin,
                "roles": list(ROLES), "default": "Pilot", "time": time.time()}

    @QtCore.Slot()
    def tick(self):
        global last_error
        try:
            if self is not bridge or not self.active():
                return
            if self.config is None:
                self.config = json.loads((BASE / "bridge-config.json").read_text(encoding="utf-8"))
                if self.config.get("protocol") != 1 or len(self.config.get("devices", {})) != 2:
                    raise ValueError("Invalid generated bridge config")
                (ROOT / "requests").mkdir(parents=True, exist_ok=True)
                (ROOT / "results").mkdir(parents=True, exist_ok=True)
            state = self.observe()
            if state is None:
                return
            previous_write = self.last_write
            if time.monotonic() - previous_write >= 0.4 or getattr(self, "published", None) != self.revision:
                atomic(ROOT / "state.json", state)
                self.last_write = time.monotonic()
                self.published = self.revision
            for path in sorted((ROOT / "requests").glob("*.json"))[:16]:
                self.handle(path)
            # Remove abandoned acknowledgements, not user files.
            for path in list((ROOT / "results").glob("*.json"))[:32]:
                if time.time() - path.stat().st_mtime > 30:
                    path.unlink(missing_ok=True)
        except Exception:
            if time.monotonic() - last_error > 10:
                LOG.exception("BlackReach Voice Companion bridge unavailable; mappings are unchanged")
                last_error = time.monotonic()

    def handle(self, path):
        # Unique UUID filename per request; consume before applying so never replay.
        if len(path.stem) != 32 or any(c not in "0123456789abcdef" for c in path.stem):
            return
        try:
            request = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            path.unlink(missing_ok=True)
            return
        path.unlink(missing_ok=True)
        if not isinstance(request, dict) or request.get("protocol") != 1:
            return
        state = self.observe()
        if not state or not self.active():
            return
        target = request.get("target")
        try:
            reason = allowed_switch(state, target, request, time.time(), self.buttons_clear())
        except Exception:
            reason = "Physical controller state could not be verified."
        if reason is None and target != state["mode"]:
            mm = mode_manager.ModeManager()
            try:
                mm.switch_to(mode_manager.Mode(target, mm.current.name))
            except Exception:
                reason = "Gremlin could not complete the mode change."
            state = self.observe("voice")
        if state is None:
            return
        ok = reason is None and state["mode"] == target
        atomic(ROOT / "state.json", state)
        self.published = state["revision"]
        self.last_write = time.monotonic()
        atomic(ROOT / "results" / path.name, {"protocol": 1, "session": SESSION,
            "ok": ok, "mode": state["mode"], "revision": state["revision"],
            "reason": reason or ("" if ok else "Mode change not confirmed.")})


# The script is imported during profile editing as well as activation. No
# file writes or mode changes occur until the periodic registry is running.
bridge = Bridge()


@user_script.periodic(0.1)
def poll():
    bridge.wake.emit()
