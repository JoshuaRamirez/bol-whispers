# GuildKeeper Whispers

Every whisper in one slim window, one conversation per person, with views. World of Warcraft: Forever
(`_forever_`, Interface `16001`). A member of the GuildKeeper family: the folder is `GuildKeeper_Whispers` and it
needs GuildKeeper (`## Dependencies: GuildKeeper`), which the game loads first. Until 0.4.0 (2026-12-19) it was
BoL Whispers, in the folder `BoL_Whispers`, and stood alone; see "Coming from BoL Whispers" below. The guild lead,
2026-12-19: "regarding BoL whispers, it should be part of the guildkeeper family of addons."

The guild lead, 2026-11-27: "i want something slim that replaces wim, based on what i have for guild whispers what
about a generic one? what if i expand that and rename it to support any whispers with options to see just the guild
whispers", and "BoL Whispers: replaces GuildWhispers (keeps my conversations, Guild view default), includes
Battle.net". GuildWhispers' own origin, 2026-11-25: "something similar to wim, but just focused on the basics and
without their look."

## Using it

- **The minimap icon**, an envelope, sits on the minimap's edge from login (drag it around the edge). With something
  unread it carries the number and glows. Click it to open or close the window, right-click it for the settings; `/bolw` does the same, and so do `/bolwhispers` and `/gkw` (added in 0.4.0).
- **The views**, tabs across the top, each with its unread count: **All**, **Guild** (the default), **Recruiting**
  (replies to recruiting whispers; shown when GuildKeeper has recruiting switched on), **Friends**, **Others**,
  **Battle.net**. The view chosen is remembered. Someone in no guild sees All in place of an empty Guild view.
- **The list and the thread**: one row per person, newest first, with the name (sky blue with a count when unread),
  a bar down its left edge (sky blue unread, gold read but not yet answered, none once answered), the time, who they
  are (rank, "not in the guild now", recruiting reply, friend, Battle.net) and the last line. Click a row to read the
  conversation on the right; type under it and press Enter, or **Whisper**. A line you send appears when the server
  echoes it, so a whisper the game refused is never shown as said. **Shift-click a name** (in the list, over the
  thread, or at the start of their lines) to put it in the chat you are typing; not for a Battle.net friend.
