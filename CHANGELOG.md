# Changelog

All notable changes to GuildKeeper Whispers (BoL Whispers until 0.4.0) are recorded here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versioning follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). The version is the release tag's
(`## Version: @project-version@`); 0.1.0 is the first CurseForge release, and builds before it are `0.1.0-build.N`.

## [Unreleased]

Candidate `0.1.0-build.1` ([`docs/releases/v0.1.0-build.1.md`](docs/releases/v0.1.0-build.1.md)) · Schema `1` · New addon: restart the game. · Suite: `207 passed, 0 failed`, static and bytecode gates clean, `630 simulator checks ok, 0 failed` in five languages, `58 of 58` mutants killed. Replaces GuildWhispers (install GuildWhispers
1.2.0 with it) and WIM.

### Changed

- **The number on the minimap icon counts unread messages from people who are online**, and the icon glows only while
  it is above zero. It follows people coming and going, and drops someone known only from a whisper after ten minutes.
  The tooltip shows that figure and the unread total.
- **The Whispers button is now an icon on the minimap:** an envelope. Click opens or closes the window, right-click opens the settings, and dragging moves it around the edge.

### Added

- **Item, spell and quest links in a whisper work as in the chat window:** the pointer shows the tooltip, a click opens
  it, and Shift-click puts the link in the chat you are typing.
- **An item, spell or quest can be shift-clicked into the reply box** while you type there, as into the game's chat box.
- **A button back to the newest line** appears while you read further up in a conversation; it turns blue when a new
  whisper has come in below. Shift and the mouse wheel move a page at a time.

### Fixed

- A Latin American Spanish client (esMX) shows the Spanish text instead of English, with its own words where they differ.
- The minimap icon stood inside a square minimap near its corners, for example MelloUI's. It now follows the map's
  size and shape, and moves when the map is resized.
- With WIM beside this addon, a recruiting whisper answered while this addon was off could appear twice in the
  conversation.
- Every recruiting whisper made and threw away a list of all the recruiting whispers of the last three days. It no
  longer does, so recruiting leaves the game less to clean up.
- Undo after "Mark all read" made a conversation unread again that you had answered since.
- After an older version had met newer saved data, going back to the newer version left the addon doing nothing.
- Two whispers sent quickly to somebody who had just gone offline: only the second came back into the reply box. Now
  both do, in order, as far as one whisper holds them.
- **The tooltip of a presence dot follows its row.** After a turn of the mouse wheel it still named the person who had
  been on that row.
- **With WIM still switched on, every login brought back whispers that had been removed here,** and as many other
  conversations, unread ones too, went to make room. Only what WIM has gained since the last login is taken now, and a
  whisper both addons heard is kept once.
- **"From WIM: … conversations" was said at every login,** with a number that counted conversations nothing was added to.
- **Reading further up in a conversation, a new whisper threw you to its end.** The lines you are reading now stay put.
- **A whisper the game refused to send was lost** (it refuses addons during a boss encounter, for example). Your words
  stay in the reply box and a line in chat says so.
- **A reply with an item link was cut** when the link's hidden part passed 255 bytes.
- **With 1,500 conversations kept, the ones you had answered were removed first** and every unread one stayed, however old.
  An unread conversation is now kept before an answered one for a week; after that the quietest goes. On the guild
  lead's list, 1,122 unread replies had left room for 91 answered conversations.
- **Each whisper from somebody new sorted the whole full list** to remove one conversation, and left 252 KB of garbage.
  One pass finds it now (2 KB, nine times faster).
- **A whisper to somebody who had logged off was lost.** When the game answers that no such player is online, your words
  return to the reply box, unless you have typed something else since.
- **The unread number could be higher than the whispers that were left** after old ones had been removed at login.
- **Battle.net whispers received right after login** could be filed below a newer one, and an older answer of yours could
  mark the newer whisper as read.
- **Conversations removed for their age** came back empty at login while GuildWhispers was installed.
- **Sorting by name** put Russian and accented letters in the wrong order when their case differed.
- **Choosing fewer days, or unticking "Always keep guild whispers", deleted old whispers at once.** The tip says they go
  at login, and now they do: a wrong choice can be put right before anything is removed.
