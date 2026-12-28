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
    def test_optional_bundle_keeps_game_xml(self):
        with tempfile.TemporaryDirectory() as tmp:
            args=types.SimpleNamespace(left_guid=GL,right_guid=GR,hardware=None,catalog=None,accept_reference=True,
                curve="standard",left_slot=1,right_slot=2,out=str(Path(tmp)/"plain"),voice=False)
            b.write_package(args)
            args.out=str(Path(tmp)/"voice");args.voice=True
            result=b.write_package(args)
            for name in ("BlackReach-Native-Advanced-Gremlin.xml","layout_BlackReach_Native_Advanced_Standard_exported.xml"):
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