- **Sort and filter**, the bar under the tabs: a **Sort by** dropdown (latest whisper, last they sent, last I sent,
  first whisper, join time (GuildKeeper's) or name) and beside it an **up / down arrow** that turns the order around
  for whichever field is picked, and stays when the field changes. Sorted by last I sent or last they sent, a
  conversation with none reads "Never" and sits at the bottom either way. The **Filter** dropdown searches the same
  fields (part of a name, or of a date or time such as `11-26` or `12:0`).
- **Fewer clicks**: after you send, the cursor stays in the reply box for the next line (Escape, or Enter on an empty
  box, gives the keys back; never in combat). Clicking a row shows the chat as it always has; turn on "Type straight
  into the reply box when I pick a conversation" in Settings to have the click put the cursor there too. In the reply box **Up** and **Down** move between
  conversations and **Tab** jumps to the next unread (also `/bolw next` and a key you can bind). Enter in the filter
  opens the first match; Escape empties it. With the pointer over a row, its tick or letter button marks it read or
  unread in one click. **Mark all read** (under Settings) reads every conversation the list shows, with **Undo**.
- **Who is online**: a dot beside every name (green online, yellow away, red busy, grey offline, faint grey unknown;
  its tip says more), **All | Online | Offline** at the start of the filter row with their counts, and in the open
  conversation a badge under the name ("Online - Guild - Elwynn Forest", "Offline - Guild - last seen 18 min ago"), a
  red notice over the reply box while they are offline, and a line when they come or go. From the guild roster, the
  friends list, the group, Battle.net friends, whispers and the game's "No player named..." and login notices; never a
  `/who`. Unknown (in no list, no recent whisper) is never shown as offline. See
  `Forever/Docs/bol-whispers/02-click-audit-and-presence.md`.
- **Answer the last whisper** with a key you bind in Key Bindings > AddOns > GuildKeeper Whispers (none is bound for you; a key bound before 0.4.0 stays bound), or
  `/bolw reply`: the window opens on the newest unread conversation with the answer box ready.
- **Settings** (the button in the window, `/bolw settings`, or Options > AddOns > GuildKeeper Whispers): a sound on a new
  whisper (off: the game plays its own), flash the game's icon when it is in the background (on), alert for recruiting
  replies too (off), hide the window in combat (on: it comes back after if it was open), keep whispers for 7, 14, 30
  (the default), 90 or 365 days or always, always keep guild whispers (on), and type straight into the reply box when
  you pick a conversation (off).
- **`/bolw diag`** says what drawing the window has cost since login: how many wheel ticks, list rebuilds, thread
  redraws and unread counts, each one's average and longest time, the conversations scanned, lines read and rows
  painted, and the slowest. `/bolw diag reset` starts the count again.

## What is kept, and what is not

- **Every whisper**, character and Battle.net, in and out, with three exceptions:
  - **Words the game hides from addons** (in some combat situations): their sender is hidden too; they are counted
    under the list, never kept. The chat window still has them.
  - **His recruiting whisper alone**: a whisper he sends to someone outside the guild that matches one of
    GuildKeeper's recruiting templates (or an older wording of one) is kept apart for three days, not listed. When
    the person writes back it becomes the first line of their conversation, in the Recruiting view.
  - **His welcome alone** (GuildWhispers 1.1.0's rule): a new member who has had only the welcome and the follow-up is
    kept but not listed until they write, or he says something else. Only what comes after his last welcome counts, so
    a recruit's "sure" from before they joined does not put them in the Guild view.
  With a GuildKeeper that has no recruiting or welcoming switched on, nothing counts as a pitch or a welcome, so
  nothing is hidden.
- **Guild**: a person on the roster when a whisper is filed, or now. Someone who leaves keeps their conversation,
  marked "not in the guild now".
- **Battle.net friends** are kept by BattleTag (the one name that lasts across sessions); the row shows the name the
  game shows. A whisper that arrives before the friends list has loaded waits in memory and is filed when it comes.
- **Bounded**: 100 lines a conversation; 1,500 conversations (those holding only his welcome go first, then the
  quietest outside the guild, then the quietest); lines older than the days setting go at login, except a guild
  conversation's while "Always keep guild whispers" is on. Saved in `GuildKeeperWhispersDB` (the file `SavedVariables/GuildKeeper_Whispers.lua`), one string a line. The fullest
  file stays far under what a saved file can hold (checked in the suite).

## Coming from BoL Whispers (before 0.4.0)

- **Nothing is lost.** The game keeps saved data in a file named after the addon's folder and loads it only for a
  folder of that name, so the old conversations are in `SavedVariables/BoL_Whispers.lua`. The release ships two
  folders: `GuildKeeper_Whispers` (the addon) and `BoL_Whispers`, now a stub that only loads that old file. At the
  first login with both, every conversation, recruiting whisper kept apart, setting and import mark is copied into
  `GuildKeeperWhispersDB`, once, and a line in chat says how many conversations and lines came across. The old file
  is never written.
- **After that** the entry "GuildKeeper Whispers: BoL Whispers (moved)" in the AddOns list can be switched off. Left
  on, it costs only the loading of the old file.
- **GuildKeeper is required.** Without GuildKeeper installed and enabled the game does not load GuildKeeper Whispers;
  the stub then says at login what to install, and the old conversations wait in their file.
- **Unchanged**: `/bolw`, `/bolwhispers`, the three key bindings (their names in the bindings file are the same, so
  bound keys stay bound), the five languages, and the `BoLWhispers` Lua global that GuildKeeper and GuildWhispers read.
- If the new folder ran for a while without the stub and already has conversations of its own, the old ones are
  merged in line by line (the same line once) and the new folder's settings stand.

## Coming from GuildWhispers and WIM

- **GuildWhispers**: install **GuildWhispers 1.2.1** with GuildKeeper Whispers and leave it enabled (1.2.0 does not
  know the new folder name and would show its own window beside this one). When GuildKeeper Whispers has loaded it
  steps aside (no button, no window, no `/gw`) and only carries its saved file, which the game loads only while
  GuildWhispers is enabled. GuildKeeper Whispers merges every conversation and line into its own on every login (the
  same line is never doubled), takes the sort, filter and window places once, and never writes to GuildWhispers'
  data. `/gw` opens GuildKeeper Whispers from then on. Taking GuildKeeper Whispers out brings GuildWhispers back with
  everything it had.
- **WIM**: while WIM is enabled, GuildKeeper Whispers brings over every WIM conversation where someone wrote (his own
  recruiting whispers with no answer stay behind) and says in chat that WIM is still running. Then turn WIM off.
  Whispers also show in the chat window, as the game shows them: GuildKeeper Whispers never changes the chat window
  (his answer, 2026-11-27: "dont hide it").

## Files

| File | Job |
| --- | --- |
| `Core.lua` | keys, lines, filing (character and Battle.net), pitches, bounds, days, sending |
| `Host.lua` | what it reads from GuildKeeper: welcome and pitch templates, the ledger, join times |
| `Sync.lua` | the keeping rules (keepDays, keepGuild) through GuildKeeper's courier sync; conversations are never synced |
| `Views.lua` | the six views, news, the list, the alert count |
| `Import.lua` | the old BoL_Whispers folder's saved data carried over once; GuildWhispers and WIM brought over |
| `UI.lua` | the minimap icon, the window, `/bolw`, the key bindings' names |
| `Settings.lua` | the settings page |
| `Events.lua` | the game's events |
| `Bindings.xml` | Key Bindings > AddOns |
| `Locales/` | English, German, Spanish, French, Russian |

## The check

`Tests/run.sh`: the Lua suite (`Tests/run.lua` on the fake client `Tests/stubs.lua`, must print its summary line;
with copies of his saved files at `~/.local/state/bol-whispers/rehearsal/` it rehearses the import on them), the
bytecode gate with its self-test (`Tests/globals.lua`), luacheck, selene and lua-language-server with no warning, then
the window in the real Blizzard UI in `wow-sim`, five scenes in five languages (`Tests/ui-sim.sh`; `BW_SKIP_UI_SIM=1`
skips it). Mutation sweep: `dotnet run --project Tools/cs/Mutate -- Forever/Addons/GuildKeeper_Whispers/Tests/mutants.json`
from the repository root (it refuses while the game runs; run it on a copy of the folder to sweep with the game open).