- **A whisper was marked read while the interface was hidden** (Alt+Z or a cinematic) when its conversation was open.
- **The "Recruiting replies" tab disappeared once its replies were read** when GuildKeeper was not installed, and the list
  could stay on that view without a tab to leave it by.
- **A new person's whisper was deleted as it arrived** when 1,500 guild conversations were already kept. A line just
  received is never the one removed, and unread conversations are kept as long as the guild's.
- **Whispers with several item links lost their end.** The stored text was cut at 255 bytes, counting the links' hidden
  part. Up to 1,280 bytes are kept now.
- **Imported WIM whispers of guild members older than 30 days were removed at login**, before the guild roster was
  known. The clean-up now waits for the roster.
- **Party and raid members with a surname were shown as not online**, or someone with the same first name was shown
  online instead.
- **GuildPolls' automatic thank-you marked a whisper as read and answered.** It stays unread and unanswered now.
- **The name filter was case-sensitive for Russian and accented letters.**
- **The last row of the settings page extended below the page** at 150% text size in Spanish, French and Russian.
- Lines of the same second keep their order when a recruiting message is followed by a reply.

### Added

- **What's new after an update** (2026-12-09, 0.3.0): with GuildKeeper installed, BoL Whispers registers its notes
  for this release with GuildKeeper's "what's new" window (the same "New in BoL Whispers 0.3.0" window every
  GuildKeeper addon shows), once per account, never in combat, never on a first install; `/bolw new` (or
  `/gk new whispers`) shows it again. Five languages. Without GuildKeeper nothing is registered or shown, and
  `/bolw new` says the window comes with GuildKeeper. The version and the lines are the release's (Host.lua).
- **Shift-click a name** (2026-12-02): in the list, over the thread and at the start of their lines, shift-click puts
  the name in the chat you are typing (this window's reply box when you are typing there, else the game's open chat
  box; with none open, a line says to open one). A plain click does what it did. Not for a Battle.net friend, whose
  shown name is the game's protected string. No /who is sent.

### Changed

