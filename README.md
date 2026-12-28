# BlackReach HOSAS Configurator

**VKB HOSAS only.** Two alternative configurations for dual VKB Gladiator NXT EVO Premium (right SCG and left Omni Throttle). Choose one; do not run both remappers together. Both require physical hardware and Star Citizen gameplay validation.

| Edition | Download | Basis |
|---|---|---|
| **Subliminal Enhanced / Gremlin v0.6 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.6-gremlin-installer-rc) | Gremlin, vJoy, HidHide; original 4.10 LIVE profile, 5.0 compatibility target; Windows static tests passed |
| **BuzzKiller / JoyToKey v0.5 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.5-joytokey-rc) | BuzzKiller 5.0v2; native joystick bindings and JoyToKey; hardware validation pending |

[All GitHub releases](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases) · [Gremlin source and instructions](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/tree/release/v0.6-gremlin-installer-rc) · [JoyToKey start here](START%20HERE.md) · [JoyToKey audit](AUDIT.md)

## Which edition?
- **Gremlin:** an integrated online installer that retrieves the official Joystick Gremlin, vJoy and HidHide components and configures the two VKB HOSAS sticks. Extract its release ZIP and run its own Setup.cmd.
- **JoyToKey:** the main branch contains the original v0.5 deployment candidate; extract its ZIP, obtain the exact upstream BuzzKiller 5.0v2 files, and run its own Setup.cmd.

No third-party binaries or upstream profiles are redistributed. Do not use the old automatic active-XML merge. The previous v0.4 remains in repository history. 

## Related, independent project
Steam Controller 2026 for Star Citizen uses **reWASD**, not Gremlin, vJoy, HidHide or JoyToKey. It is a separate project, not a HOSAS configuration or installer component. [Star Citizen reWASD Configurator — Steam Controller (2026)](https://github.com/BlackReach-Special-ops/Star-Citizen-reWASD-Configurator).
