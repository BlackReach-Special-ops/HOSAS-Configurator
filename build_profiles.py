"""BlackReach Native Advanced profile compiler; Python 3.10+, standard library."""
import argparse
import hashlib
import html
import json
import sys
import uuid
import xml.etree.ElementTree as ET
from pathlib import Path
from collections import defaultdict
import design as d

BASE=Path(__file__).resolve().parent
SIDES=("L","R")
MODES=tuple(m for role in d.ROLES for m in (role,role+" Shift"))
AXIS_OUT={"x":(1,"x"),"y":(2,"y"),"twist":(3,"z")}
NS=uuid.UUID("8dbcf8ce-1f0c-4b0c-8ac4-90406a002b55")
def getid(*parts):
    return str(uuid.uuid5(NS,"/".join(map(str,parts))))
def key(cmd): return cmd.group,cmd.action
def add(parent,tag,value=None,**attrs):
    e=ET.SubElement(parent,tag,attrs)
    if value is not None: e.text=str(value)
    return e
def prop(parent,name,typ,val):
    p=add(parent,"property",type=typ)
    add(p,"name",name);add(p,"value",val)
    return p
def props(node,values):
    for name,typ,val in values:prop(node,name,typ,val)
def action(library,ident,typ,label,activation):
    a=add(library,"action",id=ident,type=typ)
    props(a,[("action-label","string",label),("activation-mode","activation-mode",activation)])
    return a

def safe_xml(path):
    data=Path(path).read_bytes()
    if len(data)>20_000_000 or b"<!DOCTYPE" in data.upper() or b"<!ENTITY" in data.upper():
        raise ValueError("Unsafe or oversized XML")
    return ET.fromstring(data)
def read_catalog(path):
    root=safe_xml(path)
    # Only the current native default catalogue is complete. An exported
    # layout or actionmaps.xml is partial and must not be treated as a catalog.
    if root.tag.lower()!="profile" or not root.findall(".//actionmap"):
        raise ValueError("Use a native game defaultProfile.xml (full <profile> catalog), not an exported mapping")
    actions={(m.get("name"),a.get("name")) for m in root.findall(".//actionmap") for a in m.findall("action") if m.get("name") and a.get("name")}
    if len(actions)<200:raise ValueError("Catalog is incomplete; expected at least 200 native actions")
    return actions
def reference_catalog():
    return set(map(tuple,json.loads((BASE/"reference-actions.json").read_text())["actions"]))
def assignment_layers():
    layers={}
    for mode in MODES:
        specific=d.LAYERS[mode]
        overlap=set(specific)&set(d.COMMON)
        if overlap: raise ValueError(f"{mode} overlaps common controls {overlap}")
        if set(d.PTT)&(set(specific)|set(d.COMMON)|set(d.SELECTORS)|{("L","shift")}):raise ValueError("PTT conflicts with existing control")
        layers[mode]={**d.COMMON,**specific}
    return layers
def required_keys():
    return {key(c) for v in assignment_layers().values() for c in v.values()}.union(key(c) for cs in d.AXIS_COMMANDS.values() for c in cs)
def defaults():
    return {s:{"buttons":dict(d.BUTTONS),"axes":dict(d.AXES),"invert":{"x":False,"y":False,"twist":False}} for s in SIDES}
def validate_hardware(config):
    if set(config)!=set(SIDES): raise ValueError("Two hardware maps, L/R, required")
    for s in SIDES:
        h=config[s]
        for kind,expected,limit in [("buttons",d.BUTTONS,128),("axes",d.AXES,8)]:
            actual=h[kind]
            if set(actual)!=set(expected):raise ValueError(f"{s} {kind} names differ")
            if any(type(x)!=int or not 1<=x<=limit for x in actual.values()):raise ValueError(f"{s} invalid {kind} IDs")
            if len(set(actual.values()))!=len(actual):raise ValueError(f"{s} duplicate {kind} IDs")
        if set(h["invert"])!=set(d.AXES) or any(type(x)!=bool for x in h["invert"].values()):
            raise ValueError("Axis inversion map must contain booleans")
def select_commands(catalog):
    layers=assignment_layers()
    supported=required_keys()&catalog
    missing=required_keys()-catalog
    critical={key(c) for rows in layers.values() for c in rows.values() if c.critical}
    critical|={key(c) for cs in d.AXIS_COMMANDS.values() for c in cs if c.critical}
    if missing&critical:raise ValueError("Missing essential native actions: "+str(sorted(missing&critical)))
    # Allocate one stable virtual button per native action. Use the side where
    # it first occurs, independent of patches and physical ID changes.
    outputs={}
    for mode,rows in layers.items():
        for (side,ctl),cmd in rows.items():
            if (side,ctl) in d.SELECTORS or (side,ctl)==("L","shift"):raise ValueError("Selector overlap")
            if key(cmd) not in outputs:outputs[key(cmd)]=(side,0)
    for side in SIDES:
        idx=0
        for action_key in sorted(k for k,v in outputs.items() if v[0]==side):
            idx+=1;outputs[action_key]=(side,idx)
        if idx>127 or (side=="R" and idx>=d.WINGMAN_PTT_BUTTON):raise ValueError(f"Too many output buttons for {side}: reserved PTT output")
    return layers,outputs,supported,missing

