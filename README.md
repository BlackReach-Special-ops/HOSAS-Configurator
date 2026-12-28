# BlackReach HOSAS Configurator

**VKB HOSAS only.** Two BlackReach-developed installer editions for dual VKB Gladiator NXT EVO Premium (right SCG and left Omni Throttle). Choose one; do not run both remappers together. Both require physical hardware and Star Citizen gameplay validation.

| Edition | Download | Basis |
|---|---|---|
| **BlackReach HOSAS Advanced Installer — Gremlin Edition v0.9 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.9-gremlin-installer-rc) | Gremlin, vJoy, HidHide; upstream [Subliminal VKB Enhanced 4.10 LIVE profile](https://subs-curated-bindings.github.io/docs/joysticks/vkb-nxt-evo/); 5.0 compatibility target; Windows static, vJoy recovery-decision, official dependency signature, XML deployment and viewer tests passed; physical hardware pending |
| **BlackReach HOSAS — JoyToKey Installer v0.5 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.5-joytokey-rc) | BuzzKiller 5.0v2; native joystick bindings and JoyToKey; hardware validation pending |

[All GitHub releases](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases) · [Gremlin source and instructions](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/tree/release/v0.9-gremlin-installer-rc) · [JoyToKey start here](START%20HERE.md) · [JoyToKey audit](AUDIT.md)

## Which edition?
- **Gremlin:** the BlackReach HOSAS Advanced Installer, an integrated online installer developed by BlackReach Special Ops that retrieves the official Joystick Gremlin, vJoy and HidHide components and configures the two VKB HOSAS sticks. Extract its v0.9 release ZIP and run its own Setup.cmd. If v0.6, v0.7 or v0.8 was partially installed, v0.9 preserves state and backups, checks prerequisites and offers an explicitly approved repair for the field-reported unavailable vJoy driver. Resume after requested Windows restarts. At verified completion, setup launches Gremlin with the profile and activation requested, offers optional Windows startup, and opens the visual binding guide if selected. Verify activation and hardware before playing. Use v0.9 instead of the older Gremlin candidates.
- **JoyToKey:** the main branch contains BlackReach's original v0.5 deployment candidate; extract its ZIP, obtain the exact upstream BuzzKiller 5.0v2 files, and run its own Setup.cmd.

**Credits:** BlackReach Special Ops developed the installer, setup automation, device detection, integration and packaging. Subliminal (Subs Curated Bindings) created the upstream VKB Enhanced profile and documented the setup workflow used by the Gremlin edition; BuzzKiller created the upstream 5.0v2 control profile used by the JoyToKey edition. Joystick Gremlin, vJoy, HidHide and JoyToKey remain their respective publishers' products. No upstream author endorsement is implied. Upstream materials remain subject to their original rights and terms.

No third-party binaries or upstream profiles are redistributed. Do not use the old automatic active-XML merge. The previous v0.4 remains in repository history. 

## Related, independent project
Steam Controller 2026 for Star Citizen uses **reWASD**, not Gremlin, vJoy, HidHide or JoyToKey. It is a separate project, not a HOSAS configuration or installer component. [Star Citizen reWASD Configurator — Steam Controller (2026)](https://github.com/BlackReach-Special-ops/Star-Citizen-reWASD-Configurator).
