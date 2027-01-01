"""Windows native profile setup UI; delegates approved deployment to Setup-Native.ps1."""
import datetime
import json
import sys
import os
from pathlib import Path
import subprocess
from types import SimpleNamespace
import tkinter as tk
from tkinter import ttk, filedialog, messagebox
import build_profiles as b
from voice_companion.install import wingman_root, install_skill, VOICE_XML, NAME

def probe():
    # The elevated dependency stage records an inventory, including a
    # temporary probe allowlist if a prior HidHide configuration is active.
    path=Path(os.environ.get("LOCALAPPDATA",""))/"BlackReach-HOSAS"/"Native-Advanced"/"inventory.json"
    rows=json.loads(path.read_text(encoding="utf-8-sig"))
    return [(r["guid"],r["product"],r["instance"]) for r in rows]

def candidate_live():
    if os.name!="nt":return ""
    for letter in "CDEFGHIJKLMNOPQRSTUVWXYZ":
        for rel in (r"Program Files\Roberts Space Industries\StarCitizen\LIVE",r"Roberts Space Industries\StarCitizen\LIVE",r"Games\StarCitizen\LIVE",r"StarCitizen\LIVE"):
            p=Path(letter+":\\")/rel
            if (p/"Bin64"/"StarCitizen.exe").is_file():return str(p)
    return ""

