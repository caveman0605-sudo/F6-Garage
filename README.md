# F6 Garage

**Mod menu by Discord @jitlip**

F6 Garage switches between stock and custom motorcycles in Full Throttle on Windows. Pick the matching garage bike, press **F6**, then click a card or press the corresponding number key. **1** restores stock.

| Garage bike | Custom models |
| --- | --- |
| FT S1K-RR | BMW S1000RR, Suzuki GSX-R1000, Kawasaki ZX-10R, Honda CBR1000RR, Kawasaki Ninja H2 |
| FT Apex R | Aprilia RSV4, Ducati Panigale V4 R, Yamaha R1 |
| FT 600 RR | Honda CBR600RR, Yamaha R6, Suzuki GSX-R750 |

The selected garage bike supplies physics, sound and progression. Use in single player. This is an unofficial mod for the tested Windows 0.1.14 build. A different base package will stop installation.

## Install on Windows

1. Close Full Throttle. From [the latest release](https://github.com/caveman0605-sudo/F6-Garage/releases/latest), download **F6-Garage-Setup-vN.exe**. N is the release number. You need your own game installation.
2. Double-click the installer. Check the detected folder, or use **Browse** to select FullThrottle.exe. Click **Install F6 Garage**. Setup needs internet access and write access to the game directory.
3. Launch **F6 Garage** from the desktop and press **F6** in the garage. Without the shortcut, use F6Garage/Play.cmd.

To uninstall, close the game and run the same installer again. Confirm the game folder and click **Uninstall**. Setup backs up changed files in F6Backups. It leaves backups, logs and shared runtime files used by other mods. Keep your own backups of existing mods. Never run two installers at once.

### What setup does

[Setup.cs](Publisher/Setup.cs) contains the installer and uninstaller. It looks in common game locations, including Downloads and Steam, and checks for an existing F6 Garage shortcut. It verifies the base game package, checks the signed mod files and downloads [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). It verifies the official archive against SHA-256 251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45. It installs the loader, license, backend, UEHelpers and settings, enables FTGarage, sets HookInitGameState to 0 and bForceGUObjectArrayForIteration to true. A different existing proxy or runtime stops installation. Review the conflict instead of deleting shared files.

Setup contains the release ZIP as a resource. It contains no original game packages or bundled DLLs. The installer is not Authenticode signed. Review [the build script](Publisher/Build.ps1) and check the installer against SHA256SUMS.txt before running it. The Windows .NET Framework compiler can build it from source with the matching release ZIP and Player/public.xml as resources. New launcher features require rerunning setup. Routine bike and menu updates use Play.cmd.

## Manual ZIP installation

1. Close the game and back up existing mods. Download the **F6-Garage-vN.zip** asset from [Releases](https://github.com/caveman0605-sudo/F6-Garage/releases). Compare its SHA-256 with SHA256SUMS.txt using Get-FileHash in PowerShell.
2. Existing F6 Garage players can keep their loader. For a fresh install, get the matching [UE4SS runtime](https://github.com/UE4SS-RE/RE-UE4SS/releases) separately. The tested setup uses dwmapi.dll and ue4ss under FullThrottle/Binaries/Win64. Set HookInitGameState = 0 and bForceGUObjectArrayForIteration = true in UE4SS-settings.ini and enable FTGarage : 1 in ue4ss/Mods/mods.txt. Preserve other entries. The menu requires the UEHelpers module. Do not stack proxy DLLs or overwrite your existing loader.
3. Put the **F6Garage** folder next to FullThrottle.exe. Run **Install.cmd** once. If Windows blocks downloaded scripts, review the scripts and their source before deciding whether to allow them. No administrator access is required in a user-writable install.
4. Use **Play.cmd** inside F6Garage for update prompts. The ordinary game shortcut still works offline without checks. Keep the launcher open if you plan to accept an update in F6.

## Updating and restoring

Play checks the latest public release once. Yes downloads changed files and installs before launch. No offers an update row in F6 on supported bikes. Click that row to request installation after exit. Cancel skips this session. If Lua file access is unavailable, use Yes at launch. Patch notes come from GitHub.

The launcher checks a signed manifest, the base build and each changed file. It waits for the game to exit before applying the queued update. Restore.cmd copies the most recent backup from F6Backups. Backups contain changed files only. Back up local edits separately. For launcher changes, review and replace the F6Garage folder from the new ZIP manually.

To uninstall, disable FTGarage in mods.txt, remove the FTGarage mod folder, both FTGarage_P and FTModels_P package trios in Content/Paks and the F6Garage launcher folder. Keep shared runtime files if other mods use them.

## Inspect what runs

- [Menu/main.lua](Menu/main.lua) is the complete menu. It runs inside the game through UE4SS. It reads bike components, swaps meshes, draws the menu, controls glass, lighting and visibility, and adjusts session settings. It reads F6.offer and writes F6.accept for updates.
- [Launcher.ps1](Player/Launcher.ps1) checks GitHub, shows a prompt, downloads selected release assets and launches the game. [Common.ps1](Player/Common.ps1) lists every update destination. The CMD files use Windows PowerShell with a process-only RemoteSigned policy. There is no background service, telemetry or startup task. GitHub receives ordinary web requests. Players need no GitHub login.
- The ZIP includes readable scripts, a public verification key, a signed manifest, fourteen preview PNGs and six cooked Unreal package files. Those packages contain binary bike assets. They cannot be rebuilt from the menu source alone. No DLLs, loader, game executable, saves, ReShade files, publisher credentials or private signing keys are bundled.
- Compare main.lua and the player scripts in the ZIP with the corresponding tag. The signature authenticates updates against the key you installed. It does not establish that an initial download is safe. Review each release before running it.

## Publishing

The maintainer runs **Publish.cmd** on the signing PC. Edit Menu/main.lua for menu changes and install the new cooked packages and preview images in the build game directory for bike changes. The tool reads only the listed packs and thumbnails from that directory. Enter a new integer version and patch notes, then check the public confirmation. The source allowlist and upload steps are in [Release.ps1](Publisher/Release.ps1).

The builder uses Windows PowerShell 5.1 and the GitHub CLI. The private key stays in the original Windows user's non-exportable key container. Losing it requires distributing a new launcher and verification key manually. Never commit publisher.local or dist. Use -BuildOnly to stage a release and -Resume with the same version to publish an existing build. If a draft already exists, inspect it on GitHub before retrying.