- **A member of the GuildKeeper family** (2026-12-19, 0.4.0; his words: "regarding BoL whispers, it should be part of
  the guildkeeper family of addons"). What changed, and what did not:
  - **The folder is `GuildKeeper_Whispers`** and the addon is GuildKeeper Whispers everywhere (the title and the
    `## Group: GuildKeeper` line already said so). The saved table is `GuildKeeperWhispersDB`, in
    `SavedVariables/GuildKeeper_Whispers.lua`.
  - **GuildKeeper is required** (`## Dependencies: GuildKeeper`; the CurseForge project names Blades of Law Core as a
    required dependency). Until now it stood alone with GuildKeeper optional. Someone who has no GuildKeeper, or has
    it switched off, no longer gets the whisper window until GuildKeeper is installed and enabled; their
    conversations wait untouched in the old file and are carried across then. It switches no GuildKeeper feature on
    and holds its own code, so it carries no `## X-GuildKeeper-Core`.
  - **Saved data is carried across once.** The game loads a saved file only for a folder of the file's name, so the
    release ships a second folder, `BoL_Whispers`, now a stub that only declares `BoLWhispersDB` (its `Moved.lua`).
    It loads first (`## OptionalDeps`), and `Import.FromOldFolder` copies every conversation, pitch, setting and
    import mark into the new table, marks it (`db.carried`), and says in chat how many conversations and lines came
    across. With a table of its own already, the old conversations are merged in line by line, the old folder's
    settings are taken, and of the two keeping rules the one that keeps more stands, so the merge expires nothing. The old table is never written. Afterwards the stub's entry in the AddOns list can be switched off.
  - **Unchanged**: `/bolw` and `/bolwhispers`; the three key bindings, whose names (`BOLWHISPERS_REPLY`,
    `BOLWHISPERS_TOGGLE`, `BOLWHISPERS_NEXT`) are what the game saves a bound key under, so bound keys stay bound; the
    `BoLWhispers` Lua global that GuildKeeper's whisper window and GuildWhispers read; the five languages.
  - **Added**: `/gkw`, the family's spelling of the command.
  - **The "what's new" key** is `GuildKeeper_Whispers` (it was `BoL_Whispers`), so GuildKeeper holds the seen version
    under the new name; the 0.4.0 notes show once after the update either way, being a new version.
  - **The Sync page** lists the keeping rules under "GuildKeeper Whispers" (the feature id `whispers.retention` is
    the same, so guildmates on 0.3.x and 0.4.0 still share it).
  - GuildWhispers 1.2.1 recognises the new folder; 1.2.0 does not and would not step aside.
- **Unread and Unanswered are both filters** (2026-12-19, his words: "these are supposed to be filters, not
  sorters"): the button over the list that read "Unread first" and re-ordered the list is now **Unread (N)**, and
  shows only conversations with something unread; N is how many one click lists. With **Unanswered (N)** also on,
  both conditions apply. Neither button changes the order, and neither is remembered after a reload. The
  conversation you open stays listed while it is open, though opening it reads it; it leaves when you pick another.
  An empty list says "No unread whispers." The order switch the button used to be is on the settings page: **Keep
  unread conversations at the top of the list** (on by default, your saved choice kept). Five languages.
- **Lighter on a large guild, again** (2026-12-18, 0.3.4): each guild roster update still built a presence record for all
  900 members, with the window closed or open, although the addon draws and tracks presence only for people it has a
  conversation with. The record is now built only for them (a member is still known as a member for everybody), a
  conversation begun after a read gets its record at once from the row that read saw, and the table of members is
  emptied and filled again instead of made new. In a replay with 900 members, 30 updates cost 28.6 ms and 1,451 KB
  before and 5.9 ms and 55 KB after with 20 conversations; 28.8 ms and 1,451 KB before, 7.7 ms and 122 KB after with
  100 conversations; 29.0 ms before and 17 ms after with 400. One difference: for someone with no conversation the
  addon no longer remembers that they were seen online earlier this session, so a conversation begun with them later
  shows "last seen" from the roster's own time (whole hours) until they next change. A differential test over 2,400
  updates with conversations coming and going holds everything the window shows to the 0.3.3 algorithm
  (`Tests/roster-read-load.lua`).

- **Lighter with the window open** (2026-12-18, 0.3.3): with the window open, each guild roster update rebuilt the
  whole conversation list and drew it again whatever had changed. It now does so only when the first roster arrives,
  or when a person with a conversation joined, left, was renamed, changed rank, was first marked as the guild's, or
  moved in presence (online, offline, away, zone). In a replay with 900 members, 30 updates cost 36.7 ms and 5.8 MB
  with 100 conversations, and 228 ms and 52 MB with 1,500, before; 28 ms and 2.1 MB, and 43 ms and 3.7 MB, after.
  Ages and times in the rows that depend only on the clock are drawn at the next redraw (a whisper, a click, a change
  of someone you talk to) rather than at every roster update. A differential test over 1,800 random updates checks that
  what the window shows is never left stale by the skip (`Tests/roster-redraw-load.lua`).

- **Lighter on a large guild** (2026-12-18, 0.3.2): each guild roster update read all members again, working out every
  short name twice and making two tables for each member, with the window closed. Names are now remembered (up to 4,096),
  and a member or presence record that has not changed is reused, as is the state worked out from it. In a replay with
  900 members, 30 updates took 49 ms and made 11.2 MB of garbage before, and 25 ms and 1.5 MB after (one unchanged
  update: 372 KB before, 48 KB after). Members, records, states, signatures and moved keys are exactly what 0.3.1
  gave (`Tests/roster-read-load.lua`, a differential test over 2,400 random updates).

- **Named GuildKeeper Whispers in game** (2026-12-10, 0.3.1): the .toc title, whisper window header, settings page,
  key bindings header and what's new registration now read `GuildKeeper Whispers` across all five languages so every
  guild addon appears under the GuildKeeper name, while the folder name, saved variables and `/bolw` commands stay
  unchanged.

- **Listed under GuildKeeper** (2026-12-06, 0.2.2): the .toc says `## Group: GuildKeeper`, so the game's AddOns list
  shows BoL Whispers under GuildKeeper with the guild's other addons. Without GuildKeeper the list shows it on its own
  (the client puts an addon whose group is missing at the top level); it still loads alone either way.

- **Unread is sky blue** (2026-12-02): an unread row's bar, name and count, the tabs' counts and the button's glow
  are sky blue; a read row not yet answered has a gold bar and a white name; read and answered has no bar. The
  selected row is a neutral band, so it never reads as either. (They were the other way round: gold unread, blue
  unanswered, and a gold selection.)

- **Dropdowns and a sort direction toggler** (2026-12-01): Sort by and Filter are dropdowns again (an arrow, and a
  titled list with the current choice marked; Sort by also offers Descending / Ascending); **Last I sent** and **Last
  they sent** by name; a square **up / down arrow** turns the order around for any field and is kept when the field
  changes; a row with no time for the sort reads "Never" and sits last in both directions. Design rounds:
  `Forever/Docs/bol-whispers/03-abstract-ux-taxonomy-and-layout-2026-12-01.md`.
- **Who is online** (2026-11-30): a presence dot beside every name with a tip; **All | Online | Offline** with
  counts; in the open conversation a status badge, a notice over the reply box while they are offline, and a line when
  they come or go (this session only, never saved). Read from the guild roster, friends, group, Battle.net friends,
  whispers and the game's own notices; never a `/who`.
- **Fewer clicks** (2026-11-30): the cursor stays in the reply box after sending; picking a conversation shows the chat
  as before, and a setting (off by default) also puts the cursor in the reply box;
  Up / Down / Tab in the reply box; Enter in the filter opens the first match and Escape empties it; one-click read or
  unread on a row; **Mark all read** with **Undo**; `/bolw next` and its key binding. Before and after: `Forever/Docs/bol-whispers/02-click-audit-and-presence.md`.
- **Every whisper in one window**, one conversation per person, character and Battle.net, in and out.
- **Views**: All, Guild (the default), Recruiting replies (with GuildKeeper), Friends, Others and
  Battle.net, each with its unread count.
- **The alert**: the button counts unread whispers and glows; the game's icon flashes when it is in the background; a
  sound if you want one. Recruiting replies count only on their own tab unless you ask for them.
- **Hidden in combat**, back when combat ends.
- **A key to answer the last whisper** (Key Bindings > AddOns), and `/bolw reply`.
- **History kept for a set number of days** (30 by default); guild conversations kept by count.
- **GuildWhispers' sort, filter, answering on the server's echo, hidden-sender count and welcome rule**, kept.
- **His GuildWhispers conversations and WIM's answered conversations brought over**, losslessly, every login while
  those addons are enabled; their own data is never written.
- **A settings page** in the game's Settings.
- Five languages: English, German, Spanish, French, Russian.
- **`/bolw diag`**: what drawing the window costs (wheel ticks, list rebuilds, thread redraws, unread counts, their
  times, and the work done), and `/bolw diag reset`.

### Fixed

- **Error when a party member's away flag is hidden** (2026-11-30): in a group, in an instance or combat, the
  window raised "attempt to perform boolean test on a secret boolean value" (Core.lua:587) every time the group
  changed. Every answer the game can hide (away, busy, connected, level, zone, rank, names, counts, Battle.net fields,
  a whisper's GUID) is now dropped before it is tested; someone whose online state is hidden is never called
  offline. `/reload` picks it up.
- **Scrolling the names on the left lagged badly with many conversations.** Each turn of the wheel rebuilt and
  sorted the whole list twice, read every line of every conversation, and redrew the open thread, jumping it back
  to its newest line. A turn now only moves the ten rows (on a copy of a real 1,058-conversation file, 6 to 8 ms a
  tick before, under 0.03 ms after); a redraw with nothing new no longer redraws the thread, so where you scrolled
  it to stays put.
