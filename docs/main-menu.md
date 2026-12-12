# Canvas main menu

Start `RenX-MenuMap` with [Canvas enabled](../README.md#switch-renderers).
The menu uses the SDK scene, logo, menu sounds, version and local player name.
The game creates `Rx_HUD_CanvasFrontEnd` in place of starting the GFx front-end
movie. The Scaleform setting still opens the original movie.

Click the top navigation, or use directional keys and Enter. A blue line
marks the hovered or focused option. A red line marks the open page.
Esc backs out of the current page or prompt. Exit requires confirmation.
Extras scrolls the credits from the SDK and offers a link to Totem Arts. The front end
reads returned connection errors and shows an update notice when the SDK
reports a version mismatch.

## Skirmish

1. Choose a mode and a map. The list uses registered providers filtered by
   mode prefix. The preview, player recommendations and features depend on
   the map metadata. [Register a test map](../README.md#if-the-skirmish-list-is-empty)
   if the SDK has no providers.
2. Press Tab or Y to move between **Map** and **Game**. Set both teams'
   size, difficulty, tactic and attack strength. Choose a starting team and
   credits, time and vehicle limits, mine limit, friendly fire, repairs and
   match end conditions.
3. Click **Launch** or press F10 or Start. The player occupies a slot on
   the chosen team. Random team selection happens before counting bots.

The first visit reads the provider defaults. Canvas saves choices by map in
`UDKMenu.ini`. It uses the SDK's travel parameters including the original
spellings of `GDIAttackingStrengh`, `NodAttackingStrengh` and
`HasEndGamePedistal`. Like the original menu, it saves the tactic selection
and sends attack strength. The game mode decides which rules it honors.

## Multiplayer

| Task | Controls and behavior |
| --- | --- |
| Find a game | Choose **Online** for the SDK query service or **Local** for LAN announcements. Refresh with F5. The refresh button changes to Cancel while a query is active. |
| Compare servers | Click column headers to sort. Select a row to see its map and rules. Use the wheel, page keys or scrollbar to browse the list. Press F or X to toggle a favourite. |
| Narrow the list | Space or Y opens filters for mode, map, capacity, free slots, password, ranked status, region label, registered maps and favourites. Region text comes from the listing. |
| Join | Double-click a row or use **Join**. A locked server asks for its password. Direct connect also supports spectating. |
| Enter an address | Press I or select **Enter IP**. Enter an IPv4 address, `localhost` or a dotted DNS name with an optional port. The separate password field is masked. Enter travel options through the game's console if needed. |
| Host locally | Choose a map, maximum players, time, starting credits, team preference and join balancing. Set an optional password. Confirm **Start** to open a LAN listen server. |

Host runs the game and server in one process. Dedicated server startup,
binding, advertising, tracking and restart policy stay with the SDK's
server tools and configuration. The legacy widget declarations for those
options do not implement a dedicated server launcher.

## Shared settings

[Pause](pause-menu.md) and the front end use the same editor.
Change tabs with Tab or Y. Click or use directional keys to edit fields.
Page Up and Page Down move through advanced pages. Drag sliders or adjust
them one step at a time. **Defaults** stages changes on the selected tab.

| Tab | Controls |
| --- | --- |
| Video | Resolution, screen mode, preset, anti-aliasing, filtering, brightness, VSync, D3D9 MSAA and three pages of quality, lighting, post effects, decals, gore, FOV, frame rate and hardware PhysX preferences |
| Audio | Five volume groups, hit sounds, kill sound selection and preview, autoplay, track selection and jukebox playback |
| Input | Mouse and controller sensitivity, smoothing, inversion, handedness, reverse steering, aiming and movement toggles, primary and secondary bindings with conflict handling |
| Interface | HUD scale, visible panels, basic tips, team colours, purchase terminal and its scene, beacon and crosshair styles, radio and HUD renderer |

Choose **Custom** under Radio commands to edit the Ctrl, Alt and Ctrl + Alt
pages. The SDK hides the old Direct3D 10 selector and disables the hardware
OpenAL control. Canvas leaves these out.

**Apply**, F10 or Start saves edits. Back with unsaved changes opens a
discard prompt. A display change has a 15-second keep/revert test that
continues while the game is paused. Hardware PhysX takes effect on restart
where supported. Changing HUD and menus takes effect at the next level load.

## Verification

- Launched a skirmish from the menu, checked both team sizes and the game
  timer, reloaded per-map settings and returned to the menu.
- Checked browser updates and sorting with sample rows. Hosted a listen
  game and joined a password-protected game on the same machine. The LAN
  list test replayed the host's announcement on loopback. A separate test
  checked the error shown after a rejected join.
- Exercised desktop and controller key paths, menu input, audio playback,
  staged changes, binding conflicts, configuration persistence, display
  rollback and the renderer switch.
- Used controlled inputs for download progress. Public discovery, live
  version responses, Steam login, physical controllers and broadcast
  discovery between separate machines still need field testing.
