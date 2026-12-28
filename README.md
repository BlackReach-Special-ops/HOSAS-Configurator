# BlackReach HOSAS Native Advanced — v0.1.0 Preview

**Experimental community development source, not a hardware-tested release.** A separate original BlackReach control design for dual VKB Gladiator NXT EVO Premium (left Omni Throttle, right straight). No Subliminal or BuzzKiller control files are included, downloaded, transformed or required by this edition. New assignments are based on the functional game interface, gameplay ergonomics and our own design decisions; this is not a formally independent clean-room legal certification. Existing BlackReach legacy editions are not affected.

## What it provides

- Twelve Gremlin layers: Pilot, Navigation, Mining, Salvage, Tractor and Turret, each with a momentary Shift layer. Six flight axes, brake, boost, speed/acceleration limiter, coupled/decoupled and landing gear are accessible consistently.
- Pilot: target selection and cycling, pins, weapon presets, missiles via deliberate Shift auxiliary button, countermeasures, shield orientation and power allocation.
- Navigation: scans, ping, contacts, master modes, quantum drive, ATC, VTOL, docking, cameras and ship options.
- Mining: laser toggle, fracture/extraction toggle, incremental laser power, scanning and three consumable slots.
- Salvage: individual/focused head firing toggles, fracture/disintegrate, head focus, scraper modifiers, beam spacing and per-head nudging.
- Tractor: vehicle and handheld distance, rotation/reset and detach where native actions are available. **Vehicle tractor activation is not assigned** because a current stable dedicated action was not confirmed; use the game’s normal control for the selected tool. Turret: aim, fire candidate, gyro/ESP, recenter, limiter and remote turret switching.
- Standard and Precision piecewise-linear axis curves. Each is a starting point, not a measured performance improvement. Physical axes and inversion are editable.
- Shapes both the Gremlin XML and the Star Citizen joystick-only layout from one source of truth, with 156 candidate native action identifiers, a searchable offline viewer, a hardware-map file and SHA-256 verification records. The compiler does not overwrite existing output folders or change active actionmaps, other mappings or driver configuration.
- Mode selection is **manual**, not telemetry driven. Gremlin modes do not switch the game's mining/salvage/NAV/SCM mode. Release inputs before switching layers; select the appropriate game mode separately.

## Optional Wingman AI Voice Companion — 0.2.0 experimental

The installer can generate a separate voice-enabled Gremlin profile and automatically copy the Wingman AI skill when its current-user installation is detected. Physical role/Shift transitions are announced; voice can query, list, switch base roles, return to Pilot and toggle announcements. Optional Wingman AI telemetry pauses announcements on foot/EVA and resumes them on confirmed seating; gameplay context is queryable independently. No automatic layer changes. The original bindings and SC XML remain unchanged. Enable the skill on one Star Citizen Wingman after restarting Wingman AI. See [Voice Companion installation, commands and hardware test](voice_companion/README.md). No dedicated refuelling layer exists in the current profile. [Download standalone Voice Companion 0.2.0](downloads/BlackReach-HOSAS-Voice-Companion-v0.2.0.zip); existing 0.1.0 users can run its Update-Voice.cmd.

## Requirements

Windows 10/11 x64 target; Python 3.10+ with Tkinter (official Python installer), Joystick Gremlin **R16.2** (profile format v14), vJoy **2.1.9.1** or a compatible verified pair of virtual devices: ID 1 (left) and 2 (right), X/Y/Z enabled, at least 64 and 84 buttons respectively. Configure distinct device capabilities, e.g. 128 and 127 buttons. This source preview intentionally does **not** install or alter vJoy/HidHide/Gremlin, request admin rights, hide hardware or overwrite earlier BlackReach installs. Existing working compatible dependencies may be reused. If you need dependency setup, follow original vendor documentation; do not run remappers together or use the legacy profile installer just to obtain this independent profile.

## Generate profiles

