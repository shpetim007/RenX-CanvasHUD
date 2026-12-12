# Canvas pause menu

Press Escape or Start during play. Standalone time pauses. A network match
continues on the server. The header shows the match and map. Open a page
by clicking its tab or moving focus with the directional keys. Unavailable
actions are dimmed and skipped during navigation.

| Page or action | Behavior |
| --- | --- |
| Scoreboard | Shows the same team rosters, totals and base status as the gameplay board. Use Page Up, Page Down, the wheel or the scrollbar for long teams. |
| How to Play | The guide has an overview and three enlarged panels. Click the guide or press Enter to cycle between them. Escape closes the enlarged view first. |
| Chat | Multiplayer history, channel tabs, recipient list, timestamps, wrapping, unread counts and a return to the latest messages |
| Vote | Opens the existing gameplay vote menu when server state, player eligibility and cooldown allow it |
| Suicide and Change Teams | Request confirmation before calling the controller. The server decides whether to accept the action. |
| Donate Credits | Shows eligible teammates, balances, amount entry and separate player, team and full-balance actions |
| Settings | Uses the [shared settings editor](main-menu.md#shared-settings) with its own Back, discard and display-test prompts |
| Resume or Results | Returns input to gameplay or to the post-match board |
| Exit | Asks for confirmation before disconnecting and returning to the main menu |

## Chat and donations

- Select **All**, **Team** or **Private**. Tab cycles channels. In Private,
  select a player or the host. The conversation is filtered by recipient.
  Enter starts editing or sends the message. Escape cancels the edit.
- The wheel scrolls the list under the pointer. Page keys move a screen at
  a time in history. When you scroll up, incoming messages and your own
  replies leave the top line in place. The unread count includes only
  messages in the selected channel. Click it or press End outside the
  editor to follow the newest messages again. If the line you are reading
  leaves the 200-message history, the oldest remaining line stays in view.
- Donations use other human members of the same team. Enter an amount and
  choose the recipient or team. The amount must be positive and within the
  available balance. Individual donations unlock two minutes after joining.
  Confirm the destination and amount before sending. A departed player
  invalidates the selection. The server enforces the final limits.

## Focus and match end

Close an active prompt or editor before leaving its page. Settings keeps
edits until you apply or discard them. Cancel is the initial choice for
leaving the match and requesting a team change. Resuming releases menu
focus, restores the gameplay cursor state and clears held actions.

At match end, pause returns to results. The ballot, awards and rosters
remain on the results board. Use the results chat there. Team changes,
suicide, regular votes and donations are unavailable after the match.

## Verification

- Tested standalone pause, resume, help, score scrolling, settings,
  delayed display rollback, cancelled actions and return to the main menu.
- Checked listen host, client, spectator and controlled end-of-match states.
  Two Win64 clients exchanged a private message. Verified the donation
  lockout, an individual donation, a team donation and cancelling the
  full-balance confirmation.
- Checked that Canvas opens without the GFx pause movie, that closing the
  menu restores movement and that a released input does not stay active.
  Repeated the pause test after switching to the original Scaleform UI.
- Controller checks used injected UE3 key events. A physical controller and
  live match transitions on a remote server remain useful acceptance checks.
