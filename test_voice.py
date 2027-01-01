"""Local verification: real XML/data, simulated Wingman/Gremlin/vendor APIs."""
import asyncio
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import time
import types
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET
from zipfile import ZipFile
import build_profiles as b
from test_profiles import GL, GR
from voice_companion import install


def load(path, mods, name):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec)
    with patch.dict("sys.modules",mods):
        spec.loader.exec_module(module)
    return module


class FakeSignal:
    def connect(self, *args): pass
    def emit(self, *args): pass


class FakeManager:
    def __init__(self):
        self.current=types.SimpleNamespace(name="Pilot",is_temporary=False)
    def switch_to(self, mode):
        self.current=mode


def mock_bridge(root):
    mm=FakeManager()
    physical=types.SimpleNamespace(held=False,connected=True)
    qt=types.SimpleNamespace(QObject=object,Signal=lambda *x:FakeSignal(),Slot=lambda *x:lambda f:f,
        Qt=types.SimpleNamespace(ConnectionType=types.SimpleNamespace(QueuedConnection=1)))
    listener=types.SimpleNamespace(gremlin_active=True)
    handler=types.SimpleNamespace(process_callbacks=True)
    shared=types.SimpleNamespace(current_profile=None)
    gremlin=types.SimpleNamespace(event_handler=types.SimpleNamespace(EventListener=lambda:listener,EventHandler=lambda:handler),
        mode_manager=types.SimpleNamespace(ModeManager=lambda:mm, Mode=lambda name,prev:types.SimpleNamespace(name=name,is_temporary=False)),
        shared_state=shared,user_script=types.SimpleNamespace(periodic=lambda _:lambda f:f))
    dill=types.SimpleNamespace(DILL=types.SimpleNamespace(device_exists=lambda _:physical.connected,
        get_device_information_by_guid=lambda _:types.SimpleNamespace(button_count=128),
        get_button=lambda *_:physical.held),GUID=types.SimpleNamespace(from_uuid=lambda x:x))
    with patch.dict(os.environ,{"LOCALAPPDATA":str(root)}):
        mod=load(install.HERE/"gremlin_bridge.py",{"PySide6":types.SimpleNamespace(QtCore=qt),"gremlin":gremlin,"dill":dill},"bridge_test")
    mod.BASE=root
    shared.current_profile=types.SimpleNamespace(fpath=root/install.VOICE_XML,modes=types.SimpleNamespace(mode_names=lambda:mod.MODES))
    mod.ROOT=root/"ipc"
    mod.bridge.config=None
    (root/"bridge-config.json").write_text(json.dumps({"protocol":1,"devices":{GL:[1,16],GR:[1,3]}}))
    return mod,mm,physical,listener


class FakeSkill:
    async def prepare(self): pass
    async def unload(self): pass


def mock_skill(root):
    mod=load(install.HERE/install.NAME/"main.py",{"api.enums":types.SimpleNamespace(SpeechPriority=types.SimpleNamespace(BACKGROUND=2)),
        "skills.skill_base":types.SimpleNamespace(Skill=FakeSkill,tool=lambda **_:lambda f:f,command_action=lambda **_:lambda f:f)},"skill_test")
    mod.ROOT=root/"ipc"
    return mod


