# Changelog

All notable changes to BoL Whispers are recorded here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versioning follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). The version is the release tag's
(`## Version: @project-version@`); 0.1.0 is the first CurseForge release, and builds before it are `0.1.0-build.N`.

## [Unreleased]

Candidate `0.1.0-build.1` ([`docs/releases/v0.1.0-build.1.md`](docs/releases/v0.1.0-build.1.md)) · Schema `1` · New addon: restart the game. · Suite: `207 passed, 0 failed`, static and bytecode gates clean, `630 simulator checks ok, 0 failed` in five languages, `58 of 58` mutants killed. Replaces GuildWhispers (install GuildWhispers
1.2.0 with it) and WIM.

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
