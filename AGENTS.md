# Working on RenX-CanvasHUD

## Start here

Use this checkout as the source of truth for the Canvas migration.
The public remote is `shpetim007/RenX-CanvasHUD` and the default branch
is `main`. On the maintainer's Windows machine the paths are as follows.

| Role | Path under `%USERPROFILE%` |
| --- | --- |
| Edit, test the tools, commit and push | `Documents\GitHub\RenX-CanvasHUD` |
| Read the current SDK, compile and playtest | `Downloads\SdkRenX\SVNRenX` |
| Pristine August 2026 source snapshot for generating a patch | `Downloads\RenX-Canvas-Work\stock` |

The SDK root is the inner directory with `Binaries`, `Development` and
`UDKGame`. It already has this overlay on the maintainer's machine.
The snapshot is optional and read-only. Keep edits in this Git checkout.
Use a different local SDK path on machines where the layout differs.

The older `Downloads\RenXSDK\RenXSDK` tree and the previous staging checkout
under `RenX-Canvas-Work\source` are historical. Leave them alone. Use the
installed Totem Arts SDK for game dependencies and comparisons. The legacy
official GitHub mirror is outdated. No SVN access is needed.

## Development loop

1. Start at this repo's root. Check `git status --short --branch` and
   `git remote -v`. Preserve existing work in the repo and SDK. Read
   [README.md](README.md) for setup and renderer selection.
2. Match the deployment to this checkout before the first edit. The
   `sync` command records the hashes of the installed files in the
   ignored `.local` directory, keyed by SDK path. Review the dry run.
   For a clean SDK, the first sync also installs the overlay.
3. Edit the checkout, repeat the preview and sync, then run `check` and
   the packaging tests. If a target differs from the last sync, compare
   and merge the edits. Avoid forcing a copy over unknown work.

```powershell
$sdk = "$env:USERPROFILE\Downloads\SdkRenX\SVNRenX"
$python = "$env:USERPROFILE\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
if (!(Test-Path -LiteralPath $python)) { $python = 'python' }

& $python tools\canvas.py sync "$sdk" --dry-run
& $python tools\canvas.py sync "$sdk"
& $python tools\canvas.py check "$sdk"
& $python -B -m unittest discover -s tools
```

4. For gameplay or game config changes, use the [Win64 build and launch
   commands](README.md#build-and-play). Set `$sdk` in the same session.
   Run unattended builds hidden. Inspect the exit code and the log in
   `UDKGame\Logs`. The stock build has two warnings for the missing
   `Rx_Hud_Button` material. Investigate additional warnings and errors.
   UDK runs as the current user. Leave UAC and Windows security settings
   unchanged.
5. Test the affected views in game. Test input focus after closing menus,
   Tab and M during play, Escape to pause and resume, and switching back
   to Scaleform across a map load. Report what was actually run. The
   Python tests cover packaging and deployment only.

## Code map and boundaries

- `Development/Src/RenX_Game/Classes` contains the HUD and menus.
  `Rx_HUD_Config.bUseCanvasHUD` selects the renderer on creation.
  `Rx_Game_MainMenu` and `Rx_HUD` start the front end and match HUD.
  `Rx_PlayerInput` handles key and character routing.
- Keep Canvas and Scaleform selectable. Preserve the separate terminal
  setting, the existing input bindings, and server authority over game
  actions. Never start a second menu movie behind a Canvas screen.
- See [gameplay and layout](docs/gameplay.md), the [main menu and shared
  settings](docs/main-menu.md) and the [pause menu](docs/pause-menu.md).
  Survival lives under `Development/Src/RenX_Coop/classes`. Keep the
  folder casing for case-sensitive checkouts.
- `tools/canvas-files.json` defines the entire game overlay. Use `null`
  for new files. For modified SDK files, record the pristine SHA-256 after
  replacing CRLF with LF. Retain the original source encoding. Preserve
  SDK changes when moving to another release.
- Keep the repository small. Commit the overlay, its tools and relevant
  documentation, including the curated menu previews in `docs/screenshots/`.
  Exclude other screenshots, compiled packages, maps, binaries, local UDK
  profiles, test drivers, logs, archives and SDK snapshots.
  Review `git diff --cached --stat` and newly added paths before committing.
  Use the [export commands](README.md#develop-and-share) for handoff.