1. Download/extract this source package and run Setup.cmd. Connect both VKBs and close Star Citizen, JoyToKey and other remappers. DeviceProbe lists connected VKBs through read-only DirectInput enumeration; verify which detected GUID is left/right. You can also enter the GUIDs manually from Gremlin.
2. The provisional hardware map groups candidate DirectInput button IDs into three four-way clusters and two selector banks, with left shift ID 16, base selectors IDs 27–29 and physical X/Y/twist axis IDs 1–3. **These numbers are not verified on physical hardware**; VKB firmware/virtual button settings differ. Use Gremlin Input Viewer or VKB tools to confirm their actual IDs (especially shift, selectors, trigger and twist); copy/edit Hardware-map.example.json if different and select it in Setup. Do not use if controls are ambiguous. This is a one-time first-run verification, not a full gameplay test. No firmware changes needed.
3. If available, select the local game's full native defaultProfile.xml (the XML containing all native actionmaps). Do not pass an exported custom layout or active actionmaps.xml: those may be incomplete. The compiler stops if essential actions are missing and reports/omits unavailable optional actions. If the installed game does not expose a complete catalog, explicitly choose the historical reference option. That builds a **candidate** only; it does not establish compatibility with current LIVE.
4. Choose curve and actual SC joystick slots. Click **Generate profiles** to create a new local output folder. Review Verification.json and open Binding-Viewer.html. Check commands in the game’s UI before relying on them. The two virtual controllers are not automatically assigned SC joystick numbers.
5. Manual activation: with Gremlin closed, load BlackReach-Native-Advanced-Gremlin.xml in Gremlin R16.2. Ensure vJoy devices are configured as outputs. If HidHide is used, do not change a working configuration until the verified Gremlin executable is allowlisted and the device identities are clear. Never hide unrelated controllers, and don't run an older remapper/profile simultaneously. Check axes and buttons in Gremlin/vJoy before enabling the profile.
6. Back up your current exported mappings and active actionmaps. Copy only the generated layout_BlackReach_Native_Advanced_Standard_exported.xml (or Precision) into the selected installation's USER/Client/0/Controls/Mappings folder. Use the game’s Control Profiles import UI; select only the actual vJoy slots and confirm direction/axis movement. We intentionally do not modify keyboard, mouse or active actionmaps; existing joystick layouts may contain conflicting binds and should be checked. The game must accept the profile and action identifiers.
7. Try in a practice environment, not a live high-risk mission. Always keep a known-working export. Stop Gremlin and revert to that export/driver configuration if needed. To remove this candidate simply stop/close its Gremlin profile and remove its separately named generated XML after backing up. No driver uninstall required.

### Script-based generation

Supply two actual local DirectInput UUIDs, native action catalog (recommended), or explicitly choose historical reference. Paths below are placeholders, not real devices.

```cmd
py -3 build_profiles.py --left-guid LEFT-GUID --right-guid RIGHT-GUID --catalog C:\path\to\defaultProfile.xml --out C:\new\BlackReach-Preview
```

Optional: --voice to generate the separate Voice Companion profile; --hardware path/to/map.json, --curve precision, --left-slot 3 --right-slot 4; --accept-reference instead of --catalog if deliberately testing historical IDs. Update the output folder for each run.

## Validation and limitations

Local Python test suite: **11 tests passed**. Validates source identifier coverage against the bundled historical reference, unique Gremlin input/action IDs, XML graph links, 6-axis invariants in all 12 layers, output consistency, role/shift isolation, alternative device slots, hardware map validation, deterministic generation, missing-action handling and no-overwrite safeguards. The supplied identifier reference is from a historical game-interface catalog and may not match every current LIVE build. Python source compiles; Windows GUI, C# device enumerator integration, actual Gremlin loader/activation, physical button positions, virtual inputs, SC import, LIVE gameplay and VR have not been exercised in this environment. Do not call this a validated plug-and-play installer. The layout is deliberately made available to the community for testing and feedback.

```sh
python -m unittest -v test_profiles.py
```

### Credits and technical references

BlackReach Special Ops developed the assignment layout, mode architecture, compiler, setup UI, viewer and tests. This release uses documented third-party interfaces, not their binaries. Credit and rights remain with their respective owners.
- [Joystick Gremlin R16.2](https://github.com/WhiteMagic/JoystickGremlin/tree/Release_16.2) — public profile v14 serialization, vJoy mapping, curve and mode action contracts. [Vendor setup docs](https://whitemagic.github.io/JoystickGremlin/introduction/installation.html).
- [vJoy](https://github.com/jshafer817/vJoy/releases/tag/v2.1.9.1) and [HidHide](https://github.com/nefarius/HidHide) — external optional system components; use original distribution and terms.
- [CIG export/import instructions](https://support.robertsspaceindustries.com/hc/en-us/articles/360000183328-Create-export-and-import-custom-profiles) — native XML workflow. Star Citizen is not affiliated with this project.
- [Historical game-interface identifier reference](https://github.com/ltmajor42/StarCitizen_Streamdeck_Plugin/blob/83f383ab797d0662bdc8a2e2aebaadb342373e67/defaultProfile.xml) — only individual functional actionmap/action identifiers are retained in the candidate allowlist; original key mappings and other document content are not bundled.
- [Hardware button reference](https://forum.gameware.at/forum/wcf/index.php?attachment%2F1833-vkb-gladiator-nxt-evo-pro-config-sheet-pdf%2F=) — candidate button clusters; actual firmware numbering is not verified. The default numbers must be checked on the local device.
- DeviceProbe.cs is reused from BlackReach's own HOSAS project, not a community binding profile.

Independent, unofficial community preview. No claim of endorsement, commercial support or verified compatibility.
