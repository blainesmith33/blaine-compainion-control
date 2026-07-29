# blAIne CompAInion Control

`blAIne CompAInion Control` is a dependency-free World of Warcraft 3.3.5a
addon for controlling the server-side `mod-compainion` module. It provides a
small, draggable Wrath-style panel with buttons for the module's verified
summon and dismiss commands.

## Milestone 0.1

Milestone 0.1 includes:

- A draggable control panel with **Summon**, **Dismiss**, and close buttons.
- Saved panel position and shown/hidden state.
- A **Current Settings** section showing the saved panel visibility, whether
  its position is default or customized, its saved anchor/offset, and the
  configured `.cs` and `.cd` commands.
- `/cai` commands for showing, hiding, toggling, and resetting the panel.
- No external libraries or addon dependencies.

This milestone does **not** implement authoritative companion state or
server-side setting synchronization. Button clicks only send commands; the
addon does not infer or display whether a companion is summoned, dismissed,
active, or in any particular role or behavior. A future server-to-addon
protocol is required before those values can be presented accurately.

## Requirements

- World of Warcraft 3.3.5a (`Interface: 30300`).
- An AzerothCore server with the working `mod-compainion` module.
- The server must recognize:
  - `.cs` to summon the companion.
  - `.cd` to dismiss the companion.

The addon sends these commands through the normal 3.3.5a chat API. The server
module remains responsible for command permissions, behavior, and results.

## Installation

1. Download or clone this repository.
2. Copy the inner `BlaineCompAInionControl` directory into the client's
   `Interface/AddOns` directory. Do not copy only the Lua and TOC files directly
   into `AddOns`.
3. Confirm the resulting layout is:

   ```text
   World of Warcraft/
   └── Interface/
       └── AddOns/
           └── BlaineCompAInionControl/
               ├── BlaineCompAInionControl.toc
               └── BlaineCompAInionControl.lua
   ```

4. Start or restart the client. At the character-selection screen, open
   **AddOns** and confirm **blAIne CompAInion Control** is enabled.

For development, the repository's inner addon directory may be symlinked into
`Interface/AddOns` instead of copied, if the local filesystem supports links.

## Usage

The panel is shown near the center of the screen on first use.

- **Summon** sends `.cs` to the server.
- **Dismiss** sends `.cd` to the server.
- The close button hides the panel.
- Drag the panel with the left mouse button to save a custom position.
- **Current Settings** is refreshed when the panel is moved, shown, hidden,
  toggled, or reset. It reports addon configuration only, not companion state.

### Slash commands

| Command | Behavior |
| --- | --- |
| `/cai` | Toggles the panel. |
| `/cai show` | Shows the panel. |
| `/cai hide` | Hides the panel. |
| `/cai toggle` | Toggles the panel. |
| `/cai reset` | Restores the default position and shows the panel. |
| `/cai help` | Prints concise command help. |

Panel position and visibility are stored in the
`BlaineCompAInionControlDB` SavedVariables table and persist through `/reload`
and logout.

## In-game test procedure

1. Install the addon using the directory layout above.
2. Log into the AzerothCore realm on a character permitted to use `.cs` and
   `.cd`.
3. Confirm the panel appears and its **Current Settings** section lists
   `Shown`, `Default`, `.cs`, and `.cd`.
4. Click **Summon** and confirm the server summons the companion.
5. Click **Dismiss** and confirm the server dismisses the companion.
6. Drag the panel, note that its position changes to `Customized`, then run
   `/reload`; confirm the panel returns at the saved position.
7. Run `/cai hide`, then `/reload`; confirm the panel remains hidden. Run
   `/cai show` to restore it.
8. Run `/cai`, `/cai toggle`, `/cai help`, and `/cai reset`; confirm each
   behaves as documented and reset reports the default position.
9. Confirm the panel never claims a companion state after either button is
   clicked.

## Development validation

Run:

```sh
./tools/validate.sh
```

The validator checks required TOC metadata, TOC load-order paths, Lua syntax
with LuaJIT (Lua 5.1-compatible) or `luac` when available, the installable
directory layout, and a small denylist of APIs associated with later WoW
clients. This complements, but does not replace, testing in an actual 3.3.5a
client.
