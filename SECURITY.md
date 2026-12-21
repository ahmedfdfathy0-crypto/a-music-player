# Security Policy

## Supported versions

Only the latest release line is supported. Version `2.x` is the current line;
older `0.x` builds receive no security updates.

## Reporting a vulnerability

Open a private report through GitHub's **Security → Report a vulnerability**
page of the repository:
<https://github.com/ahmedfdfathy0-crypto/a-music-player/security/advisories/new>

Please include the affected version, Android version, reproduction steps and,
if possible, a log. You can expect an initial answer within a few days. A
confirmed report is fixed in the next release and credited unless you ask
otherwise.

## Security design notes

- **Local-first**: music stays on the device. The app has no account and no
  cloud storage.
- **Network use is limited**: internet radio streams the user adds, lyrics
  search (lrclib.net over HTTPS), update check (GitHub over HTTPS), and the
  optional Wi-Fi remote control (local network only).
- **Wi-Fi remote**: the HTTP server requires a random per-session key that is
  part of the URL shown in the app. The link should be treated as a password.
- **Automation broadcasts** (`com.a.musicplayer.CONTROL`) are intentionally
  exported for Tasker/MacroDroid/adb use. They can only change playback and
  sound settings, never read or write user files.
- **Backups** are disabled (`allowBackup=false`); use the in-app export/import
  for settings and favorites.
- **Signing key** is not distributed with the source. Only the official APKs
  from the project's GitHub releases share the production signature.
- No application is "unhackable". This policy describes the implemented
  protections, not a guarantee.
