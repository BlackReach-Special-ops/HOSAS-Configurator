# BlackReach HOSAS Voice Companion 0.2.0 — experimental

For the original **BlackReach Native Advanced** twelve-layer profile, WhiteMagic Joystick Gremlin **R16.2** and **Wingman AI Core 3.3.4**. Not for GremlinEx, the retired Subliminal-derived installer, JoyToKey, Steam Controller or reWASD. No additional Python packages, network listener, game memory access, game commands, or driver changes.

## Install

- **Updating Voice Companion 0.1.0:** close Wingman AI completely, extract this ZIP and double-click **Update-Voice.cmd** (equivalent to `Install-Voice.cmd --skill-only`). An exact unmodified 0.1.0 skill is backed up outside the custom skills folder before replacement; modified/unknown versions are refused. Restart Wingman AI. The existing voice-enabled Gremlin profile, bindings and bridge are unchanged. No regeneration is required.

- **New HOSAS setup:** run the Native Advanced Setup.cmd. Leave the optional Voice Companion checkbox selected if desired. When Wingman AI's current-user data folder is present, setup installs the skill automatically and generates an additional voice-enabled Gremlin profile. The original profile and the SC export are unchanged.
- **Existing Native Advanced setup:** extract the standalone Voice Companion ZIP and run Install-Voice.cmd. Select the original generated BlackReach-Native-Advanced-Gremlin.xml. This creates a new Voice-Companion subfolder and installs the skill into `%APPDATA%\ShipBit\WingmanAI\custom_skills\blackreach_hosas_voice`. Existing customised/unknown skill folders are not overwritten. Start Wingman AI once first if not detected.
- For a generated Voice-Companion profile whose skill is missing, run `Install-Voice.cmd --skill-only`.
- Close Gremlin and load **Voice-Companion/BlackReach-Native-Advanced-Voice-Gremlin.xml** in Gremlin R16.2, then activate it. Keep the three files in this folder at the location where they were generated (R16.2 script paths are absolute). If moving computers or folders, regenerate from the original profile. Never run both profiles/remappers together.
- Restart Wingman AI. In the Star Citizen Wingman's skills, enable **BlackReach HOSAS Voice Companion** on **one** Wingman only. The skill auto-activates when that Wingman is loaded. Setup copies the skill but deliberately does not modify personal Wingman settings or enable it for all agents. If the skill is not displayed, check the custom skills folder and Wingman logs. The UI step has not been tested on Windows.
- Import the same SC export as before; no new SC XML is needed for an existing setup.

## Voice commands

| Say | Expected result |
| --- | --- |
| What HOSAS mode am I in? | Actual confirmed Gremlin runtime layer |
| What gameplay mode am I in? | Live on-foot, EVA, ship, turret or ground vehicle context, when confirmed; ship operator mode where supplied |
| Switch HOSAS to mining | Mining controls activated |
| Switch HOSAS to salvage | Salvage controls activated |
| Return to default flight controls | Default pilot controls restored |
| What HOSAS modes are available? | Pilot, Navigation, Mining, Salvage, Tractor, Turret |
| Disable / enable HOSAS announcements | Toggles background announcements (resets to enabled on skill reload) |

Physical Shift layers are held-only and voice cannot latch them. Pressing and releasing Shift announces the observed Shift/base layer. Physical selections take priority; release **all mapped buttons** before requesting a voice switch. If a controller is disconnected or its mapped button IDs are not verified by the device, voice switching fails closed. If a role is not present (including refuelling), the skill does not invent it. Controller role changes **do not** change Star Citizen's separate in-game SCM/NAV, mining or salvage state.

Wingman can route natural voice requests to a single tool. For deterministic, instant commands without an LLM round trip, use Wingman AI's command editor to bind the **BlackReach HOSAS controls** skill action: select action `status`, `switch` (and a role), `default`, `list`, `announcements_on`, `announcements_off` or `gameplay_status`; use the command's instant activation phrase(s). The action speaks the returned result. The editor is not changed by setup. Automatic announcements use the configured Wingman TTS directly, not the LLM.

## Gameplay awareness — optional

Enable Star Citizen Telemetry in Wingman AI **Settings > Star Citizen > Telemetry**. If needed, use Wingman AI's own Set up button and restart Star Citizen; this skill neither changes telemetry configuration nor reads credentials. See [Wingman AI 3.3.4 telemetry setup](https://github.com/ShipBit/wingman-ai/blob/3.3.4/docs/star-citizen-telemetry.md). With telemetry disabled, missing, stale or ambiguous, ordinary manual HOSAS operation and physical modifier announcements continue. No telemetry service requirement is declared because gameplay awareness is optional.

