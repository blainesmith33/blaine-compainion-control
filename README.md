# blAIne CompAInion Control

`blAIne CompAInion Control` is a dependency-free World of Warcraft 3.3.5a
addon for controlling the server-side `mod-compainion` module. It provides a
draggable Wrath-style panel with macro-backed buttons for every action verified
by the server-module command audit.

## Milestone 0.2

Milestone 0.2 includes:

- Action buttons for **Summon**, **Dismiss**, **Attack**, **Follow**,
  **Passive**, **Defensive**, and **Aggressive**.
- Normal clicks send the corresponding verified server command.
- Dragging an action button places its addon-managed macro on the cursor so it
  can be dropped onto a Blizzard action bar.
- Safe macro provisioning with reuse, name/body collision protection, account
  and character slot handling, slot-exhaustion reporting, and combat deferral.
- Saved panel position and shown/hidden state.
- A **Current Settings** section showing the saved panel visibility, whether
  its position is default or customized, its saved anchor/offset, and the
  configured `.cs` and `.cd` commands and managed-macro readiness.
- `/cai` commands for showing, hiding, toggling, resetting, and retrying macro
  provisioning.
- No external libraries or addon dependencies.

This milestone does **not** implement authoritative companion state or
server-side setting synchronization. Button clicks only send commands; the
addon does not infer or display whether a companion is summoned, dismissed,
active, or in any particular role or behavior. A future server-to-addon
protocol is required before those values can be presented accurately.

## Requirements

- World of Warcraft 3.3.5a (`Interface: 30300`).
- An AzerothCore server with the working `mod-compainion` module.
- A server-module version that recognizes the audited action commands listed
  below.

The addon sends these commands through the normal 3.3.5a chat API. The server
module remains responsible for command permissions, behavior, and results.

### Audited action set

| Button | Server command |
| --- | --- |
| Summon | `.cs` |
| Dismiss | `.cd` |
| Attack | `.compainion attack` |
| Follow | `.compainion follow` |
| Passive | `.compainion stance passive` |
| Defensive | `.compainion stance defensive` |
| Aggressive | `.compainion stance aggressive` |

`.compainion summon` and `.compainion dismiss` are longer aliases for `.cs`
and `.cd`, not separate actions. The bare `.compainion` and
`.compainion stance` commands and the `.compainion role` and
`.compainion profile` commands only report information, so the addon does not
misrepresent them as action buttons.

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

- Click any action button to send the exact command in the audited-action table.
- Drag any action button to pick up its corresponding managed macro, then drop
  the cursor onto a Blizzard action-bar slot.
- The close button hides the panel.
- Drag the panel with the left mouse button to save a custom position.
- **Current Settings** is refreshed when the panel is moved, shown, hidden,
  toggled, or reset and when macro availability changes. It reports addon
  configuration only, not companion state.

### Managed macro behavior

Managed macro names begin with `bCAI:` and their bodies carry a `bCAI`
signature. At login, the addon:

1. Reuses matching addon-managed macros.
2. Creates missing macros in account slots where possible.
3. Falls back to character-specific slots when account slots are full.
4. Chooses a different managed name if the intended name belongs to an
   unrelated macro.
5. Reports when both macro pools are exhausted.

The addon never calls `EditMacro` and never overwrites an existing macro.
Macro creation and cursor pickup are blocked during combat; deferred creation
is retried after combat. Normal action-button clicks continue to work when
macro slots are full because clicking does not require a saved macro.

### Slash commands

| Command | Behavior |
| --- | --- |
| `/cai` | Toggles the panel. |
| `/cai show` | Shows the panel. |
| `/cai hide` | Hides the panel. |
| `/cai toggle` | Toggles the panel. |
| `/cai reset` | Restores the default position and shows the panel. |
| `/cai macros` | Retries creation of any missing managed macros. |
| `/cai help` | Prints concise command help. |

Panel position and visibility are stored in the
`BlaineCompAInionControlDB` SavedVariables table and persist through `/reload`
and logout. The same table records managed macro names so the addon can safely
find and reuse them.

## In-game test procedure

1. Install the addon using the directory layout above.
2. Log into the AzerothCore realm on a character permitted to use the audited
   `mod-compainion` commands.
3. Confirm the panel appears and its **Current Settings** section lists
   `Shown`, `Default`, `.cs`, `.cd`, and `7/7 ready`.
4. Click **Summon**, **Dismiss**, **Attack**, **Follow**, **Passive**,
   **Defensive**, and **Aggressive** in appropriate circumstances and confirm
   the server performs or responds to each exact audited action.
5. Drag each action button to an empty Blizzard action-bar slot and confirm its
   macro is placed there. Click the resulting action-bar macro and confirm it
   sends the same command.
6. Open `/macro` and confirm the seven `bCAI:` macros exist. Reload and confirm
   the addon reuses them rather than creating duplicates.
7. Drag the panel, note that its position changes to `Customized`, then run
   `/reload`; confirm the panel returns at the saved position.
8. Run `/cai hide`, then `/reload`; confirm the panel remains hidden. Run
   `/cai show` to restore it.
9. Run `/cai`, `/cai toggle`, `/cai macros`, `/cai help`, and `/cai reset`;
   confirm each behaves as documented.
10. During combat, confirm normal action clicks work but dragging reports that
    macro pickup/provisioning is unavailable.
11. Confirm the panel never claims companion state or stance based only on a
    button click.

## Development validation

Run:

```sh
./tools/validate.sh
```

The validator checks required TOC metadata, TOC load-order paths, the exact
audited action command set, Lua syntax with LuaJIT (Lua 5.1-compatible) or
`luac` when available, the installable directory layout, macro-safety API use,
and a small denylist of APIs associated with later WoW clients. Its mocked WoW
API smoke test covers managed-macro reuse, collision preservation, combat
deferral, drag pickup, and exhausted macro slots. This complements, but does
not replace, testing in an actual 3.3.5a client.
