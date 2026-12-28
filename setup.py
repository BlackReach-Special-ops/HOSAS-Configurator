"""Windows first-run compiler UI. Never touches drivers or active game settings."""
import datetime
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import tkinter as tk
from tkinter import ttk, filedialog, messagebox
import build_profiles as b
from voice_companion.install import wingman_root, install_skill, VOICE_XML

def probe():
    if os.name!="nt":return []
    # Compile our existing read-only DirectInput GUID enumerator into a
    # temporary console executable. No driver installation or elevation.
    with tempfile.TemporaryDirectory(prefix="blackreach-device-") as tmp:
        exe=Path(tmp)/"Probe.exe"
        env=os.environ.copy()
        env["BR_PROBE_SOURCE"]=str(b.BASE/"DeviceProbe.cs")
        env["BR_PROBE_EXE"]=str(exe)
        subprocess.run(["powershell.exe","-NoProfile","-NonInteractive","-Command",
            "Add-Type -Path $env:BR_PROBE_SOURCE -OutputAssembly $env:BR_PROBE_EXE -OutputType ConsoleApplication -ErrorAction Stop"],
            check=True,env=env,capture_output=True,timeout=45)
        output=subprocess.run([str(exe)],capture_output=True,text=True,encoding="utf-8",errors="replace",check=True,timeout=10).stdout
        rows=[]
        for line in output.splitlines():
            parts=line.split("\t")
            if len(parts)==3:
                rows.append((parts[0],parts[1],parts[2]))
        return rows

def run():
    root=tk.Tk();root.title("BlackReach Native Advanced — experimental profile setup")
    root.geometry("825x640");root.minsize(650,570)
    frame=ttk.Frame(root,padding=18);frame.pack(fill="both",expand=True);frame.columnconfigure(1,weight=1)
    ttk.Label(frame,text="BlackReach Native Advanced",font=("Segoe UI",18,"bold")).grid(row=0,column=0,columnspan=3,sticky="w")
    ttk.Label(frame,text="Original 12-layer dual-VKB controller profile generator. No active game settings or drivers are changed.",wraplength=730).grid(row=1,column=0,columnspan=3,sticky="w",pady=(0,12))
    values={key:tk.StringVar() for key in ("L","R","catalog","hardware","out","curve","lslot","rslot")}
    values["curve"].set("standard");values["lslot"].set("1");values["rslot"].set("2")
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
                matches=[x for x in items if any(t in x.lower() for t in terms)]
                if len(matches)==1:values[hand].set(matches[0])
            status.set(f"Detected {len(items)} VKB devices. Verify which is left and right; names vary by firmware.")
        except (OSError,subprocess.SubprocessError) as e:status.set("Device auto-detection failed. Enter GUIDs from Joystick Gremlin manually.")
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
    row(10,"SC left vJoy slot","lslot");row(11,"SC right vJoy slot","rslot")
    ttk.Label(frame,textvariable=status,wraplength=730).grid(row=12,column=0,columnspan=3,sticky="w",pady=10)
    accept=tk.BooleanVar(value=False)
    ttk.Checkbutton(frame,text="I understand that hardware positions, Gremlin activation and LIVE gameplay are not validated.",variable=accept).grid(row=13,column=0,columnspan=3,sticky="w")
    wingman=wingman_root()
    voice=tk.BooleanVar(value=wingman is not None)
    ttk.Checkbutton(frame,text="Include Wingman AI Voice Companion (optional, adds a separate Gremlin profile)",variable=voice).grid(row=14,column=0,columnspan=3,sticky="w")
    ttk.Label(frame,text="Wingman AI detected; skill will be copied automatically." if wingman else "Wingman AI not detected; voice profile can still be generated for later installation.").grid(row=15,column=0,columnspan=3,sticky="w")
    def build():
        if not accept.get():
            messagebox.showwarning("Experimental preview","Confirm the testing limitation.");return
        try:
            args=SimpleNamespace(left_guid=discovered.get(values["L"].get(),values["L"].get()),
               right_guid=discovered.get(values["R"].get(),values["R"].get()),catalog=values["catalog"].get() or None,
               accept_reference=historical.get(),hardware=values["hardware"].get() or None,
               out=values["out"].get(),curve=values["curve"].get(),left_slot=int(values["lslot"].get()),right_slot=int(values["rslot"].get()),voice=voice.get())
            if not args.out.strip():raise ValueError("Choose a new output directory")
            r=b.write_package(args)
            status.set(f"Generated {r['available_actions']} candidate native actions; {len(r['missing_actions'])} omitted. See Verification.json.")
            voice_status=""
            if args.voice:
                voice_status="\n\nLoad the Voice-Companion/"+VOICE_XML+" instead of the regular Gremlin XML."
                if wingman:
                    try:voice_status+="\n"+install_skill(wingman)
                    except OSError as e:voice_status+="\nSkill installation stopped: "+str(e)
                else:voice_status+="\nInstall the skill later using voice_companion/Install-Voice.cmd --skill-only."
            messagebox.showinfo("Profiles generated","Read README.md before manually loading the Gremlin profile and importing the joystick-only SC XML. Do not run another remapper alongside it."+voice_status)
            if os.name=="nt":os.startfile(str(Path(args.out).resolve()))
        except Exception as e:messagebox.showerror("Stopped without completing setup",str(e))
    ttk.Button(frame,text="Generate profiles",command=build).grid(row=16,column=1,sticky="w",pady=8,padx=8)
    root.after(200,refresh)
    root.mainloop()
if __name__=="__main__":run()
