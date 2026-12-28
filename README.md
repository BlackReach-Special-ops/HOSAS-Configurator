# BlackReach HOSAS Configurator

**VKB HOSAS only.** Two BlackReach-developed installer editions for dual VKB Gladiator NXT EVO Premium (right SCG and left Omni Throttle). Choose one; do not run both remappers together. Both require physical hardware and Star Citizen gameplay validation.

| Edition | Download | Basis |
|---|---|---|
| **BlackReach HOSAS Advanced Installer — Gremlin Edition v0.11 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.11-gremlin-installer-rc) | Gremlin, vJoy, HidHide; upstream [Subliminal VKB Enhanced 4.10 LIVE profile](https://subs-curated-bindings.github.io/docs/joysticks/vkb-nxt-evo/); 5.0 compatibility target; Windows static, official dependency, independent Gremlin profile deployment/repair, exported XML cleanup and viewer tests passed; actual Gremlin activation and physical hardware pending |
| **BlackReach HOSAS — JoyToKey Installer v0.5 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.5-joytokey-rc) | BuzzKiller 5.0v2; native joystick bindings and JoyToKey; hardware validation pending |

[All GitHub releases](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases) · [Gremlin source and instructions](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/tree/release/v0.11-gremlin-installer-rc) · [JoyToKey start here](START%20HERE.md) · [JoyToKey audit](AUDIT.md)

## Which edition?
- **Gremlin:** use the current **v0.11 RC** only. Extract the ZIP, connect both VKBs, close Star Citizen and Joystick Gremlin, and run `Setup.cmd`. Earlier Gremlin v0.6–v0.9 release candidates are superseded due to reported deployment failures; do not use them. v0.11 preserves existing state and backups, detects a verified Gremlin R16.2 installation or extracts the official portable ZIP, writes the rebound Gremlin XML into the user's Gremlin profile folder, and checks the launched window opens that profile. It retains valid vJoy configurations and matching Star Citizen presets. Resume after any requested Windows restart. No uninstall is required. The installer reviews duplicate/superseded LIVE mapping exports and archives approved files with SHA-256-verified backups. Active actionmaps and unique unrelated profiles are preserved. v0.10 remains available as the previous candidate; v0.11 is preferred. Automated Windows checks passed, but actual Gremlin activation and joystick/gameplay testing remain pending.
- **JoyToKey:** the main branch contains BlackReach's original v0.5 deployment candidate; extract its ZIP, obtain the exact upstream BuzzKiller 5.0v2 files, and run its own Setup.cmd.

**Credits:** BlackReach Special Ops developed the installer, setup automation, device detection, integration and packaging. Subliminal (Subs Curated Bindings) created the upstream VKB Enhanced profile and documented the setup workflow used by the Gremlin edition; BuzzKiller created the upstream 5.0v2 control profile used by the JoyToKey edition. Joystick Gremlin, vJoy, HidHide and JoyToKey remain their respective publishers' products. No upstream author endorsement is implied. Upstream materials remain subject to their original rights and terms.

No third-party binaries or upstream profiles are redistributed. Do not use the old automatic active-XML merge. The previous v0.4 remains in repository history. 

## Related, independent project
Steam Controller 2026 for Star Citizen uses **reWASD**, not Gremlin, vJoy, HidHide or JoyToKey. It is a separate project, not a HOSAS configuration or installer component. [Star Citizen reWASD Configurator — Steam Controller (2026)](https://github.com/BlackReach-Special-ops/Star-Citizen-reWASD-Configurator).
