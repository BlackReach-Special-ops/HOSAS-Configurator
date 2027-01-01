# BlackReach HOSAS Native Advanced — v0.2.0 Preview

**Experimental community development source, not a hardware-tested release.** A separate original BlackReach control design for dual VKB Gladiator NXT EVO Premium (left Omni Throttle, right straight). No Subliminal or BuzzKiller control files are included, downloaded, transformed or required by this edition. New assignments are based on the functional game interface, gameplay ergonomics and our own design decisions; this is not a formally independent clean-room legal certification. Existing BlackReach legacy editions are not affected.

## What it provides

- Twelve Gremlin layers: Pilot, Navigation, Mining, Salvage, Tractor and Turret, each with a momentary Shift layer. Six flight axes, brake, boost, speed/acceleration limiter, coupled/decoupled and landing gear are accessible consistently.
- Pilot: target selection and cycling, pins, weapon presets, missiles via deliberate Shift auxiliary button, countermeasures, shield orientation and power allocation.
- Navigation: scans, ping, contacts, master modes, quantum drive, ATC, VTOL, docking, cameras and ship options.
- Mining: laser toggle, fracture/extraction toggle, incremental laser power, scanning and three consumable slots.
- Salvage: individual/focused head firing toggles, fracture/disintegrate, head focus, scraper modifiers, beam spacing and per-head nudging.
- Tractor: vehicle and handheld distance, rotation/reset and detach where native actions are available. **Vehicle tractor activation is not assigned** because a current stable dedicated action was not confirmed; use the game’s normal control for the selected tool. Turret: aim, fire candidate, gyro/ESP, recenter, limiter and remote turret switching.
- Standard and Precision piecewise-linear axis curves. Each is a starting point, not a measured performance improvement. Physical axes and inversion are editable.
- Shapes both the Gremlin XML and the Star Citizen joystick-only layout from one source of truth, with 156 candidate native action identifiers, a searchable offline viewer, a hardware-map file and SHA-256 verification records. The compiler does not overwrite existing output folders or change active actionmaps, other mappings or driver configuration; the new setup separately handles approved drivers and named export deployment.
- Mode selection is **manual**, not telemetry driven. Gremlin modes do not switch the game's mining/salvage/NAV/SCM mode. Release inputs before switching layers; select the appropriate game mode separately.

## Optional Wingman AI Voice Companion — 0.2.0 experimental

The installer can optionally generate a separate voice-enabled Gremlin profile and copy its skill only if no existing HOSAS voice skill is present. Existing voice skills and command settings are preserved. Physical role/Shift transitions are announced; voice can query, list, switch base roles, return to Pilot and toggle announcements. Optional Wingman AI telemetry pauses announcements on foot/EVA and resumes them on confirmed seating; gameplay context is queryable independently. No automatic layer changes. The original bindings and SC XML remain unchanged. Enable the skill on one Star Citizen Wingman after restarting Wingman AI. See [Voice Companion installation, commands and hardware test](voice_companion/README.md). No dedicated refuelling layer exists in the current profile. [Download standalone Voice Companion 0.2.0](downloads/BlackReach-HOSAS-Voice-Companion-v0.2.0.zip); existing 0.1.0 users can run its Update-Voice.cmd.

## Dedicated communications controls — new in 0.2.0

| Hand | Logical control / provisional input | Output | Setup once |
|---|---|---|---|
| Left | a5 / DirectInput button 11 | F13 held while pressed | Discord desktop → Voice & Video → Push to Talk, record left button |
| Right | a5 / DirectInput button 11 | vJoy device 2 button 127 held while pressed | Wingman AI → Star Citizen Wingman (or global) Push-to-Talk, record right button |

Both routes are always present across all 12 base/shift layers. Neither is a Star Citizen action, and the original game export is byte-identical for the same catalog, slots and curve. No existing gameplay control is reassigned. Button numbers and physical positions remain provisional: confirm the actual inputs in Gremlin Input Viewer; remap a5 in the hardware map if needed (unique IDs are enforced). In Discord use desktop PTT, not voice activity. In Wingman use PTT rather than automatic voice activation for group play. Both apps need the one-time PTT selection; the installer never edits their configuration files or the existing Wingman AI command keybinds. An existing F13 shortcut in another app may conflict; check before use. Verify that holding one emits only its intended PTT, releasing stops transmission, and mode transitions or deactivation do not leave either microphone engaged. Release PTT before switching modes until physically verified.

## Requirements and installation

