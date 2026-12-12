# Gameplay HUD and layout

The Canvas HUD covers player and vehicle status, radar, team information,
chat, voting, respawn and match results. The original Scaleform UI remains
available through the [renderer setting](../README.md#switch-renderers).

| Default control | Action |
| --- | --- |
| Hold Tab | Check both teams and their bases while moving. Release to return to the normal HUD. |
| M | Open the tactical overview with map markers, team roster and unit counts |
| K | Toggle the compact standings panel |
| Wheel or Page Up and Page Down | Scroll a long roster or the map ballot under the pointer |
| Escape | Open or close the [pause menu](pause-menu.md) |
| Enter at match end | Start editing a chat message |
| Arrows and Space at match end | Select and vote for a map |

The [main menu](main-menu.md) and pause menu share video, audio, input and
interface settings. Bindings can differ between player profiles.

## In-match votes

In multiplayer, open **Escape → Vote** and select a proposal. Return to
the gameplay HUD to see the vote at the top center. The card shows the
caller, proposal, yes and no counts, required yes votes and seconds left.
Press **F1** for yes or **F2** for no with the default bindings. Global
votes go to both teams. Team votes appear only for the relevant team.

To test a timed vote, join a server with at least two human players.
Skirmish disables Vote in the pause menu. With just one human player,
the SDK immediately passes ordinary votes, even with bots present.
The end-of-match map ballot is separate.

## Reading the HUD

The mint needle points where you are looking. It stays upright on the
rotating minimap and turns on the north-up overview. On foot, the small
white center marks your position. In a vehicle, the silhouette follows
the hull, so you can look to one side and still see which way the vehicle
faces. Smaller dots show visible infantry contacts. Both maps use brighter
vehicle and secondary defense icons with a dark edge. Enemy contacts still
depend on the game's visibility rules, including team spots.

Tab keeps the totals and building icons at the bottom even on a quiet
server. M and **Escape → Scoreboard** use the same building display.
GDI is on the left and Nod on the right. Below each icon, the upper blue
bar shows armor, when present, and the lower green bar shows health.
The green bar under **Harvester** tracks its health. A destroyed building
shows its status or rebuild timer.

At the default HUD size on Field at 1920×1080, Tab, the pause scoreboard
and match results fit 40 players per side. M shows the full 40-player
team alongside the terrain and keeps unit counts below the roster. On
widescreen displays, K splits long standings into two columns and reads
down the left column first.

HUD scale, screen size and map-specific unit lists affect how many names
fit. When the roster spans pages, the range shows which names are visible.
Use the wheel or Page Up and Page Down to see the rest. Tab, pause and
results each remember their own page. Team totals include everyone.
K keeps your own rank visible and points to the full scoreboard if
space runs out.

Commanders can start a team message with `/C` or `/R`. A pink message
appears above the reticle for about 4 or 8 seconds respectively, including
the fade. A new order replaces the previous one there. Both stay in the
chat history. Only messages the server identifies as commander chat
trigger this display.

## Which code runs

`Rx_HUD_Config.bUseCanvasHUD` selects the renderer when the HUD or the menu
map is created. `Rx_Game_MainMenu.StartMatch` starts the selected front end.
`Rx_HUD` creates the appropriate gameplay component, owns pause and results,
and forwards input and game events. The original GFx classes and assets stay
available. The Canvas screens reuse the SDK's map providers, settings handler,
sound cues, artwork and configured lists.

| Surface | Canvas entry point | Existing data or service |
| --- | --- | --- |
| Main menu | `Rx_HUD_CanvasFrontEnd` | Menu map, version query and front-end error registry |
| Skirmish | `Rx_HUD_CanvasSkirmish` | Map providers, mode prefixes, gameplay presets and travel URL |
| Server browser | `Rx_HUD_CanvasMultiplayer`, `Connection`, `Host` | SDK list, ping callbacks, LAN announcements and client travel |
| Settings | `Rx_HUD_CanvasSettings`, `SettingsData`, `Bindings` | System settings, player input and jukebox |
| Match | `Rx_HUD_CanvasMain`, `Map`, `Digits`, `Respawn` | Controller, PRI, GRI, map info, pawn and timers |
| Pause | `Rx_HUD_CanvasPauseMenu`, `Guide`, `Donate` | Server state, player selection and controller actions |
| Communication | `Rx_HUD_CanvasChat`, `Prompt`, `Notice` | Message history and the existing send paths |
| Optional score panel | `Rx_HUD_CanvasScorePanel` | Shared player ranking, team credits and map areas |
| Tab, pause and results | `Rx_HUD_CanvasScoreboard` | Sorted players, buildings, awards and the server's map ballot |
| Survival | `Rx_HUD_CanvasMain_Survival` | Replicated wave number and next-wave timer |

Short names in the table share the `Rx_HUD_Canvas` prefix. `View` and
`Form` supply the coordinate transform, fonts, cursor hit regions,
scrolling, popups and text editing. The existing terminal still uses
`SelectedPTMenu`. Switching the HUD leaves that preference intact.

### Input and lifetime

- `Rx_PlayerInput` routes Canvas keys and characters before normal bindings.
  It keeps key releases paired with consumed presses. A settings key capture
  sees the physical button before navigation remapping.
- Full-screen menus take focus. A notice can temporarily cover an editor or
  results board. Dismissing it returns to the current surface. Notices wait
  for a purchase terminal or a timed display test to finish.
- Opening the overview or scoreboard suppresses normal match overlays.
  Match results keep their own chat and ballot state across a pause visit.
- Participants, building membership and inventory lists use short refresh
  intervals. The renderer reads changing positions, health, ammo, timers
  and input focus from the live objects.
- With the default bindings, K toggles the compact score panel. It keeps
  the local player visible and points to the full roster for larger matches.
  The team status action shows local team credits, areas and the current
  minute's score. The match clock updates through full-screen views.
- The HUD and menu setting is saved for the next map load. The original
  Scaleform menus can switch back through `SetCanvasHUD true` in the console.

## Layout profiles

Local settings go in `UDKGame\Config\UDKRenegadeX.ini`. The corresponding
distribution file is `DefaultRenegadeX.ini`. Edit the existing section and
keep only one copy of each intended override.

```ini
[RenX_Game.Rx_HUD_CanvasConfig]
BaseGlobalScale=1.0
BaseHorizontalOffset=0.0
BaseVerticalOffset=0.0
BaseHorizontalSafeZone=0.0
BaseVerticalSafeZone=0.0
BaseMinimapScale=1.0
BaseMessageScale=1.0
BaseScoreboardScale=1.0
BaseOverviewScale=1.0
BaseTerrainScale=1.0
MapOverrides=(ProfileName="Field terrain",MapName="CNC-Field",TerrainScale=1.25)
```

For this standalone config hierarchy, write each array entry directly.
UDK treated a leading `+` as part of the key in the tested SDK. These
optional entries illustrate two other selectors.

```ini
AspectRatioOverrides=(ProfileName="Ultrawide",MinAspectRatio=2.2,MaxAspectRatio=4.0,GlobalScale=0.92,HorizontalSafeZone=24.0)
ResolutionOverrides=(ProfileName="Small 720p",ResolutionX=1280,ResolutionY=720,MessageScale=0.92,ScoreboardScale=0.95)
```

The renderer applies all matching aspect ratios, exact resolutions, then
map names. Positive scale factors multiply. Offsets and safe zones add in
reference pixels at 720p. Positive offsets move the display right or down.
Safe zones bring the edges inward. The Interface slider adds a 75–125%
multiplier. The scoreboard and tactical map also fit themselves inside
the viewport.

`TerrainScale` calibrates the terrain against the map's world coordinates.
The supplied Field profile reflects the reference captures. Other maps
retain 1.0 unless a profile applies. Maps without a terrain texture keep
the marker grid.

## Verification

The August 2026 SDK compiled the overlay on Win64 and Win32. Win64 loaded
the menu map, Field and Multiplayer Test. The release runs exited normally.
The tests used real game processes with scripted input. They covered both
teams, vehicles, the optional score panel, timed votes, death, respawn,
spectating, pause and results. Both renderer choices and both terminal
options were exercised.

The 40v40 layout check used bots and local player records. A loopback
match tested chat replies while reading older messages, channel filters
and the 200-message history limit. Rare alerts, special unit counts,
a nine-map ballot and Survival wave data used controlled states. The
Survival test ran on a test level. An authored DEF map and live public
matches remain unverified.

Windowed checks included 640×460, 640×480, 1366×768 and 1920×1080, plus 16:10
and wide layouts at different HUD scales. The 2560×1440 check used a
render target inside a smaller window. Native fullscreen still needs
testing.

The offline SDK logged version and Discord connection failures. Some earlier
sessions also faulted in Discord after the game engine closed. Keep those
reports separate from Canvas script warnings when reviewing the game log.
