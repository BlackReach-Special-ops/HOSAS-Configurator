"""Wingman AI 3.3.4 skill; local IPC only, no extra dependencies."""
import asyncio
import json
import os
from pathlib import Path
import time
from typing import Literal
import uuid

from api.enums import SpeechPriority
from skills.skill_base import Skill, tool, command_action

ROOT = Path(os.environ.get("LOCALAPPDATA", str(Path.home()))) / "BlackReach-HOSAS" / "VoiceCompanion"
ROLES = ("Pilot", "Navigation", "Mining", "Salvage", "Tractor", "Turret")
MODES = {m for r in ROLES for m in (r, r + " Shift")}
QUIET_CONTEXTS = {"on_foot", "eva", "dead", "downed"}
SEATED_CONTEXTS = {"ship", "turret", "ground_vehicle"}
OPERATOR_LABELS = {
    "flight": "flight", "combat": "combat", "turret": "turret",
    "missile": "missile", "scanning": "scanning", "mining": "mining",
    "quantum_navigation": "quantum navigation", "refuel": "refuelling",
    "salvage": "salvage",
}


def gameplay_context(wingman):
    """Read only the public Wingman AI 3.3.4 telemetry facade.

    The situation tracker debounces transitions; require explicit current
    locomotion before suppressing announcements or reporting a vehicle context.
    Missing telemetry, unsupported fields and ambiguous seats stay unknown.
    """
    try:
        telemetry = wingman.sc_telemetry
        if not telemetry.live:
            return "unknown", None
        state = telemetry.state()
        situation = telemetry.situation()
        if not isinstance(state, dict) or not isinstance(situation, dict):
            return "unknown", None
        player = state.get("player")
        if not isinstance(player, dict):
            return "unknown", None
        life = situation.get("life")
        if life in ("dead", "downed"):
            return life, None
        locomotion = player.get("locomotion")
        if locomotion in ("on_foot", "eva"):
            return locomotion, None
        if locomotion != "seated":
            return "unknown", None
        mode = situation.get("mode")
        if mode not in SEATED_CONTEXTS:
            return "seated_unknown", None
        vehicle = state.get("vehicle")
        # A retained ship verdict can outlive the ship readouts during egress.
        # Ground rovers can legitimately have no vehicle readouts.
        if mode == "ship" and not vehicle:
            return "seated_unknown", None
        if mode == "ship" and isinstance(vehicle, dict) and vehicle.get("type") in ("ground", "gravlev", "boat"):
            return "seated_unknown", None
        if mode == "ground_vehicle" and isinstance(vehicle, dict) and vehicle.get("type") == "spaceship":
            return "seated_unknown", None
        operator = OPERATOR_LABELS.get(player.get("operator_mode")) if mode == "ship" else None
        return mode, operator
    except Exception:
        # Telemetry is an optional convenience, never a control dependency.
        return "unknown", None


def gameplay_report(wingman):
    context, operator = gameplay_context(wingman)
    descriptions = {
        "on_foot": "Star Citizen reports you are on foot.",
        "eva": "Star Citizen reports you are in EVA.",
        "dead": "Star Citizen reports your character is dead.",
        "downed": "Star Citizen reports your character is incapacitated.",
        "ship": "Star Citizen reports you are seated in a ship.",
        "turret": "Star Citizen reports turret gameplay.",
        "ground_vehicle": "Star Citizen reports ground vehicle gameplay.",
        "seated_unknown": "Star Citizen reports you are seated, but the vehicle or station is not confirmed.",
        "unknown": "Live Star Citizen gameplay context is unavailable or unclear.",
    }
    result = descriptions[context]
    if operator:
        result += f" The ship operator mode is {operator}."
    return result


def read_state():
    try:
        s = json.loads((ROOT / "state.json").read_text(encoding="utf-8"))
        if (s["protocol"] != 1 or not 0 <= time.time() - s["time"] <= 1.2
                or s["mode"] not in MODES or tuple(s["roles"]) != ROLES
                or s["default"] != "Pilot" or not isinstance(s["revision"], int)
                or not isinstance(s["session"], str)):
            return None
        return s
    except (OSError, ValueError, KeyError, TypeError):
        return None


def atomic(path, data):
    tmp = path.with_name("." + path.name + "." + uuid.uuid4().hex)
    try:
        tmp.write_text(json.dumps(data), encoding="utf-8")
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def label(mode):
    return "Default pilot controls restored." if mode == "Pilot" else f"{mode} controls activated."


def normalize(mode):
    mode = mode.strip().casefold()
    aliases = {"default": "Pilot", "flight": "Pilot", "flight controls": "Pilot",
               "nav": "Navigation", "tractor beam": "Tractor"}
    return aliases.get(mode) or next((r for r in ROLES if r.casefold() == mode), None)


