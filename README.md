# BlackReach HOSAS Configurator

Independent Star Citizen dual-VKB control setup and reference tool from BlackReach Special Operations. **Public alpha 0.4** — target Star Citizen Alpha 5.0v2; Windows and live controller validation pending.

Works independently of Local Operations, Wingman AI and telemetry. Right: VKB Gladiator NXT EVO SCG Premium; left: EVO Omni Throttle Premium. No firmware changes, game hooks, vJoy, HidHide or Gremlin. JoyToKey is optional for direct flight controls but required for the retained modifier and mouse emulation functions.

## Quick start
1. Download this repository via **Code → Download ZIP**, and extract the whole archive on Windows.
2. From [BuzZzKiller's original Dropbox](https://www.dropbox.com/sh/kwro3n1lizqaiz3/AAC_h699jLih6zz40ImwQI4Sa?dl=0), download and extract **SC Alpha 5.0v2 / Dual VKB Gladiator NXT**. The pinned XML and two CFG files must be in the same folder. We do not redistribute these upstream files.
3. Close Star Citizen. Run **Setup.cmd**. Select that extracted source folder when prompted. Setup verifies SHA-256, builds both local BlackReach XML profiles, finds your LIVE folder and JoyToKey (or offers its official download), copies named mappings, and creates a shortcut.
4. Choose automatic active-profile merge only if you want setup to apply it directly; existing file is backed up. Alternatively, import **BlackReach_HOSAS_50v2_TEST** through the in-game control profiles menu. Preserve keyboard/mouse and assign right/left explicitly. The experimental MFD profile is optional.
5. Open **Binding-Viewer.html** to see controls by function or physical stick, direct controls, modifier combinations, JoyToKey emulation and exact action identifiers. It reads the locally generated configuration; you can also import your actual XML / CFG without installing anything. Nothing is uploaded.
6. Test all six axes and their directions in a safe Arena Commander session; check JoyToKey order independently of game order; verify modifier release and role-specific functions. Do not test ejection in a ship you want to keep.

To generate without installing, run in PowerShell:
```powershell
.\Prepare-Profiles.ps1 -UpstreamFolder 'C:\Path\To\Dual VKB Gladiator NXT'
```

## What is different?
The original BlackReach patch adds explicit flight/turret axes, ship and handheld tractor range, mining module and laser functions, salvage tool activation, and clears the joystick self-destruct binding. Four shifted MFD controls are experimental. The generated profiles retain upstream source mappings and JoyToKey translations except for the documented patch. See `changes.json`. Some action IDs are drawn from 4.10 and require live 5.0 verification. Viewer labels are inferred from device mapping and need confirmation on hardware.

## Rollback
Close Star Citizen and run `Restore-ActiveProfile.cmd` to restore its active file if automatic merge was used. Existing keyboard, mouse, other-device bindings and unrelated joystick actions are preserved during merge; review the overlap report. Alternatively reimport your prior exported profile. Delete only BlackReach-named profiles/shortcuts if desired, and switch JoyToKey back to your prior profile. Other tools and configs remain untouched. Existing old-name project installations are not silently migrated.

## Provenance & limitations
- [BuzZzKiller](https://www.dropbox.com/sh/kwro3n1lizqaiz3/AAC_h699jLih6zz40ImwQI4Sa?dl=0) — original 5.0v2 profile and CFG source.
- [Subliminal curated VKB profiles](https://github.com/Subs-Curated-Bindings/VKB-Dual-GladiatorNXT) — comparison and candidate action IDs.
- [Veanturverse](https://veanturverse.com/tools/keybindings.html) — complementary native XML viewer.
- [RSI peripheral setup](https://support.robertsspaceindustries.com/hc/en-us/articles/360000134267-Set-up-keybindings-for-your-peripherals), [profile import](https://support.robertsspaceindustries.com/hc/en-us/articles/360000183328-Create-export-and-import-custom-profiles).
- [JoyToKey](https://joytokey.net/en/download) — third-party shareware, downloaded from the official site if needed; vendor terms apply.
- Direct active-profile merge uses community-documented file format, not an official RSI import API. `Test-ActiveMerge.ps1` is an offline Windows fixture test.
- Not a CIG or VKB product. This is an experimental community project for discussion and development. Original upstream profiles, third-party binaries and game assets are not included or relicensed here.
- The project source is provided for review and further development. No warranty; live hardware and Windows testing remain necessary.
