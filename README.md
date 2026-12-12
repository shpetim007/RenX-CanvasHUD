# RenX Canvas HUD

A UE3 Canvas implementation of the Renegade X gameplay HUD, pause menu
and main menu. Canvas is the default. The original Scaleform interface
remains selectable, and the purchase terminal keeps its own setting.

[Download the source ZIP](https://github.com/shpetim007/RenX-CanvasHUD/archive/refs/heads/main.zip) · [Install using PowerShell](#install) · [Switch renderers](#switch-renderers)

**Target** | **Contents**
--- | ---
August 2026 Totem Arts SDK | 42 UnrealScript files and `DefaultRenegadeX.ini`
[Gameplay and layout](docs/gameplay.md) | Radar, tactical overview, scoreboards, vehicles, respawn and results
[Main menu](docs/main-menu.md) | Skirmish, server browser, hosting, settings and controls
[Pause menu](docs/pause-menu.md) | Scoreboard, guide, chat, votes, donations and settings

## Screenshots

| Main menu | Skirmish |
| :---: | :---: |
| [![Canvas main menu](docs/screenshots/main-menu.webp)](docs/screenshots/main-menu.webp) | [![Skirmish map selection](docs/screenshots/skirmish.webp)](docs/screenshots/skirmish.webp) |
| **Tab · 40 players per team** | **M · Tactical overview** |
| [![Transparent scoreboard with both teams and building status](docs/screenshots/scoreboard.webp)](docs/screenshots/scoreboard.webp) | [![Field map with a 40-player roster, spotted contacts and unit counts](docs/screenshots/overview.webp)](docs/screenshots/overview.webp) |

Open a screenshot to see it at full size. The 1920×1080 Field captures
use bots and local test players to show an 80-player match.

## Install

Close the game and the editor. Clone this repository or extract the source ZIP.
Open PowerShell in the folder containing `Install-CanvasHUD.ps1`. Set
`$sdk` to the Totem Arts SDK folder containing `Binaries`, `Development`
and `UDKGame`. The SDK supplies the engine, maps and original GFx assets.

### Windows PowerShell 5.1 or PowerShell 7

The first command after setting the path previews the installation.
The second installs the sources and builds the Win64 scripts. This works
without Python or Git.

```powershell
$sdk = "$env:USERPROFILE\Downloads\SdkRenX\SVNRenX"
.\Install-CanvasHUD.ps1 -Sdk $sdk -WhatIf -Verbose
.\Install-CanvasHUD.ps1 -Sdk $sdk -Build
```

Omit `-Build` to copy the sources only. After a successful build you can
launch the game directly.

```powershell
Start-Process -FilePath "$sdk\Binaries\Win64\UDK.exe" -WorkingDirectory $sdk -ArgumentList 'RenX-MenuMap -nosteam -dx9'
```

### Python 3.9 or newer

To install with Python, use the same SDK path and follow the
[build steps](#build-and-play) below.

```powershell
python tools\canvas.py check "$sdk"
python tools\canvas.py install "$sdk"
```

Both installers check every [overlay file](tools/canvas-files.json)
before writing. They accept matching SDK originals and files already
identical to this version. Back up and reconcile any reported changes,
including previous overlay versions. The message `0 files to apply, 43
already current` confirms the sources are up to date.

## Build and play

Close the game and editor before compiling. Keep the SDK's original GFx
assets installed. From the same PowerShell session, rebuild on Win64.

```powershell
$udk = Join-Path $sdk 'Binaries\Win64\UDK.exe'
$log = Join-Path $sdk 'UDKGame\Logs\CanvasBuild.log'
$build = Start-Process -FilePath $udk -WorkingDirectory $sdk -WindowStyle Hidden -ArgumentList 'make -full -unattended -nopause -log=CanvasBuild.log' -PassThru -Wait
if ($build.ExitCode -ne 0 -or !(Select-String -LiteralPath $log -Pattern 'Success - 0 error' -Quiet)) {
    throw "Check $log"
}
Start-Process -FilePath $udk -WorkingDirectory $sdk -ArgumentList 'RenX-MenuMap -windowed -ResX=1280 -ResY=720 -nosteam -dx9'
```

The original SDK also reports two missing-material warnings in
`Rx_Hud_Button.uc`. Use Win64 for playtesting. Win32 ran out of address
space loading the menu on the test machine, including with the stock SDK.

### If the skirmish list is empty

Some SDK copies include the multiplayer test level without a registered map
provider. This optional step adds its provider if the level exists and the
provider is missing. Restart the game and choose **Skirmish → Multiplayer Test**.

```powershell
$level = Join-Path $sdk 'UDKGame\Content\Maps\RenX\CNC-TestMap_MP.udk'
$provider = Join-Path $sdk 'UDKGame\Config\CNC-TestMap_MP.ini'
if ((Test-Path -LiteralPath $level) -and !(Test-Path -LiteralPath $provider)) {
    Copy-Item -LiteralPath .\tools\examples\CNC-TestMap_MP.ini -Destination $provider
}
```

Multiplayer Test has no terrain image. Its radar uses a grid. Field and
other maps with terrain require their own level files and providers.

## Switch renderers

In Canvas, open **Settings → Interface → HUD and menus**, select **Canvas**
or **Scaleform**, apply and load another map or reload the menu. From
either renderer, run `SetCanvasHUD true` or `SetCanvasHUD false` in the
console and reload.

For a local setting, close the game and edit the existing section in
`UDKGame\Config\UDKRenegadeX.ini`. The distributable default is in
`UDKGame\Config\DefaultRenegadeX.ini`.

```ini
[RenX_Game.Rx_HUD_Config]
bUseCanvasHUD=true
```

## Develop and share

Edit the files in this checkout. For ongoing development, run
`python tools\canvas.py sync "$sdk"` once **before editing** to record the
installed version. Repeat after edits to copy the changes to the SDK, then
rebuild. Add `--dry-run` to preview writes. Sync stores file hashes locally
in `.local` and stops if an SDK file has changed independently.

The following commands test the tooling and produce two alternative handoffs.
The ZIP contains just the 43 overlay files. The patch needs a separate clean
SDK source tree. Use a fresh output name for each export.

```powershell
python -B -m unittest discover -s tools
python tools\canvas.py zip RenX-Canvas-Overlay.zip
python tools\canvas.py patch 'C:\Games\CleanSDK\SVNRenX' RenX-Canvas.patch
```

Run `git apply --check <path-to-patch>` in the target tree before applying
the patch. A newer SVN revision may need a manual merge.
