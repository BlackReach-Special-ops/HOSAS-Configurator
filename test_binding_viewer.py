import json
import re
import unittest
import build_profiles as b
import binding_viewer as v

GL="dc541901-9847-47ca-82ef-65ae48b94b19"
GR="dc541902-9847-47ca-82ef-65ae48b94b19"

class TestBindingViewer(unittest.TestCase):
    def test_all_groups_and_actual_profile_data(self):
        hw=b.defaults()
        hw["L"]["buttons"]["a5"],hw["L"]["buttons"]["a4"]=hw["L"]["buttons"]["a4"],hw["L"]["buttons"]["a5"]
        hw["R"]["invert"]["twist"]=True
        _,_,report,missing,_=b.compile_profiles(GL,GR,hw,b.reference_catalog(),slots=(3,4),curve="precision")
        html=v.render(report,missing,True,"precision",(3,4),hw)
        data=json.loads(re.search(r"const initial=(.*?);\n",html).group(1))
        self.assertEqual(data["report"],report)
        self.assertEqual(data["hw"],hw)
        self.assertEqual(data["slots"],[3,4])
        self.assertEqual(data["modes"],list(b.MODES))
        controls=[c for group in data["groups"] for c in group["controls"]]
        self.assertEqual(len(controls),len(set(controls)))
        self.assertEqual(set(controls),set(hw["L"]["buttons"]))
        self.assertTrue(next(x for x in data["axes"] if x["side"]=="R" and x["control"]=="twist")["inverted"])
        self.assertIn("Load existing viewer",html)
        self.assertNotIn("/*__BINDING_DATA__*/",html)
        self.assertEqual(data["missing"],0)

    def test_script_data_is_escaped(self):
        hw=b.defaults()
        report=[dict(mode="Pilot",side="L",control="top",physical=3,label="</script><script>bad()</script>",status="candidate")]
        html=v.render(report,[],False,"standard",(1,2),hw)
        self.assertNotIn("</script><script>bad()",html)
        self.assertEqual(json.loads(re.search(r"const initial=(.*?);\n",html).group(1))["report"],report)
