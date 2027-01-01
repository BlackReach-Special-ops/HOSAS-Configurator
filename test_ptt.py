import unittest,hashlib
import build_profiles as b
import design as d
from test_profiles import GL,GR

class PTT(unittest.TestCase):
    def test_all_modes_and_unchanged_game_xml(self):
        gg,sc,report,_,outputs=b.compile_profiles(GL,GR,b.defaults(),b.reference_catalog())
        self.assertEqual(hashlib.sha256(b.to_bytes(sc)).hexdigest(),"c9cd4039729f528ada3e3f50e2821bd976de98a725ca76ddd68bb72a54548ea0")
        ptt=[r for r in report if r["status"]=="ptt"]
        self.assertEqual(len(ptt),24)
        library={a.get("id"):a for a in gg.findall("./library/action")}
        for mode in b.MODES:
            for side,guid in (("L",GL),("R",GR)):
                inputs=[i for i in gg.findall("./inputs/input") if i.findtext("device-id")==guid and i.findtext("mode")==mode and i.findtext("input-type")=="button" and i.findtext("input-id")=="11"]
                self.assertEqual(len(inputs),1)
                root=library[inputs[0].findtext("./action-configuration/root-action")]
                a=library[root.findtext("./actions/action-id")]
                self.assertEqual(a.get("type"),"map-to-keyboard" if side=="L" else "map-to-vjoy")
                props={p.findtext("name"):p.findtext("value") for p in a.findall("property")}
                self.assertEqual(props["activation-mode"],"both")
                if side=="L":
                    self.assertEqual(a.findtext("./input/property[name='scan-code']/value"),"100")
                    self.assertEqual(a.findtext("./input/property[name='is-extended']/value"),"False")
                else:
                    self.assertEqual(props["vjoy-input-id"],"127")
                    self.assertEqual(props["vjoy-device-id"],"2")
        self.assertNotIn(("R",127),outputs.values())
        self.assertFalse(any(rebind.get("input").endswith("_button127") for rebind in sc.findall(".//rebind")))