Windows 10/11 x64; administrator approval for driver and HidHide stages; Python 3.10+ with Tkinter (if missing Setup.cmd offers the official Windows Package Manager Python package, or directs to python.org). No Python dependencies beyond standard library. The installer retrieves the official pinned Joystick Gremlin R16.2 ZIP and verifies SHA-256/executable/DLL; vJoy 2.1.9.1 and HidHide 1.5.230 are official signed downloads verified by publisher and digest. The Microsoft x64 VC++ runtime is verified by Microsoft signature. Existing compatible vJoy IDs 1/2, at least 64/127 buttons and XYZ axes, are retained. Shared incompatible IDs require explicit approval; prior reports are saved, not automatically restored. No driver signing or Windows security bypass. Existing old HidHide cloaking is preserved; if driver changes are required while cloak is on, stop and review existing configuration first. No legacy Gremlin profile or JoyToKey edition is installed.

1. Extract this ZIP, connect both VKBs, close Star Citizen, Gremlin, JoyToKey and vJoy/HidHide tools; run **Setup.cmd**. Approve the official components if missing. Each stage explicitly reports **RESTART REQUIRED (3010)**; restart Windows (not shutdown), rerun the same Setup.cmd. **Do not interpret an intermediate exit as completion.**
2. Once dependencies verify, the GUI shows the detected DirectInput devices. Confirm the left/right GUIDs, physical IDs and selected game slots. Select your actual LIVE folder. If available, select the game's full native defaultProfile.xml, not an exported layout or active actionmaps.xml. Otherwise explicitly select the historical action catalog preview; current LIVE compatibility remains unverified. Optional hardware-map JSON can remap existing logical controls. Choose Standard (recommended) or Precision. Review generated Binding-Viewer.html and Verification.json.
3. Select Generate and deploy. The elevated console asks you to confirm the exact two VKB endpoints. Setup copies the hash-verified named joystick-only export to LIVE/USER/Client/0/Controls/Mappings. If the same BlackReach export differs, it requests explicit permission to archive and replace that exact file. It does not touch other exports, keyboard/mouse mappings or active actionmaps.xml. It allowlists only the dedicated Gremlin executable, cloaks only the two verified VKB gaming endpoints and preserves other HidHide settings. When a reboot is requested, resume Setup.cmd after the restart.
4. At **DEPLOYMENT COMPLETE**, setup verifies visibility of two virtual joysticks and no raw VKBs, installed files and Gremlin launcher (profile and activation requested). It creates desktop Native HOSAS, Rollback and Binding Viewer shortcuts. Verify Gremlin actually indicates activation and test all axes/buttons and both PTTs. Import the named BlackReach Native Advanced Standard or Precision from Star Citizen's Control Profiles UI, selecting only the actual vJoy joystick slots. This deliberate manual import protects active game and Wingman keyboard/mouse mappings.
5. Bind Discord and Wingman PTT as above; do not replace any Wingman AI commands. The separate optional Voice Companion is disabled by default. If selected, the GUI does not upgrade or overwrite an existing HOSAS voice skill or modify other skills, Wingman settings, configurations or keybinds.
6. Test in Arena Commander or another low-risk practice area, never trust unverified controls. Close Gremlin and use the desktop Rollback shortcut to remove only HidHide additions owned by this Native deployment; reboot. Shared drivers and generated exports are left installed. Prior vJoy configuration reports are saved in the Native-Advanced logs directory for manual restoration if required. If another application already configured HidHide, its entries are not removed by this rollback.

Logs/state: %LOCALAPPDATA%\BlackReach-HOSAS\Native-Advanced. If any stage fails, send the latest setup-*.log and dependency-state.json. No automated testing claims actual driver installation, hardware visibility, GUI launch, PTT release or LIVE gameplay was physically exercised.

### Script-based generation

Supply two actual local DirectInput UUIDs, native action catalog (recommended), or explicitly choose historical reference. Paths below are placeholders, not real devices.

```cmd
py -3 build_profiles.py --left-guid LEFT-GUID --right-guid RIGHT-GUID --catalog C:\path\to\defaultProfile.xml --out C:\new\BlackReach-Preview
```

Optional: --voice to generate the separate Voice Companion profile; --hardware path/to/map.json, --curve precision, --left-slot 3 --right-slot 4; --accept-reference instead of --catalog if deliberately testing historical IDs. Update the output folder for each run.

## Validation and limitations

Local Python test suite: **27 tests passed** (profile, PTT and optional voice companion). PowerShell offline syntax and dependency logic checks passed. Windows CI checks pinned dependency downloads and signatures, device probe compilation, and package generation without running installers. Validates source identifier coverage against the bundled historical reference, unique Gremlin input/action IDs, XML graph links, 6-axis invariants in all 12 layers, output consistency, role/shift isolation, alternative device slots, hardware map validation, deterministic generation, missing-action handling and no-overwrite safeguards. The supplied identifier reference is from a historical game-interface catalog and may not match every current LIVE build. Python source compiles; Windows GUI, C# device enumerator integration, actual Gremlin loader/activation, physical button positions, virtual inputs, SC import, LIVE gameplay and VR have not been exercised in this environment. Do not call this a validated plug-and-play installer. The layout is deliberately made available to the community for testing and feedback.

```sh
python -m unittest -v test_profiles test_ptt test_voice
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