class BlackReachHosasVoice(Skill):
    async def prepare(self):
        await super().prepare()
        self.enabled = True
        self.last_seen = None
        self.pending = None
        self.resume_on_seat = False
        self.lock = asyncio.Lock()
        self.monitor = asyncio.create_task(self.watch())

    async def unload(self):
        if getattr(self, "monitor", None):
            self.monitor.cancel()
            try:
                await self.monitor
            except asyncio.CancelledError:
                pass
        await super().unload()

    async def watch(self):
        while True:
            await asyncio.sleep(0.15)
            try:
                context, _ = gameplay_context(self.wingman)
                s = read_state()
                if context in QUIET_CONTEXTS:
                    # Consume current revisions while quiet: never replay the
                    # on-foot history when a seat becomes active.
                    self.resume_on_seat = True
                    self.last_seen = (s["session"], s["revision"]) if s else None
                    self.pending = None
                    continue
                if not s:
                    self.last_seen = None
                    self.pending = None
                    continue
                key = (s["session"], s["revision"])
                if key != self.last_seen:
                    self.last_seen = key
                    self.pending = (key, s["mode"], False) if s.get("origin") != "voice" else None
                if context in SEATED_CONTEXTS and self.resume_on_seat:
                    self.resume_on_seat = False
                    # Report the current actual layer once, even if unchanged
                    # while away from the seat; this is not a mode switch.
                    self.pending = (key, s["mode"], True) if self.enabled else None
                if self.enabled and self.pending:
                    # Recheck both sources immediately before speech. Do not
                    # queue old announcements when the pilot dismounts.
                    key, mode, resumed = self.pending
                    current = read_state()
                    current_context, _ = gameplay_context(self.wingman)
                    if current_context in QUIET_CONTEXTS:
                        self.resume_on_seat = True
                        self.pending = None
                        continue
                    if resumed and current_context not in SEATED_CONTEXTS:
                        # A seating announcement requires confirmed seating.
                        self.resume_on_seat = True
                        self.pending = None
                        continue
                    if current and key == (current["session"], current["revision"]):
                        text = f"{mode} controls are active." if resumed else label(mode)
                        if await self.wingman.tts.speak(text, priority=SpeechPriority.BACKGROUND):
                            self.pending = None
                    else:
                        self.pending = None
                elif not self.enabled:
                    self.pending = None
            except asyncio.CancelledError:
                raise
            except Exception:
                self.pending = None
                await asyncio.sleep(1)

    async def switch(self, target):
        async with self.lock:
            s = read_state()
            if not s:
                return "HOSAS mode is unavailable. Activate the BlackReach Voice Gremlin profile."
            if s["temporary"] or s["mode"].endswith(" Shift"):
                return "Release the physical Shift modifier before switching."
            if s["mode"] == target:
                return f"{target} controls are already active."
            ident = uuid.uuid4().hex + ".json"
            request = ROOT / "requests" / ident
            response = ROOT / "results" / ident
            try:
                atomic(request, {"protocol": 1, "session": s["session"],
                    "revision": s["revision"], "target": target, "created": time.time()})
                expires = time.monotonic() + 2
                while time.monotonic() < expires:
                    await asyncio.sleep(0.05)
                    if not response.is_file():
                        continue
                    ack = json.loads(response.read_text(encoding="utf-8"))
                    current = read_state()
                    if (ack.get("protocol") != 1 or ack.get("session") != s["session"]
                            or not current or current["session"] != s["session"]):
                        return "HOSAS session changed; switch not confirmed."
                    if not ack.get("ok"):
                        return ack.get("reason") or "Mode change not confirmed."
                    if current["mode"] != target or current["revision"] != ack["revision"]:
                        return f"Physical controls changed; {current['mode']} controls are now active."
                    return label(target)
                return "No confirmation from Gremlin. Ask what HOSAS mode is active before proceeding."
            except (OSError, ValueError, KeyError):
                return "HOSAS bridge unavailable; mode change not confirmed."
            finally:
                for p in (request, response):
                    try:
                        p.unlink(missing_ok=True)
                    except OSError:
                        pass

    @tool(description="Query or change the BlackReach HOSAS controller layer, list roles, toggle announcements, or query live Star Citizen gameplay context. Does not change the Star Citizen ship mode.", summarize=True)
    @command_action(label="BlackReach HOSAS controls", respond="speak")
    async def hosas_control(self, action: Literal["status", "switch", "default", "list", "announcements_on", "announcements_off", "gameplay_status"], mode: str = "") -> str:
        """Operate controller layers or read live gameplay context.
        Args:
            action: status, switch, default, list, announcements_on, announcements_off, or gameplay_status.
            mode: Base role for switch (Pilot, Navigation, Mining, Salvage, Tractor, Turret).
        """
        if action == "gameplay_status":
            return gameplay_report(self.wingman)
        if action in ("announcements_on", "announcements_off"):
            self.enabled = action == "announcements_on"
            self.pending = None
            message = f"HOSAS automatic announcements {'enabled' if self.enabled else 'disabled'}."
            if self.enabled and gameplay_context(self.wingman)[0] in QUIET_CONTEXTS:
                message += " They remain paused until you leave the current on-foot or incapacitated context."
            return message
        s = read_state()
        if not s:
            return "HOSAS mode is unavailable. Activate the BlackReach Voice Gremlin profile."
        if action == "status":
            return f"{s['mode']} controls are active."
        if action == "list":
            return "Available controller roles: " + ", ".join(s["roles"]) + ". Physical Shift layers are hold-only."
        if action == "default":
            return await self.switch("Pilot")
        if action == "switch":
            target = normalize(mode)
            if target is None:
                return "That controller role is not installed. Available roles: " + ", ".join(s["roles"]) + "."
            return await self.switch(target)
        return "Unknown HOSAS command."