def compile_profiles(left_guid,right_guid,hw,catalog,curve="standard",slots=(1,2)):
    validate_hardware(hw)
    guids={s:str(uuid.UUID(g.strip("{}"))) for s,g in zip(SIDES,(left_guid,right_guid))}
    if guids["L"]==guids["R"]:raise ValueError("Left/right GUIDs must differ")
    if len(set(slots))!=2 or any(type(x)!=int or not 1<=x<=8 for x in slots):raise ValueError("Two distinct game joystick slots (1–8) required")
    if curve not in ("standard","precision"):raise ValueError("Invalid curve")
    vjoy={"L":1,"R":2}; scslot=dict(zip(SIDES,slots))
    layers,outputs,supported,missing=select_commands(catalog)
    gg=ET.Element("profile",version="14")
    inp=add(gg,"inputs");settings=add(gg,"settings")
    add(settings,"startup-mode","Pilot");add(settings,"macro-default-delay","0.05")
    for side in SIDES:
        for oid,_ in AXIS_OUT.values():
            init=add(settings,"vjoy-initial-value")
            add(init,"vjoy-id",vjoy[side]); add(init,"axis-id",oid); add(init,"value",0.0)
    add(gg,"logical-device");lib=add(gg,"library");modes=add(gg,"modes")
    for mode in MODES:add(modes,"mode",mode)
    add(gg,"scripts");add(gg,"devices")
    report=[]
    def root_input(mode,side,kind,control,children):
        if not children:return
        physical=hw[side]["buttons" if kind=="button" else "axes"][control]
        ident=getid(mode,side,kind,control,"root")
        node=add(inp,"input");add(node,"device-id",guids[side]);add(node,"input-type",kind)
        add(node,"mode",mode);add(node,"input-id",physical)
        cfg=add(node,"action-configuration");add(cfg,"root-action",ident);add(cfg,"behavior",kind)
        root=action(lib,ident,"root","Root","disallowed")
        children_node=add(root,"actions")
        for child in children:add(children_node,"action-id",child)
    def mapper(ident,side,oid,kind,label):
        a=action(lib,ident,"map-to-vjoy",label,"both")
        props(a,[("vjoy-device-id","int",vjoy[side]),("vjoy-input-id","int",oid),("vjoy-input-type","input_type",kind)])
        if kind=="button":prop(a,"button-inverted","bool","False")
        else:props(a,[("axis-mode","axis_mode","absolute"),("axis-scaling","float",1.0)])
        return ident
    def response(ident,side,ctl):
        a=action(lib,ident,"response-curve","BlackReach "+curve.title()+" curve","disallowed")
        # Piecewise linear monotonic curve with exact endpoints. Negative
        # output is supported by intentionally inverted point values.
        dz=0.025 if curve=="standard" else 0.015
        mid=0.36 if curve=="standard" else 0.24
        sign=-1 if hw[side]["invert"][ctl] else 1
        z=add(a,"deadzone")
        props(z,[("low","float",-1.0),("center-low","float",-dz),("center-high","float",dz),("high","float",1.0)])
        pts=add(a,"control-points")
        for x,y in [(-1,-1),(-.5,-mid),(0,0),(.5,mid),(1,1)]:
            prop(pts,"point","point2d",f"{x},{sign*y}")
        prop(a,"curve-type","string","PiecewiseLinear")
        return ident
    for mode,rows in layers.items():
        for (side,ctl),cmd in rows.items():
            if key(cmd) not in supported:
                report.append({"mode":mode,"side":side,"control":ctl,"physical":hw[side]["buttons"][ctl],"label":cmd.label,"status":"missing"})
                continue
            out,idx=outputs[key(cmd)]
            ident=getid(mode,side,ctl,"map")
            root_input(mode,side,"button",ctl,[mapper(ident,out,idx,"button",cmd.label)])
            report.append({"mode":mode,"side":side,"control":ctl,"physical":hw[side]["buttons"][ctl],"label":cmd.label,"status":"candidate","virtual":f"vJoy {vjoy[out]} button {idx}"})
        # Each layer maps the same dedicated hardware inputs; no game XML
        # routes are added. R16.2's map-to-keyboard action pairs press/release.
        for (side,ctl),(label,dest) in d.PTT.items():
            ident=getid(mode,side,ctl,"ptt")
            if side=="L":
                a=action(lib,ident,"map-to-keyboard",label,"both")
                keynode=add(a,"input")
                props(keynode,[("scan-code","int",0x64),("is-extended","bool","False")])
            else:
                mapper(ident,"R",d.WINGMAN_PTT_BUTTON,"button",label)
            root_input(mode,side,"button",ctl,[ident])
            report.append({"mode":mode,"side":side,"control":ctl,"physical":hw[side]["buttons"][ctl],"label":label,"status":"ptt","virtual":dest+" (hold/release)"})
        for (side,ctl),cmds in d.AXIS_COMMANDS.items():
            vi,_=AXIS_OUT[ctl]
            a=getid(mode,side,ctl,"curve");b=getid(mode,side,ctl,"axis")
            root_input(mode,side,"axis",ctl,[response(a,side,ctl),mapper(b,side,vi,"axis",cmds[0].label)])
        # Persistent mode selection is available in every base mode, never in
        # a temporary Shift mode, so switching cannot strand a temporary mode.
        selectors={} if mode.endswith(" Shift") else {**d.SELECTORS,("L","shift"):mode+" Shift"}
        for (side,ctl),target in selectors.items():
            if target==mode: continue
            ident=getid(mode,side,ctl,"mode")
            a=action(lib,ident,"change-mode","Select "+target,"press")
            prop(a,"change-type","string","Temporary" if ctl=="shift" else "Switch")
            target_node=add(a,"target-mode");prop(target_node,"name","string",target)
            root_input(mode,side,"button",ctl,[ident])
            report.append({"mode":mode,"side":side,"control":ctl,"physical":hw[side]["buttons"][ctl],"label":"Hold "+target if ctl=="shift" else "Select "+target,"status":"mode"})
    name="BlackReach_Native_Advanced_v03_"+curve.title()
    sc=ET.Element("ActionMaps",version="1",optionsVersion="2",rebindVersion="2",profileName=name)
    head=add(sc,"CustomisationUIHeader",label=name,description="Independent experimental joystick-only layout",image="")
    devices=add(head,"devices")
    for slot in slots:add(devices,"joystick",instance=str(slot))
    add(head,"categories");add(sc,"modifiers")
    groups={}
    def bind(cmd,control):
        if key(cmd) not in supported:return
        if cmd.group not in groups:groups[cmd.group]=add(sc,"actionmap",name=cmd.group)
        node=add(groups[cmd.group],"action",name=cmd.action)
        add(node,"rebind",input=control)
    # Single rebind per native command, stable button allocation across roles.
    all_commands={key(c):c for rows in layers.values() for c in rows.values()}
    for k,(side,index) in outputs.items():
        bind(all_commands[k],f"js{scslot[side]}_button{index}")
    for (side,ctl),cmds in d.AXIS_COMMANDS.items():
        for cmd in cmds:
            _,axis=AXIS_OUT[ctl];bind(cmd,f"js{scslot[side]}_{axis}")
    return gg,sc,report,missing,outputs

