# Library Redesign (Planned)

## Goals
Fast scanning, clear navigation, stable performance on large libraries.

## Categories (only if backed by real data)
Songs, Albums, Artists, Playlists, Folders, Favorites, Recently Added/Played (as supported).

## UX Requirements
- Clear tabs/sections and search/filter/sort entry points.
- List/grid where appropriate; persist view mode if added.
- Empty/loading/error states per category.
- Current playing indication.
- Artwork placeholders and efficient image decoding.

## Performance
- Lazy lists, stable keys, no full rebuild on minor state changes.
- Avoid repeated metadata reads/sorts on every frame.

## Accessibility
- RTL/LTR, large font, semantic labels, contrast.

## Status
NOT STARTED.