def run():
    root=tk.Tk();root.title("BlackReach Native Advanced v0.3 — VKB setup")
    root.geometry("900x790");root.minsize(750,700)
    result=1
    frame=ttk.Frame(root,padding=18);frame.pack(fill="both",expand=True);frame.columnconfigure(1,weight=1)
    ttk.Label(frame,text="BlackReach Native Advanced",font=("Segoe UI",18,"bold")).grid(row=0,column=0,columnspan=3,sticky="w")
    ttk.Label(frame,text="Original 12-layer VKB layout. Dependencies verified first; deploy only the named game export, not active keyboard/mouse or Wingman keybinds.",wraplength=730).grid(row=1,column=0,columnspan=3,sticky="w",pady=(0,12))
    values={key:tk.StringVar() for key in ("L","R","catalog","hardware","out","curve","lslot","rslot","live")}
    values["live"].set(candidate_live());values["curve"].set("standard");values["lslot"].set("1");values["rslot"].set("2")
    stamp=datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    values["out"].set(str(Path.home()/"BlackReach-Native-Advanced"/stamp))
    discovered={}
    def row(n,label,k,browse=None):
        ttk.Label(frame,text=label).grid(row=n,column=0,sticky="w",pady=4)
        w=ttk.Combobox(frame,textvariable=values[k]) if k in ("L","R","curve") else ttk.Entry(frame,textvariable=values[k])
        w.grid(row=n,column=1,sticky="ew",pady=4,padx=8)
        if browse:ttk.Button(frame,text="Browse",command=browse).grid(row=n,column=2)
        return w
    left=row(2,"Left device / GUID","L")
    right=row(3,"Right device / GUID","R")
    status=tk.StringVar(value="Connect both VKBs. Choose detected devices or enter DirectInput GUIDs.")
    def refresh():
        try:
            found=probe()
            discovered.clear()
            for guid,prod,inst in found:
                if "vkb" in (prod+" "+inst).lower() or "gladiator" in (prod+" "+inst).lower():
                    discovered[f"{prod} | {inst} | {guid}"]=guid
            items=list(discovered)
            left["values"]=right["values"]=items
            for hand,terms in (("L",("left"," l ","-l","omni")),("R",("right"," r ","-r"))):
                matches=[x for x in items if any(t in x.lower() for t in terms) or (hand=="L" and " evo ot l" in x.lower()) or (hand=="L" and " evo l" in x.lower()) or (hand=="R" and " evo r" in x.lower())]
                if len(matches)==1:values[hand].set(matches[0])
            status.set(f"Detected {len(items)} VKB devices. Verify which is left and right; names vary by firmware.")
        except (OSError,ValueError,KeyError) as e:status.set("No verified inventory. Close and rerun Setup.cmd with both VKBs connected.")
    ttk.Button(frame,text="Detect VKBs",command=refresh).grid(row=4,column=1,sticky="w",padx=8)
    def file(k,types):
        s=filedialog.askopenfilename(filetypes=types)
        if s:values[k].set(s)
    row(5,"Native defaultProfile.xml","catalog",lambda:file("catalog",[("XML","*.xml")]))
    historical=tk.BooleanVar(value=False)
    ttk.Checkbutton(frame,text="Use historical action IDs if no local catalog (experimental preview)",variable=historical).grid(row=6,column=1,columnspan=2,sticky="w",padx=8)
    row(7,"Optional hardware-map JSON","hardware",lambda:file("hardware",[("JSON","*.json")]))
    def output():
        folder=filedialog.askdirectory()
        if folder:values["out"].set(str(Path(folder)/("BlackReach-"+stamp)))
    row(8,"New output folder","out",output)
    curve=row(9,"Response curve","curve");curve["values"]=("standard","precision");curve["state"]="readonly"
    row(10,"SC left joystick slot","lslot");row(11,"SC right joystick slot","rslot")
    row(12,"Star Citizen LIVE folder","live",lambda:values["live"].set(filedialog.askdirectory() or values["live"].get()))
    ttk.Label(frame,textvariable=status,wraplength=810).grid(row=13,column=0,columnspan=3,sticky="w",pady=10)
    accept=tk.BooleanVar(value=False)
    ttk.Checkbutton(frame,text="I understand that hardware positions, Gremlin activation and LIVE gameplay are not validated.",variable=accept).grid(row=14,column=0,columnspan=3,sticky="w")
    wingman=wingman_root()
    voice=tk.BooleanVar(value=False)
    ttk.Checkbutton(frame,text="Include Wingman AI Voice Companion (optional, adds a separate Gremlin profile)",variable=voice).grid(row=15,column=0,columnspan=3,sticky="w")
    ttk.Label(frame,text="Wingman AI detected; existing skills and keyboard command mappings will not be modified." if wingman else "Wingman AI not detected; voice profile can still be generated for later installation.").grid(row=16,column=0,columnspan=3,sticky="w")
    ttk.Label(frame,text="Dedicated PTT: left A3 centre press / F13 (Discord); right D1 pinky / vJoy 2 button 127 (Wingman). X/Y/Rz physical axes 1/2/6.",wraplength=810).grid(row=17,column=0,columnspan=3,sticky="w",pady=8)
    def build():
        nonlocal result
        if not accept.get():
            messagebox.showwarning("Experimental preview","Confirm the testing limitation. Verify both physical twist axes are Rz (axis 6); never use the throttle slider for rotation.");return
        try:
            args=SimpleNamespace(left_guid=discovered.get(values["L"].get(),values["L"].get()),
               right_guid=discovered.get(values["R"].get(),values["R"].get()),catalog=values["catalog"].get() or None,
               accept_reference=historical.get(),hardware=values["hardware"].get() or None,
               out=values["out"].get(),curve=values["curve"].get(),left_slot=int(values["lslot"].get()),right_slot=int(values["rslot"].get()),voice=voice.get())
            if not args.out.strip():raise ValueError("Choose a new output directory")
            if not args.catalog and not args.accept_reference:
                if not messagebox.askyesno("Game action catalog","No native defaultProfile.xml selected. Use the bundled historical action catalog for this preview? LIVE compatibility must be checked in game."):
                    return
                historical.set(True);args.accept_reference=True
            live=Path(values["live"].get())
            if not (live/"Bin64"/"StarCitizen.exe").is_file():raise ValueError("Select the actual Star Citizen LIVE folder")
            r=b.write_package(args)
            status.set(f"Generated {r['available_actions']} candidate native actions; {len(r['missing_actions'])} omitted. See Verification.json.")
            voice_status=""
            if args.voice:
                voice_status="\n\nLoad the Voice-Companion/"+VOICE_XML+" instead of the regular Gremlin XML."
                if wingman:
                    try:
                        if (wingman/"custom_skills"/NAME).exists():
                            voice_status+="\nExisting HOSAS voice skill preserved (no upgrade or overwrite)."
                        else:
                            voice_status+="\n"+install_skill(wingman)
                    except OSError as e:voice_status+="\nSkill installation stopped: "+str(e)
                else:voice_status+="\nInstall the skill later using voice_companion/Install-Voice.cmd --skill-only."
            profile="Voice-Companion/"+VOICE_XML if args.voice else "BlackReach-Native-Advanced-Gremlin.xml"
            if not messagebox.askyesno("Deploy generated profile","Profiles generated. Deploy the new v03 joystick export, review obsolete exported game profiles, configure HidHide only for the two verified VKBs and launch Gremlin? Existing Wingman keybinds will not be modified. A Windows restart may be required."+voice_status):
                messagebox.showinfo("Generated only","No deployment was performed. Files saved in "+args.out)
                os.startfile(str(Path(args.out).resolve()))
                return
            root.withdraw()
            p=subprocess.run(["powershell.exe","-NoProfile","-ExecutionPolicy","Bypass","-File",str(b.BASE/"Setup-Native.ps1"),
                "-Mode","Deploy","-Package",str(Path(args.out).resolve()),"-Live",str(live.resolve()),"-Profile",profile,
                "-LeftGuid",args.left_guid,"-RightGuid",args.right_guid])
            result=p.returncode
            if result==3010:messagebox.showwarning("Restart required","Restart Windows and rerun Setup.cmd. Deployment is not complete.")
            elif result==10:messagebox.showinfo("Deployment files verified","Gremlin launched; confirm activation, check all six axes centred in joy.cpl, test each movement, then import the new v03 profile into only the two SC joystick slots. Bind Discord to F13 and Wingman AI PTT to vJoy 2 button 127. Existing command mappings were not touched.")
            else:messagebox.showerror("Deployment stopped","Read the latest log in %LOCALAPPDATA%\\BlackReach-HOSAS\\Native-Advanced. No success reported.")
            root.destroy()
        except Exception as e:
            root.deiconify()
            messagebox.showerror("Stopped without completing setup",str(e))
    ttk.Button(frame,text="Generate and deploy",command=build).grid(row=18,column=1,sticky="w",pady=8,padx=8)
    root.after(200,refresh)
    root.mainloop()
    return result
if __name__=="__main__":sys.exit(run())
