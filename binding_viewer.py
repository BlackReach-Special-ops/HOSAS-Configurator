"""Create the standalone, read-only BlackReach graphical binding reference."""
import json
from pathlib import Path
import design as d

GROUPS = [
    ("a4", "A4", "Outer top hat", ["b1","b2","b3","b4","b5"]),
    ("a3", "A3", "Centre hat", ["a1","a2","a3","a4","a5"]),
    ("a1", "A1", "Ministick — not mapped", []),
    ("a2", "A2", "Red button", ["top"]),
    ("b1", "B1", "Side button", ["side"]),
    ("c1", "C1", "Thumb hat", ["c1","c2","c3","c4","c5"]),
    ("trigger", "Trig", "Main trigger (two stages)", ["trigger","trigger2"]),
    ("rapid", "Rapid", "Rapid trigger", ["aux1","aux2"]),
    ("d1", "D1", "Pinky button", ["shift"]),
    ("f1", "F1", "Base F1", ["base1"]),
    ("f2", "F2", "Base F2", ["base2"]),
    ("f3", "F3", "Base F3", ["base3"]),
    ("sw1", "SW1", "Base switch", ["wheel3","wheel4"]),
    ("en1", "EN1", "Base encoder", ["wheel1","wheel2"]),
    ("axes", "X/Y/Z", "Flight axes", []),
]

def render(report, missing, verified, curve, slots, hw, *, example=False):
    data = {
        "report": report, "modes": [m for role in d.ROLES for m in (role, role+" Shift")],
        "groups": [{"id":i,"label":label,"title":title,"controls":controls} for i,label,title,controls in GROUPS],
        "labels": d.PHYSICAL_LABELS, "hw": hw,
        "axes": [{"side":s,"control":ctl,"physical":hw[s]["axes"][ctl],
                  "inverted":hw[s]["invert"][ctl],"label":", ".join(c.label for c in cmds),
                  "virtual":f"vJoy {1 if s=='L' else 2} {'Z' if ctl=='twist' else ctl.upper()}"}
                 for (s,ctl),cmds in d.AXIS_COMMANDS.items()],
        "missing": len(missing), "verified": verified, "curve": curve, "slots": list(slots),
        "example": example,
    }
    payload = json.dumps(data, ensure_ascii=True, separators=(",",":")).replace("<","\\u003c")
    return (Path(__file__).parent/"binding_viewer.html").read_text(encoding="utf-8").replace("/*__BINDING_DATA__*/",payload,1)
