## 0.5.1: answered conversations are kept

### Bug fixes

- **When the list was full, the conversations you had answered were removed first,** and unread ones stayed however old they were. An unread conversation is now protected for a week. After that, the one that has been quiet longest goes first. Guild conversations keep their protection.
- **Each whisper from somebody new did needless work when the list was full.** It now takes about a ninth of the time.