def to_bytes(tree):
    ET.indent(tree,"  ")
    return ET.tostring(tree,encoding="utf-8",xml_declaration=True)
def viewer(report,missing,verified,curve,slots,hw):
    warning=("Action IDs found in supplied local native catalog. This is not a gameplay test." if verified else "Historical reference only; current LIVE actions are not verified.")
    def h(s):return html.escape(str(s))
    rows=[]
    for mode in MODES:
        rows.append(f'<section><h2>{h(mode)}</h2><table><thead><tr><th>Hand</th><th>Control / ID</th><th>Action</th><th>Output</th></tr></thead><tbody>')
        for r in report:
            if r["mode"]!=mode:continue
            rows.append(f'<tr><td>{h(r["side"])}</td><td>{h(d.PHYSICAL_LABELS.get(r["control"],r["control"]))} / {r["physical"]}</td><td>{h(r["label"])}</td><td>{h(r.get("virtual",r["status"]))}</td></tr>')
        rows.append("</tbody></table></section>")
    axes="".join(f'<li>{side} · {h(ctl)} axis {hw[side]["axes"][ctl]} → {h(", ".join(c.label for c in cmds))}</li>' for (side,ctl),cmds in d.AXIS_COMMANDS.items())
    return """<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>BlackReach Native Advanced — bindings</title><style>body{margin:auto;max-width:1100px;padding:18px;background:#080e16;color:#e4e9ee;font:16px system-ui}h1,h2{color:#d8b477}section{background:#101923;padding:14px;border:1px solid #354b5e;border-radius:8px;margin:12px 0}table{width:100%;border-collapse:collapse}td,th{padding:8px;border-bottom:1px solid #354b5e;text-align:left}th{color:#8ad8e1}input{width:95%;padding:12px;background:#182b3a;border:1px solid #d8b477;color:white}small{color:#d8b477}@media print{body{background:white;color:black}section{background:white}h1,h2,th,small{color:black}}</style><h1>BlackReach Native Advanced</h1>"""+f'<p>{h(warning)} · {h(curve)} curve · SC slots {slots[0]}, {slots[1]}.</p><p>Physical IDs are candidate control assignments, not verified hardware positions. The in-game mode must be selected separately. Release controls before switching layers. Discord PTT: left A3 press sends F13. Wingman AI PTT: right D1 pinky sends vJoy 2 button 127. Physical Rz axis 6 is mapped to virtual Z; the physical Z slider is not a flight axis. Set the PTT in each app once; existing command keybinds remain unchanged.</p><input id="q" placeholder="Search action, layer or control" aria-label="Search binding viewer"><h2>Fixed axes</h2><ul>{axes}</ul><p>Unavailable action IDs: {len(missing)}</p>'+''.join(rows)+"""<script>const q=document.querySelector('#q');q.addEventListener('input',()=>{const t=q.value.toLowerCase();for(const s of document.querySelectorAll('section')){let n=0;for(const r of s.querySelectorAll('tbody tr')){const found=(s.querySelector('h2').textContent+' '+r.textContent).toLowerCase().includes(t);r.hidden=!found;n+=found;}s.hidden=!n;}});</script></html>"""

