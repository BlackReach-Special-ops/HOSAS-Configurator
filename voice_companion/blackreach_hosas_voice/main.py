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
                s = read_state()
                if not s:
                    self.last_seen = None
                    self.pending = None
                    continue
                key = (s["session"], s["revision"])
                if key != self.last_seen:
                    self.last_seen = key
                    self.pending = (key, s["mode"]) if s.get("origin") != "voice" else None
                if self.enabled and self.pending:
                    # Do not queue old announcements behind speech; retry only
                    # the newest confirmed state when the voice is available.
                    key, mode = self.pending
                    current = read_state()
                    if current and key == (current["session"], current["revision"]):
                        if await self.wingman.tts.speak(label(mode), priority=SpeechPriority.BACKGROUND):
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

    @tool(description="Query or change the BlackReach HOSAS controller layer, list roles, or toggle announcements. Does not change the Star Citizen ship mode.", summarize=True)
    @command_action(label="BlackReach HOSAS controls", respond="speak")
    async def hosas_control(self, action: Literal["status", "switch", "default", "list", "announcements_on", "announcements_off"], mode: str = "") -> str:
        """Operate BlackReach controller layers only.
        Args:
            action: status, switch, default, list, announcements_on, or announcements_off.
            mode: Base role for switch (Pilot, Navigation, Mining, Salvage, Tractor, Turret).
        """
        if action in ("announcements_on", "announcements_off"):
            self.enabled = action == "announcements_on"
            self.pending = None
            return f"HOSAS automatic announcements {'enabled' if self.enabled else 'disabled'}."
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
