# v0.5 release audit — 28 December 2026

## Decision
Retain JoyToKey with the matching native Star Citizen export. BuzzKiller maps a physical button to right Ctrl, which Star Citizen uses together with native joystick bindings. JoyToKey also maps camera F4, keyboard R, mouse movement and wheel; no axis virtualization of the main sticks is required. Subliminal Enhanced NXT is a strong alternative and provides virtual layers and advanced mapping, but requires Gremlin R15+, vJoy, device GUID remapping and HidHide setup. Switching stacks now increases setup failure modes without evidence of a fault in JoyToKey itself. Do not mix the native BuzzKiller XML with Subliminal's virtual-joystick XML.

## Recovered project evidence
- Library: Ghost-HOSAS-0.2-first-run-test.zip (generated profile and CFGs).
- Library: BlackReach-HOSAS-Configurator-0.4-public-alpha.zip (public source release).
- GitHub: https://github.com/BlackReach-Special-ops/HOSAS-Configurator (README and viewer source inspected).
- v0.4 attempted explicit right axes, mining consumables, salvage activation, tractor bindings and experimental MFD entries. A number of actions cited 4.10 rather than verified live behaviour. Removed the whole patch path from v0.5; this is an upstream baseline, not a claim the old bindings were invalid.
- v0.4 viewer had a literal extra script-opening tag inside executable JS — fixed and parsed using node --check.
- v0.4 active merge retained unrelated joystick actions and allowed potential collisions after writing the live XML. Removed the merge entirely. The generated import XML removes non-joystick rebinds and keyboard/mouse option nodes, retaining all source joystick rebinds and their attributes. Manual native game import remains necessary.
- v0.2 CFG byte digests match the 5.0v2 pins exactly. Standard CFG assumes right stick JoyToKey 1, left 2; mirrored reverses. Left Button05 sends A3:73 (Right Ctrl + F4); this is intentional upstream camera behaviour. Left Button03 sends R; left POV up/down emits wheel; right Axis5/6 emits mouse motion. No guessed additional modifiers or output.
- Game device order and JoyToKey device order are separate. Explicitly verify physical identity before importing or selecting.
- No keyboard/mouse/gamepad edits intended; native import behaviour must still be tested. No other version of Star Citizen assumed compatible.

## Pinned upstream names and observed/recorded hashes
| File | SHA-256 |
|---|---|
| layout_BK_DualVKB_5-0v2_exported.xml | 7F0749B15F3944E5643183D96330C5A9E2DB0DFB7BB61135CFE0E0C74D35660F |
| JoyToKey Dual VKB 5.0v2.cfg | 2D675BC4E379B24C8B76797E3994C6D69019D91C4922A37A2DE1313471557E1F |
| JoyToKey Dual VKB Mirrored 5.0v2.cfg | 5819132CFBE84E44148FC553715E4CA7FFA85858CC03CA11F7E441656A606732 |

XML hash is from the previous v0.4 source manifest, not independently recalculated this turn; files must match before build. CFG hashes were recalculated against saved v0.2 bytes.

## References
- BuzzKiller official Spectrum post: https://robertsspaceindustries.com/spectrum/community/SC/forum/50174/thread/buzzz-killer-s-recommended-exported-bindings
- Source download: https://www.dropbox.com/sh/kwro3n1lizqaiz3/AAC_h699jLih6zz40ImwQI4Sa?dl=0
- BuzzKiller explanation of modifier/camera functions in discussion: https://www.reddit.com/r/starcitizen/comments/1oyuhri/
- Subliminal NXT setup: https://subs-curated-bindings.github.io/docs/joysticks/vkb-nxt-evo/
- Subliminal repositories: https://github.com/Subs-Curated-Bindings/VKB-Dual-GladiatorNXT
- Subliminal current action reference: https://subliminal.gg/bindings/actions
- JoyToKey static controller numbering: https://joytokey.net/en/posts/faq-i-have-multiple-controllers-and-their-ordering-changes/
- JoyToKey command-line profile selection: https://www.joytokey.net/en/tips
- RSI native import: https://support.robertsspaceindustries.com/hc/en-us/articles/360000183328-Create-export-and-import-custom-profiles

## Status
Deployment candidate, not a stable release. No public repository modification or Steam Controller modification. No Windows PowerShell runtime or physical devices accessible in build environment. Exact upstream XML unavailable to rerun generation here. Offline validation covers viewer syntax, ZIP integrity, source manifest and sample profile isolation invariant; it does not certify PowerShell runtime or game import. The Windows verification script can build into a temporary directory without touching game files.

Offline equivalent isolation test on the recovered v0.2 generated XML retained all 230 joystick rebind records, including 61 modifier records. Non-joystick device entries and rebinds were removed. This was an independent Python fixture check, not execution of the Windows PowerShell implementation.
