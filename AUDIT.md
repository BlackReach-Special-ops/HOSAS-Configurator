# Verification record — 0.9 RC

0.9 preserves the 0.8 repair and preset transformations. New checks exercise launch argument quoting, Startup shortcut ownership and the 155-route offline viewer (unchanged source dataset SHA-256). The setup requests Gremlin activation after deployment; actual Windows process launch, activation, UAC at sign-in, hardware and game behavior require physical-PC testing. The viewer uses upstream control labels, not verified physical positions. The earlier 0.8 user screenshot showed a working vJoy 2.1.9 driver with ID 1 free before configuring both devices; it does not prove complete deployment.


Field report after v0.7: both actual vendor CLI outputs read "vJoy driver is not installed or disabled"; the user reported a registered vjoy service (Stopped, Manual) and no vJoy-named PnP device in their query. The exact cause of the driver failing to start is not established. v0.7 wrongly skipped repair when both tool EXEs existed. This revision classifies that exact dual report, offers one explicitly approved vendor repair, exports existing service registry settings, captures targeted PnP/service/driver and recent Code Integrity logs, and refuses blocked, disabled or already attempted recovery. No security changes or forced service start. Local PowerShell 7.7.1 parser passed all five scripts and decision tests against the actual two user reports: OfferRepair, Disabled, Blocked, AlreadyAttempted, RollbackFirst, NoRepair. Windows CI adds the existing package checks. Driver installation and Windows hardware validation remain pending.

## Prior release audit
# Verification record — 0.7 RC

## Reproduced source and package audit
- Downloaded original public BlackReach v0.6 RC ZIP (28,016 bytes). SHA-256 `66961bbf2c7926fc6b381963358032a4f391844d1fb319903a2d33b7f9e5293c` matches GitHub metadata. All 14 packaged files match Git blob SHA-1s at original tag `v0.6-gremlin-installer-rc` (d8ca337...). ZIP was not republished.
- Root dependency defect: the [Brunner 2.2.2.0 installer definition](https://github.com/BrunnerInnovation/vJoy/blob/v2.2.2.0/install/vJoyInstallerSigned_Brunner.iss) comments out the companion config/monitor programs. v0.6 required vJoyConfig.exe. A file alone was treated as adequate before installing HidHide; later driver checks and SC files were deferred until after setup reboot stages and cloak. The exact failure on a particular PC still requires its logs.
- [Gremlin R16.2 documentation](https://github.com/WhiteMagic/JoystickGremlin/blob/Release_16.2/gh_page/introduction/installation.md) links [jshafer817 vJoy 2.1.9.1](https://github.com/jshafer817/vJoy/releases/tag/v2.1.9.1). Its [installer source](https://github.com/jshafer817/vJoy/blob/v2.1.9.1/install/vJoyInstallerSigned.iss) includes vJoyConfig.exe and vJoyConf.exe in Apps/vJoyConf. Its [CLI source](https://github.com/jshafer817/vJoy/blob/v2.1.9.1/apps/vJoyConf/vJoyConfig/vJoyConfig.cpp) confirms report status and configuration command syntax. Windows 11 compatibility remains hardware/OS-specific.
- Downloaded actual official release assets without executing them. Independently recorded SHA-256:
  - vJoySetup.exe: `f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a`; certificate subject contains Justin Shafer.
  - HidHide_1.5.230_x64.exe: `f4bbbcb82e6258641b887c74bc81c4c5f66e4aa811808dfc304347687b7605f6`; certificate subject contains Nefarius Software Solutions.
  - Joystick.Gremlin.R16.2.zip: `a8005ba0a296c40348b607d7a744bffba03e69758c2ace95602d3761f14814d3`; matches release digest, ZIP integrity verified, executable and interface DLL present. Windows validates Authenticode trust at install and CI time; extracting certificate metadata is not trust-chain validation.
- All three exact upstream XML files downloaded and hash-matched. Layout counts are 438 Standard and 272 Clear records; Gremlin 73/68 physical inputs. Upstream 4.10 LIVE—not a verified 5.0 mapping.
- HidHide 1.5.230 [tagged CLI implementation](https://github.com/nefarius/HidHide/blob/v1.5.230.0/HidHideCLI/src/Commands.cpp) confirms the commands and JSON fields used. Added legacy x64 executable path, exclusivity preflight and cloak validation.

## Repair
Retains partial 0.6 state, profiles, backups and original IDs; selects Gremlin-recommended vJoy with GUI/CLI tools, verifies driver status before new HidHide changes, checks exact vendor hashes and publishers, checks runtime, prepares and copies three verified game presets before new cloak, provides logs and early rollback shortcut. Resume through reboots; do not report completion until all checks pass. Existing standalone JoyToKey and Steam/reWASD projects are excluded.

## Local automated tests (executed)
PowerShell 7.7.1 Linux parser passed all five scripts. With the exact downloaded XML fixtures, the PowerShell transformation functions, GUID binding, deadzone delta, vJoy status/config parser, duplicate and conflicting deployment handling, and Gremlin EXE/DLL hash check passed. Windows-specific registry, Authenticode, actual driver and HID operations were not run locally. Windows CI is separately gated.

## Tests and limitations
Test-Installer.ps1 includes Windows PowerShell parsing, vendor download/signature verification, Gremlin ZIP extraction and executable/DLL hash tests, XML transformation, vJoy state parsing, repeatable/conflict-safe preset copies, and C# compile. No actual driver installer is executed in automated tests; no physical VKB input, vJoy output, HidHide driver behavior or LIVE game import is simulated as hardware validation. Test on the real PC before claiming a stable release.

## Prior 0.6 validation (historical)
# Verification record — 0.6 RC
Static independent Python checks against all three exact original source files: SHA256 match; 73/68 GUID substitutions preserved the 334-action library; 438 layout and 272 clear joystick records preserved; precision variant changes only two vJoy X/Y deadzones, with the joystick action list unchanged. Binding viewer JavaScript syntax checked using Node.
Vendor documentation confirms R16.2 profile compatibility, vJoy settings and HidHide CLI; R16.2 tagged source confirms --profile and --enable. Brunner vJoy tagged source confirms -t -c and -a/-b/-p configuration syntax. A Windows PowerShell parser, fixture transformation and C# compiler test is included in Test-Installer.ps1 (no live driver changes). The CI workflow is intended to run this on Windows. No physical hardware or Star Citizen gameplay tested, and no claim that 4.10 action IDs are all valid in 5.0. This is an online bootstrap installer; third-party binaries not redistributed.

Windows GitHub Actions run 52272677847 passed (PowerShell 5.1 syntax, fixture transformations, role and vJoy report tests, and C# probe compile). Official release metadata resolved these exact assets: vJoySetup_v2.2.2.0_Win10_Win11.exe; HidHide_1.5.230_x64.exe; Joystick.Gremlin.R16.2.zip. The first run detected a PowerShell wildcard handling issue in bracketed filenames; fixed by downloading to a neutral temporary filename and moving it to the pinned name. This is direct Windows static validation, not hardware or driver install testing.

