## 0.4.0: part of the GuildKeeper family

### New features

- **GuildKeeper Whispers is now a full member of the GuildKeeper family, and needs Blades of Law Core.** The addon's folder is now `GuildKeeper_Whispers`, beside the other GuildKeeper addons in the AddOns list. CurseForge now lists Blades of Law Core as required. If it is not installed after this update, install it from its own page: without it the game will not load GuildKeeper Whispers, and your saved conversations wait untouched until it can.
- **Your conversations and settings come with you.** This update also keeps a small "BoL Whispers (moved)" entry in the AddOns list. It only lets the game load your old saved whispers; the first time you log in, GuildKeeper Whispers copies every conversation and setting across and says so in chat. After that you can switch the "BoL Whispers (moved)" entry off. The key bindings keep their names, so the keys you bound should stay bound.
- **You can open the window with /gkw.** /bolw and /bolwhispers work as before.
- **You can show only the conversations with something unread.** The button over the list that read "Unread first" is now "Unread (N)": it lists only conversations with unread whispers, and N is how many. With "Unanswered (N)" also on, both conditions apply. To keep unread conversations at the top of the full list, use the new setting "Keep unread conversations at the top of the list" (on by default).

### Bug fixes

- **The "Unread first" button re-ordered the list instead of filtering it.** Pressing it moved unread conversations to the top and left every other conversation in the list. Now it shows only the unread ones, and the order of the list does not change.
