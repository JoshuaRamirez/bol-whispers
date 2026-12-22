## 0.4.1: whispers that were lost or cut are kept

### Bug fixes

- **A new person's whisper could be deleted as it arrived.** This happened when 1,500 conversations with guild members were already kept. A whisper that has just arrived is now never the one removed, and unread conversations are kept as long as the guild's.
- **Whispers with several item links lost their end.** They are now kept whole.
- **Old whispers of guild members, brought over from WIM, were removed at login.** The clean-up of old conversations now waits until the game has sent the guild roster.
- **Group and raid members with a surname were not shown as online.** Someone else with the same first name could be shown online instead. Both are correct now.
- **GuildPolls' automatic thank-you marked a whisper as read and answered.** The whisper now stays unread until you answer it. This needs the GuildPolls version that comes after 1.0.1.
- **The name filter was case-sensitive for Russian and accented letters.** It now finds a name however it is typed.
- **At 150% text size, the last row of the settings page extended below the page** in Spanish, French and Russian. It now fits.