class TestInstall(unittest.TestCase):
    def test_profile_and_bindings_unchanged(self):
        gg,sc,*_=b.compile_profiles(GL,GR,b.defaults(),b.reference_catalog())
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            source=root/"BlackReach-Native-Advanced-Gremlin.xml"
            original=b.to_bytes(gg)
            source.write_bytes(original)
            out=install.attach(source)
            self.assertEqual(source.read_bytes(),original)
            new=ET.parse(out).getroot()
            script=new.find("./scripts/script")
            self.assertTrue(Path(script.findtext("./property/value")).is_file())
            new.find("scripts").remove(script)
            new.find("scripts").text=None
            ET.indent(new,space="  ")
            pristine=ET.fromstring(original)
            ET.indent(pristine,space="  ")
            self.assertEqual(ET.tostring(new),ET.tostring(pristine))
            with self.assertRaises(FileExistsError): install.attach(source)
    def test_skill_install_idempotence_and_conflict(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            self.assertIn("installed:",install.install_skill(root))
            self.assertIn("already installed",install.install_skill(root))
            main=root/"custom_skills"/install.NAME/"main.py"
            main.write_text("custom")
            with self.assertRaises(FileExistsError):install.install_skill(root)
            self.assertEqual(main.read_text(),"custom")
    def test_upgrade_recognised_v010(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            target=root/"custom_skills"/install.NAME
            target.mkdir(parents=True)
            old_zip=Path(__file__).parent/"downloads/BlackReach-HOSAS-Voice-Companion-v0.1.0.zip"
            with ZipFile(old_zip) as z:
                for file in install.V010_HASHES:
                    (target/file).write_bytes(z.read(install.NAME+"/"+file))
            self.assertIn("upgraded to 0.2.0",install.install_skill(root))
            backups=list((root/"BlackReach-HOSAS-Backups").iterdir())
            self.assertEqual(len(backups),1)
            self.assertIn(b"version: 0.1.0",(backups[0]/"default_config.yaml").read_bytes())
            self.assertIn(b"version: 0.2.0",(target/"default_config.yaml").read_bytes())
            self.assertIn("already installed",install.install_skill(root))
    def test_optional_bundle_keeps_game_xml(self):
        with tempfile.TemporaryDirectory() as tmp:
            args=types.SimpleNamespace(left_guid=GL,right_guid=GR,hardware=None,catalog=None,accept_reference=True,
                curve="standard",left_slot=1,right_slot=2,out=str(Path(tmp)/"plain"),voice=False)
            b.write_package(args)
            args.out=str(Path(tmp)/"voice");args.voice=True
            result=b.write_package(args)
            for name in ("BlackReach-Native-Advanced-Gremlin.xml","layout_BlackReach_Native_Advanced_v03_Standard_exported.xml"):
                self.assertEqual((Path(tmp)/"plain"/name).read_bytes(),(Path(args.out)/name).read_bytes())
            self.assertIn("Voice-Companion/"+install.VOICE_XML,result["sha256"])


class TestRuntime(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.root=Path(self.temp.name)
        self.bridge,self.mm,self.physical,self.listener=mock_bridge(self.root)
        self.bridge.bridge.tick()
        self.skillmod=mock_skill(self.root)
        self.skill=self.skillmod.BlackReachHosasVoice()
        self.spoken=[]
        async def say(text,**kwargs):
            self.spoken.append(text)
            return True
        self.skill.wingman=types.SimpleNamespace(tts=types.SimpleNamespace(speak=say))
        await self.skill.prepare()
        self.running=True
        async def runtime():
            while self.running:
                self.bridge.bridge.tick()
                await asyncio.sleep(.02)
        self.loop=asyncio.create_task(runtime())
    async def asyncTearDown(self):
        self.running=False
        await self.loop
        await self.skill.unload()
        self.temp.cleanup()
    async def test_switch_default_status_list_and_no_duplicate(self):
        self.assertIn("Pilot",await self.skill.hosas_control("status"))
        self.assertIn("Turret",await self.skill.hosas_control("list"))
        self.assertIn("Mining controls activated",await self.skill.hosas_control("switch","Mining"))
        self.assertEqual(self.mm.current.name,"Mining")
        await asyncio.sleep(.25)
        self.assertNotIn("Mining controls activated.",self.spoken)
        self.assertIn("Default pilot",await self.skill.hosas_control("default"))
        self.assertEqual(self.mm.current.name,"Pilot")
        self.assertIn("not installed",await self.skill.hosas_control("switch","Refuelling"))
    async def test_physical_priority_and_disconnect(self):
        self.mm.current=types.SimpleNamespace(name="Mining Shift",is_temporary=True)
        await asyncio.sleep(.08)
        self.assertIn("Shift",await self.skill.hosas_control("switch","Salvage"))
        self.mm.current=types.SimpleNamespace(name="Mining",is_temporary=False)
        await asyncio.sleep(.08)
        self.physical.held=True
        self.assertIn("Release",await self.skill.hosas_control("switch","Salvage"))
        self.assertEqual(self.mm.current.name,"Mining")
        self.physical.held=False
        self.physical.connected=False
        self.assertIn("Release",await self.skill.hosas_control("switch","Salvage"))
        self.assertEqual(self.mm.current.name,"Mining")
    async def test_physical_announcements_and_toggle(self):
        await asyncio.sleep(.2)
        self.mm.current=types.SimpleNamespace(name="Mining",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertEqual(self.spoken.count("Mining controls activated."),1)
        self.mm.current=types.SimpleNamespace(name="Mining Shift",is_temporary=True)
        await asyncio.sleep(.25)
        self.assertIn("Mining Shift controls activated.",self.spoken)
        self.mm.current=types.SimpleNamespace(name="Mining",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertEqual(self.spoken.count("Mining controls activated."),2)
        await self.skill.hosas_control("announcements_off")
        self.mm.current=types.SimpleNamespace(name="Turret",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertNotIn("Turret controls activated.",self.spoken)
        await self.skill.hosas_control("announcements_on")
        self.mm.current=types.SimpleNamespace(name="Pilot",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertEqual(self.spoken.count("Default pilot controls restored."),2)
    def set_gameplay(self, locomotion, mode, operator=None, life=None, vehicle=None, live=True):
        self.skill.wingman.sc_telemetry=types.SimpleNamespace(
            live=live, state=lambda:{"player":{"locomotion":locomotion,"operator_mode":operator},"vehicle":vehicle},
            situation=lambda:{"mode":mode,"life":life})

    async def test_on_foot_eva_and_resume_current_once(self):
        self.set_gameplay("on_foot","ship")  # tracked verdict can lag behind dismount
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.mm.current=types.SimpleNamespace(name="Mining",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.assertIn("Mining",await self.skill.hosas_control("status"))
        self.assertIn("on foot",await self.skill.hosas_control("gameplay_status"))
        self.set_gameplay("eva","on_foot")
        self.mm.current=types.SimpleNamespace(name="Salvage",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.assertIn("EVA",await self.skill.hosas_control("gameplay_status"))
        self.set_gameplay("seated","on_foot")  # seat still ambiguous
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.set_gameplay("seated","ship","salvage",vehicle={"type":"spaceship"})
        await asyncio.sleep(.4)
        self.assertEqual(self.spoken,["Salvage controls are active."])
        self.assertIn("operator mode is salvage",await self.skill.hosas_control("gameplay_status"))
        self.assertEqual(self.mm.current.name,"Salvage")

    async def test_manual_voice_works_on_foot(self):
        self.set_gameplay("on_foot","on_foot")
        self.assertIn("Mining controls activated",await self.skill.hosas_control("switch","Mining"))
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.assertEqual(self.mm.current.name,"Mining")
        self.assertIn("paused",await self.skill.hosas_control("announcements_on"))

    async def test_explicit_disabled_stays_disabled_on_boarding(self):
        self.set_gameplay("on_foot","on_foot")
        await asyncio.sleep(.2)
        await self.skill.hosas_control("announcements_off")
        self.set_gameplay("seated","turret",vehicle={"type":"spaceship"})
        await asyncio.sleep(.3)
        self.mm.current=types.SimpleNamespace(name="Turret",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.assertIn("turret gameplay",await self.skill.hosas_control("gameplay_status"))

    async def test_telemetry_loss_falls_back_without_replaying(self):
        self.set_gameplay("on_foot","on_foot")
        await asyncio.sleep(.25)
        self.set_gameplay("on_foot","on_foot",live=False)
        await asyncio.sleep(.25)
        self.assertFalse(self.spoken)
        self.mm.current=types.SimpleNamespace(name="Mining",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertEqual(self.spoken,["Mining controls activated."])
        self.assertIn("unavailable",await self.skill.hosas_control("gameplay_status"))
        self.assertIn("Mining",await self.skill.hosas_control("status"))

    async def test_gameplay_queries_independent_of_bridge(self):
        self.set_gameplay("seated","ground_vehicle")
        self.assertIn("ground vehicle",await self.skill.hosas_control("gameplay_status"))
        self.set_gameplay("seated","ship","refuel",vehicle={"type":"spaceship"})
        self.assertIn("refuelling",await self.skill.hosas_control("gameplay_status"))
        self.set_gameplay("seated","ship","mining")  # no ship readouts
        self.assertIn("not confirmed",await self.skill.hosas_control("gameplay_status"))
        self.set_gameplay("unspecified","on_foot")
        self.assertIn("unavailable",await self.skill.hosas_control("gameplay_status"))
        self.set_gameplay("on_foot","on_foot",life="downed")
        self.listener.gremlin_active=False
        (self.bridge.ROOT/"state.json").unlink()
        self.assertIn("incapacitated",await self.skill.hosas_control("gameplay_status"))
        self.assertIn("unavailable",await self.skill.hosas_control("status"))

    async def test_pending_speech_discarded_on_disembark(self):
        self.set_gameplay("seated","ship","flight",vehicle={"type":"spaceship"})
        async def busy(text,**kwargs):return False
        self.skill.wingman.tts.speak=busy
        self.mm.current=types.SimpleNamespace(name="Mining",is_temporary=False)
        await asyncio.sleep(.25)
        self.assertIsNotNone(self.skill.pending)
        self.set_gameplay("on_foot","ship")
        await asyncio.sleep(.25)
        self.assertIsNone(self.skill.pending)
        async def say(text,**kwargs):
            self.spoken.append(text)
            return True
        self.skill.wingman.tts.speak=say
        self.set_gameplay("seated","ground_vehicle")
        await asyncio.sleep(.35)
        self.assertEqual(self.spoken,["Mining controls are active."])

    async def test_stale_state_refuses(self):
        self.listener.gremlin_active=False
        await asyncio.sleep(1.3)
        self.assertIn("unavailable",await self.skill.hosas_control("status"))
        self.assertIn("unavailable",await self.skill.hosas_control("switch","Mining"))
    async def test_stale_revision_and_expiry(self):
        s=self.skillmod.read_state()
        req={"session":s["session"],"revision":s["revision"]-1,"created":time.time()}
        self.assertIn("changed",self.bridge.allowed_switch(s,"Mining",req,time.time(),True))
        req.update(revision=s["revision"],created=time.time()-3)
        self.assertIn("expired",self.bridge.allowed_switch(s,"Mining",req,time.time(),True))
        req.update(created=time.time())
        self.assertIn("base roles",self.bridge.allowed_switch(s,"Mining Shift",req,time.time(),True))


if __name__=="__main__":unittest.main()
