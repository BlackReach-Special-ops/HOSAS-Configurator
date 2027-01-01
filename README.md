# BlackReach HOSAS Configurator

**VKB HOSAS only.** Original BlackReach Native Advanced controls for dual VKB Gladiator NXT EVO Premium (right SCG and left Omni Throttle), plus a separate JoyToKey candidate. Choose one edition; do not run both remappers together. Preview builds still require physical validation.

| Edition | Download | Basis |
|---|---|---|
| **BlackReach HOSAS Native Advanced v0.3.0 Preview** | [Current GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.3.0-native-advanced-preview) | Original BlackReach 12-layer design; dedicated Discord left / Wingman AI right PTT; approved official vJoy, Gremlin R16.2 and HidHide installation; corrected physical axis and button mapping; reversible export cleanup; optional voice companion; Windows automated checks passed; actual hardware pending |
| **BlackReach HOSAS — JoyToKey Installer v0.5 RC** | [GitHub prerelease and installer](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.5-joytokey-rc) | Separate BuzzKiller 5.0v2 native joystick and JoyToKey candidate; hardware validation pending |

[All GitHub releases](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases) · [Native Advanced source and setup instructions](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/tree/release/v0.3.0-native-advanced-preview) · [JoyToKey start here](START%20HERE.md) · [JoyToKey audit](AUDIT.md)

## Graphical Binding Viewer

[Standalone viewer and optional updated installer package](https://github.com/BlackReach-Special-ops/HOSAS-Configurator/releases/tag/v0.3.1-native-advanced-viewer-preview). Existing v0.3.0 users can open the HTML and select **Load existing viewer** to import their generated bindings without reinstalling. The viewer update does not change any mappings or dependencies. The v0.3.1 source integrates the enhanced viewer for new generation.

## Which edition?
- **Native Advanced:** use the current v0.3.0 Preview. The earlier v0.2.0 preview has a known incorrect default twist-axis assignment; do not use it for flight. Extract, connect both VKBs, close the game and remappers, run Setup.cmd, and resume after each explicit restart request. Setup verifies/installs dependencies, generates the selected joystick-only export, configures only the identified VKBs in HidHide and requests Gremlin profile activation. Import the named joystick-only preset in the game after verifying activation and input response. Physical X/Y/Rz axes 1/2/6 replace the previous incorrect default 1/2/3. Left A3 centre sends F13 for Discord, right D1 pinky sends vJoy 2 button 127 for Wingman AI. The installer reviews old exported layouts and archives only explicitly selected files, with verified backups. Set each app's PTT once; existing Wingman keybinds and active SC maps are not changed. Confirm physical positions, neutral axes and runtime behavior before flying; they remain hardware-unverified.
- **JoyToKey:** the main branch retains the separate v0.5 candidate; extract its ZIP, obtain the exact upstream BuzzKiller 5.0v2 files and run its own Setup.cmd.
- **Retired Gremlin candidates:** the earlier Subliminal-based installer branches are historical, not the original Native Advanced project. Their public release candidates were retired. Do not use them for new installation.

**Credits:** BlackReach Special Ops developed the original Native Advanced assignments, installer, setup automation, device detection, integration and packaging. No Subliminal or BuzzKiller assignments are included in the Native Advanced edition. Subliminal (Subs Curated Bindings) created the upstream VKB Enhanced profile used by the historical Gremlin edition; BuzzKiller created the upstream 5.0v2 profile used by the separate JoyToKey edition. Joystick Gremlin, vJoy, HidHide and JoyToKey remain their respective publishers' products. No endorsement is implied.

Third-party dependency binaries are downloaded from official sources, not redistributed. Do not use the old automatic active-XML merge.

## Related, independent project
Steam Controller 2026 for Star Citizen uses **reWASD**, not Gremlin, vJoy, HidHide or JoyToKey. It is a separate project, not a HOSAS configuration or installer component. [Star Citizen reWASD Configurator — Steam Controller (2026)](https://github.com/BlackReach-Special-ops/Star-Citizen-reWASD-Configurator).