- Confirmed on foot or EVA: suppress automatic modifier announcements; discard pending ones. Confirmed dead/downed also pauses them.
- On entering a confirmed ship, turret or ground-vehicle context: announce the current Gremlin layer once, provided announcements are enabled. Future physical changes are announced normally. No automatic layer switch or game action is performed.
- Explicit voice queries and deliberate voice layer switches still work on foot (subject to the existing physical-button guard). Turning announcements off stays off across context changes. The toggle resets on skill reload as before.
- The gameplay query is independent of the Gremlin bridge. The reported operator mode (e.g. mining, salvage or refuelling) describes the game, not a HOSAS layer. Refuelling remains unavailable as a controller role.
- The skill reads the public Wingman AI `sc_telemetry.live`, `state()` and `situation()` facade. It requires explicit locomotion before treating a player as on foot; uncertain seats are not guessed. Core debounces seat classification and marks frames stale after three seconds. Announcements already being played may finish; transient telemetry gaps can briefly restore normal manual announcements. No gameplay data is written into the bridge IPC.

## Design

Gremlin's own ModeManager is authoritative. A profile user script runs through Gremlin's periodic registry and queues a Qt-thread callback every 100 ms. It reads runtime mode, checks the active profile and callback processing, emits an atomic local heartbeat and processes only fresh, session/revision-matched requests. Voice switches call the same ModeManager.switch_to operation as the native physical mode selector, and check actual results. DILL hardware state and temporary layers block switching if any mapped physical button is held. A voice change is confirmed via a unique request acknowledgement; its transition is not also announced by the background watcher. No hotkey injection or separate simulated mode state. A stale heartbeat (1.2 seconds) is treated as unavailable.

IPC files live under `%LOCALAPPDATA%\BlackReach-HOSAS\VoiceCompanion`; they include roles, timestamps and random request/session IDs, not keys, game logs or voice recordings. No network connection is opened by the bridge. Like other same-user local integration files, IPC is not a security boundary against programs already running as that user. Intended for one active Gremlin profile and one enabled Star Citizen Wingman. Avoid multiple Gremlin instances. Do not use with modified/renamed voice profiles, because profile identity is intentionally checked.

Announcements are short and non-interrupting, retry only the latest observed state if speech is busy, and skip duplicate unchanged observations. Very fast Shift press/release shorter than a poll may not be spoken, and intermediate states can be coalesced while speaking. A pause/deactivation may take up to the heartbeat timeout to be detected. The skill never claims a switch succeeded on timeout. If the bridge stops or is absent, standard HOSAS controls remain available from the original XML. No automatic TTS without Wingman running and configured; provider TTS costs can still apply.

## Tests and limitations

- Original 11 binding/compiler tests plus 15 simulated integration tests (profile equivalence, installation conflict, optional generation, role queries/switch/reset, physical priority, disconnect, stale state/revision, announcements, duplicate suppression, context transitions, optional telemetry loss, gameplay query without bridge, explicit announcement mute, pending speech and known-version upgrade).
- Python source syntax checked. Vendor source contracts verified against [Joystick Gremlin R16.2](https://github.com/WhiteMagic/JoystickGremlin/tree/Release_16.2) and [Wingman AI 3.3.4](https://github.com/ShipBit/wingman-ai/tree/3.3.4), including profile script XML, periodic callback, ModeManager, DILL, skill configuration, custom skill directory, registered tools/command actions, lifecycle and TTS.
- Windows executable loading, installed driver versions, DILL live reads, Qt scheduling, Wingman client skill activation, actual speech, VR, and SC gameplay **not tested**. Do not assume full hardware compatibility.

## PC acceptance test

1. With SC closed, verify original Gremlin controls work. Enable the voice profile and verify it appears active; enable skill on one Wingman.
2. Select all six modes physically. Confirm Gremlin status and Wingman speech. Hold/release Shift and check restoration. Ask status after every change.
3. Ask for Mining, Salvage and default; Gremlin status must agree before speech confirms. Hold Shift or another mapped button; ask for a different mode. It must refuse without changing the actual layer. Release and retry.
4. Disable/enable announcements; voice queries should continue. Stop Gremlin, wait two seconds; status must report unavailable. Restart and verify recovery.
5. With SC in Arena Commander, verify original six axes, trigger release, all mode selectors and the unchanged SC import before attempting any live mission.
6. Enable telemetry; stand up, change the HOSAS layer, and confirm no automatic announcement. Ask both mode questions. Enter EVA and then a pilot, turret or rover seat, check the current layer is announced once without changing it, and disable telemetry to verify normal fallback.
7. If the skill or bridge is faulty, switch back to the original Gremlin XML and disable the skill. No game export, driver or firmware rollback is necessary.

The original Native Advanced preview remains experimental. No claim of endorsement by Wingman AI, WhiteMagic or CIG.