def write_package(args):
    hw=defaults() if not args.hardware else json.loads(Path(args.hardware).read_text(encoding="utf-8-sig"))
    if args.catalog:cat=read_catalog(args.catalog);verified=True
    elif args.accept_reference:cat=reference_catalog();verified=False
    else:raise ValueError("Specify --catalog native defaultProfile.xml or explicitly --accept-reference (development preview)")
    # All candidates are staged in a new output directory, not installed over an existing layout.
    dest=Path(args.out).expanduser().resolve()
    if dest.exists():raise ValueError("Output already exists. Choose a new folder; no files were changed.")
    gg,sc,report,missing,outputs=compile_profiles(args.left_guid,args.right_guid,hw,cat,args.curve,(args.left_slot,args.right_slot))
    data={"BlackReach-Native-Advanced-Gremlin.xml":to_bytes(gg),f"layout_BlackReach_Native_Advanced_v03_{args.curve.title()}_exported.xml":to_bytes(sc),
          "Binding-Viewer.html":viewer(report,missing,verified,args.curve,(args.left_slot,args.right_slot),hw).encode(),
          "Hardware-map.json":json.dumps(hw,indent=2).encode()}
    report_data={"version":d.VERSION,"local_catalog_checked":verified,"source":str(args.catalog) if verified else "Historical interface reference",
                 "available_actions":len(required_keys()-missing),"missing_actions":sorted(missing),"virtual_buttons":{side:max(max((i for s,i in outputs.values() if s==side),default=0),d.WINGMAN_PTT_BUTTON if side=="R" else 0) for side in SIDES},
                 "caution":"Experimental; real Gremlin, hardware, game import and gameplay not validated.",
                 "sha256":{name:hashlib.sha256(value).hexdigest() for name,value in data.items()}}
    if getattr(args,"voice",False):
        from voice_companion.install import voice_files
        voice=voice_files(data["BlackReach-Native-Advanced-Gremlin.xml"],dest/"Voice-Companion")
        for name,value in voice.items():
            data["Voice-Companion/"+name]=value
            report_data["sha256"]["Voice-Companion/"+name]=hashlib.sha256(value).hexdigest()
        report_data["voice_companion"]="Optional separate Gremlin profile; Wingman AI skill installation is separate."
    data["Verification.json"]=json.dumps(report_data,indent=2).encode()
    dest.mkdir(parents=True)
    for name,value in data.items():
        (dest/name).parent.mkdir(parents=True,exist_ok=True)
        (dest/name).write_bytes(value)
    print(f"Generated {len(data)} files in {dest}\nCommands available: {report_data['available_actions']}; omitted: {len(missing)}. No game settings changed.")
    print("Required vJoy buttons by device:",report_data["virtual_buttons"])
    return report_data
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--left-guid",required=True);p.add_argument("--right-guid",required=True)
    p.add_argument("--catalog",type=Path);p.add_argument("--accept-reference",action="store_true")
    p.add_argument("--hardware",type=Path);p.add_argument("--out",required=True)
    p.add_argument("--curve",choices=["standard","precision"],default="standard")
    p.add_argument("--left-slot",type=int,default=1);p.add_argument("--right-slot",type=int,default=2)
    p.add_argument("--voice",action="store_true",help="Generate an additional voice-enabled Gremlin profile")
    args=p.parse_args()
    try:write_package(args)
    except (ValueError,OSError,KeyError,ET.ParseError) as e:
        print(f"Stopped: {e}",file=sys.stderr);return 1
    return 0
if __name__=="__main__":sys.exit(main())
