# Player Experience

## Scope
Now Playing, Mini Player, queue, playback controls, lyrics, seek, shuffle/repeat, favorites, artwork, metadata.

## Now Playing (implemented source baseline)
- Responsive artwork, clear metadata hierarchy, seek bar, main controls, secondary actions.
- Preserve all existing functional actions (no decorative dead controls).
- Progressive disclosure: essential controls visible; secondary in grouped area/menu.

## Mini Player (planned)
- Compact artwork/title/artist + play/pause/next.
- Tap opens Now Playing; swipe behavior only if already supported/safe.
- Must share same playback state (no duplicate controller).

## Queue / Lyrics / Secondary
- Queue accessible from Now Playing.
- Lyrics states: available/synced/plain/not found/unavailable (honest).
- Seek must not fight position updates during drag.

## Controls Contract
| Control | Requirement |
|---|---|
| Play/Pause | Real playback state, immediate feedback |
| Next/Previous | Existing queue logic, safe rapid-tap handling |
| Seek | Drag preview + commit seek, accurate timestamps |
| Shuffle/Repeat | Visible active state, persisted/restored as existing behavior |
| Favorite | Real persisted favorite state |

## Acceptance
- No feature loss vs previous Now Playing.
- 80%–140% font scale safe.
- Arabic/English RTL/LTR correct.
