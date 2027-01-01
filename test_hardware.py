"""Regression coverage for factual VKB IDs and six-axis SC output."""
import unittest
import build_profiles as b
import design as d
from test_profiles import GL,GR
class Hardware(unittest.TestCase):
    def test_factory_map(self):
        self.assertEqual(d.AXES,{"x":1,"y":2,"twist":6})
        self.assertEqual([d.BUTTONS[f"{p}{i}"] for p in "abc" for i in range(1,6)],list(range(6,21)))
        self.assertEqual(d.BUTTONS["shift"],5)
        self.assertEqual(d.BUTTONS["trigger2"],2)
    def test_six_axis_graph_and_game_route(self):
        gg,sc,_,_,_=b.compile_profiles(GL,GR,b.defaults(),b.reference_catalog())
        library={a.get("id"):a for a in gg.findall("library/action")}
        for mode in b.MODES:
            for side,guid in (("L",GL),("R",GR)):
                axes=[i for i in gg.findall("inputs/input") if i.findtext("mode")==mode and i.findtext("device-id")==guid and i.findtext("input-type")=="axis"]
                self.assertEqual({i.findtext("input-id") for i in axes},{"1","2","6"})
                for i in axes:
                    root=library[i.findtext("action-configuration/root-action")]
                    actions=[library[a.text] for a in root.findall("actions/action-id")]
                    remap=next(a for a in actions if a.get("type")=="map-to-vjoy")
                    self.assertEqual(remap.findtext("property[name='vjoy-input-id']/value"),{"1":"1","2":"2","6":"3"}[i.findtext("input-id")])
                    self.assertEqual(remap.findtext("property[name='vjoy-device-id']/value"),"1" if side=="L" else "2")
        bindings={a.get("name"):a.find("rebind").get("input") for a in sc.findall("actionmap[@name='spaceship_movement']/action")}
        self.assertEqual({k:bindings[k] for k in ("v_strafe_lateral","v_strafe_longitudinal","v_strafe_vertical","v_yaw","v_pitch","v_roll")},
            {"v_strafe_lateral":"js1_x","v_strafe_longitudinal":"js1_y","v_strafe_vertical":"js1_z","v_yaw":"js2_x","v_pitch":"js2_y","v_roll":"js2_z"})
        self.assertEqual(d.LAYERS["Pilot"]["R","trigger"].action,"v_weapon_preset_fire_guns0")
        self.assertEqual(d.LAYERS["Pilot"]["R","trigger2"].action,"v_weapon_preset_fire_guns1")
        self.assertEqual(sc.get("profileName"),"BlackReach_Native_Advanced_v03_Standard")
        self.assertFalse(any("kb" in x.get("input","") or "mouse" in x.get("input","") for x in sc.findall(".//rebind")))
