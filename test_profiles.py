import unittest, tempfile, json, collections
from pathlib import Path
from types import SimpleNamespace
import xml.etree.ElementTree as ET
import build_profiles as b
import design as d
GL="dc541901-9847-47ca-82ef-65ae48b94b19"
GR="dc541902-9847-47ca-82ef-65ae48b94b19"
def compile(**kw):
    return b.compile_profiles(GL,GR,kw.pop("hw",b.defaults()),kw.pop("catalog",b.reference_catalog()),**kw)
class TestCompiler(unittest.TestCase):
    def test_reference(self):
        self.assertEqual(b.required_keys(),b.reference_catalog())
        self.assertEqual(len(b.required_keys()),156)
    def test_graph(self):
        gg,sc,report,missing,out=compile()
        self.assertEqual(gg.get("version"),"14")
        actions=gg.findall("./library/action")
        ids={x.get("id"):x for x in actions}
        self.assertEqual(len(ids),len(actions))
        rootids={e.text for e in gg.findall("./inputs/input/action-configuration/root-action")}
        self.assertTrue(all(ids[i].get("type")=="root" for i in rootids))
        for n in actions:
            for child in n.findall(".//action-id"):self.assertIn(child.text,ids)
        seen=set()
        for i in gg.findall("./inputs/input"):
            k=tuple(i.findtext(t) for t in ("device-id","input-type","mode","input-id"))
            self.assertNotIn(k,seen);seen.add(k)
        self.assertEqual(set(b.MODES),{m.text for m in gg.findall("./modes/mode")})
        self.assertFalse(missing)
    def test_routes_exact(self):
        gg,sc,report,missing,out=compile()
        sc_binds={(m.get("name"),a.get("name")):a.find("rebind").get("input") for m in sc.findall("actionmap") for a in m.findall("action")}
        self.assertEqual(set(sc_binds),b.required_keys())
        for key,(side,index) in out.items():
            self.assertEqual(sc_binds[key],f"js{1 if side=='L' else 2}_button{index}")
        self.assertEqual(len(set(sc_binds[k] for k in out)),len(out))
        self.assertNotIn("kb1_",b.to_bytes(sc).decode())
        self.assertNotIn("mouse1_",b.to_bytes(sc).decode())
    def test_six_axes_every_mode(self):
        gg,*_=compile()
        inputs=gg.findall("./inputs/input")
        for mode in b.MODES:
            self.assertEqual(sum(i.findtext("mode")==mode and i.findtext("input-type")=="axis" for i in inputs),6)
    def test_selector_isolation(self):
        gg,*_=compile()
        roots={i.get("id"):i for i in gg.findall("library/action")}
        for i in gg.findall("inputs/input"):
            if not i.findtext("mode").endswith(" Shift"):continue
            for c in roots[i.findtext("action-configuration/root-action")].findall("actions/action-id"):
                self.assertNotEqual(roots[c.text].get("type"),"change-mode")
        for a in gg.findall("library/action[@type='change-mode']"):
            target=a.find("target-mode/property/value").text
            self.assertIn(target,b.MODES)
    def test_critical_preserved_and_optional_omitted(self):
        with self.assertRaises(ValueError):compile(catalog=b.reference_catalog()-{(d.M,"v_pitch")})
        gg,sc,report,missing,out=compile(catalog=b.reference_catalog()-{(d.MI,"v_mining_use_consumable3")})
        self.assertIn((d.MI,"v_mining_use_consumable3"),missing)
        self.assertFalse(any(x.get("name")=="v_mining_use_consumable3" for x in sc.findall(".//action")))
        self.assertTrue(any(r["status"]=="missing" for r in report))
    def test_curves_and_alternate_slots(self):
        g,s,*_=compile(curve="precision",slots=(3,4))
        self.assertTrue(all(i.get("input").startswith(("js3_","js4_")) for i in s.findall(".//rebind")))
        self.assertIn("0.24",b.to_bytes(g).decode())
        self.assertNotIn("0.36",b.to_bytes(g).decode())
        self.assertGreater(len(g.findall("library/action[@type='response-curve']")),0)
        with self.assertRaises(ValueError):compile(slots=(2,2))
    def test_remap_and_duplicate_rejection(self):
        cfg=b.defaults();cfg["L"]["axes"]["twist"]=6
        cfg["R"]["buttons"]["a1"],cfg["R"]["buttons"]["a2"]=cfg["R"]["buttons"]["a2"],cfg["R"]["buttons"]["a1"]
        compile(hw=cfg)
        cfg["R"]["buttons"]["a1"]=cfg["R"]["buttons"]["a2"]
        with self.assertRaises(ValueError):compile(hw=cfg)
        with self.assertRaises(ValueError):b.compile_profiles(GL,GL,b.defaults(),b.reference_catalog())
    def test_deterministic(self):
        a=compile();c=compile()
        self.assertEqual(b.to_bytes(a[0]),b.to_bytes(c[0]))
        self.assertEqual(b.to_bytes(a[1]),b.to_bytes(c[1]))
    def test_file_outputs_no_overwrite(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"out"
            args=SimpleNamespace(left_guid=GL,right_guid=GR,catalog=None,accept_reference=True,hardware=None,out=p,curve="standard",left_slot=1,right_slot=2)
            r=b.write_package(args)
            self.assertFalse(r["local_catalog_checked"])
            self.assertEqual(len(list(p.iterdir())),5)
            self.assertTrue((p/"Binding-Viewer.html").is_file())
            with self.assertRaises(ValueError):b.write_package(args)
    def test_catalog_validation(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"native.xml"
            p.write_text("<ActionMaps/>")
            with self.assertRaises(ValueError):b.read_catalog(p)
            p.write_text("<!DOCTYPE profile><profile/>")
            with self.assertRaises(ValueError):b.read_catalog(p)
            native=ET.Element("profile");m=ET.SubElement(native,"actionmap",name="sample")
            for i in range(250):ET.SubElement(m,"action",name=f"a{i}")
            p.write_bytes(ET.tostring(native))
            self.assertEqual(len(b.read_catalog(p)),250)
if __name__=="__main__":unittest.main(verbosity=2)
