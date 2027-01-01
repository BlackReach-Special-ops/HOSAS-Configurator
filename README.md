# BlackReach HOSAS Configurator

**VKB HOSAS only.** Original BlackReach Native Advanced controls for dual VKB Gladiator NXT EVO Premium (right SCG and left Omni Throttle), plus a separate JoyToKey candidate. Choose one edition; do not run both remappers together. Preview builds still require physical validation.

| Edition | Download | Basis |
|---|---|---|
| **BlackReach HOSAS Native Advanced v0.2.0 Preview** | [Current GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.2.0-native-advanced-preview) | Original BlackReach 12-layer design; dedicated Discord left / Wingman AI right PTT; approved official vJoy, Gremlin R16.2 and HidHide installation; verified named XML deployment; optional voice companion; Windows automated tests passed; actual hardware pending |
| **BlackReach HOSAS — JoyToKey Installer v0.5 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.5-joytokey-rc) | Separate BuzzKiller 5.0v2 native joystick and JoyToKey candidate; hardware validation pending |

[All GitHub releases](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases) · [Native Advanced source and setup instructions](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/tree/release/v0.2.0-native-advanced-preview) · [JoyToKey start here](START%20HERE.md) · [JoyToKey audit](AUDIT.md)

## Which edition?
- **Native Advanced:** use the current v0.2.0 Preview. Extract, connect both VKBs, close the game and remappers, run Setup.cmd, and resume after each explicit restart request. Setup verifies/installs dependencies, generates the selected joystick-only export, configures only the identified VKBs in HidHide and requests Gremlin profile activation. Import the named joystick-only preset in the game after verifying activation and input response. Left a5 sends F13 for Discord, right a5 sends vJoy 2 button 127 for Wingman AI. Set each app's PTT once; existing Wingman keybinds and active SC maps are not changed. Physical positions and runtime behavior remain experimental.
- **JoyToKey:** the main branch retains the separate v0.5 candidate; extract its ZIP, obtain the exact upstream BuzzKiller 5.0v2 files and run its own Setup.cmd.
- **Retired Gremlin candidates:** the earlier Subliminal-based installer branches are historical, not the original Native Advanced project. Their public release candidates were retired. Do not use them for new installation.

**Credits:** BlackReach Special Ops developed the original Native Advanced assignments, installer, setup automation, device detection, integration and packaging. No Subliminal or BuzzKiller assignments are included in the Native Advanced edition. Subliminal (Subs Curated Bindings) created the upstream VKB Enhanced profile used by the historical Gremlin edition; BuzzKiller created the upstream 5.0v2 profile used by the separate JoyToKey edition. Joystick Gremlin, vJoy, HidHide and JoyToKey remain their respective publishers' products. No endorsement is implied.

Third-party dependency binaries are downloaded from official sources, not redistributed. Do not use the old automatic active-XML merge.

## Related, independent project
Steam Controller 2026 for Star Citizen uses **reWASD**, not Gremlin, vJoy, HidHide or JoyToKey. It is a separate project, not a HOSAS configuration or installer component. [Star Citizen reWASD Configurator — Steam Controller (2026)](https://github.com/BlackReach-Special-ops/Star-Citizen-reWASD-Configurator).
