## 0.5.0: links work in whispers, and unsent words return

### New features

- **Item, spell and quest links work as in the chat window.** Pointing at a link in a conversation shows its tooltip, a click opens it, and Shift-click puts it in the chat you are typing.

### Bug fixes

- **A whisper to somebody who had logged off was lost.** When the game answers that no such player is online, your words now return to the reply box, unless you have typed something else since.
- **The unread number could be higher than the whispers that were left** after old ones had been removed at login.
- **Battle.net whispers received right after login could be filed below a newer one,** and an older answer of yours could mark the newer whisper as read.
- **Conversations removed for their age came back empty at login** while GuildWhispers was installed.
- **Sorting by name put Russian and accented letters in the wrong order.**
- **Choosing fewer days, or unticking "Always keep guild whispers", deleted old whispers at once.** They now go at the next login, so a wrong choice can be put right first.
- **A whisper was marked read while the interface was hidden** (Alt+Z or a cinematic) when its conversation was open.
- **The "Recruiting replies" tab disappeared once its replies were read** when GuildKeeper was not installed, and the list could stay on that view.
