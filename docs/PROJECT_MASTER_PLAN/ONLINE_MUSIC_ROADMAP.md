# Online Music — Roadmap

## Phase 01 — Architecture/System Design/Foundation (this phase)
- Audit existing architecture (done, docs).
- Define provider contract, data models, playback integration boundaries, caching/security rules.
- No provider integration, no streaming implementation, no DSP/local-library behavior changes.

## Phase 02 — Provider Selection & Integration (future, owner-approved)
- Select **officially supported/permitted** provider(s) only.
- Verify terms/licensing/regions/rate limits/auth/download rules.
- Implement first provider adapter behind contract.
- Add config/secrets handling (no secrets in repo).

## Phase 03 — Online Search
- Search UI + debounced/cancellable requests.
- Tracks/artists/albums results with provider identity.
- Loading/empty/error/offline/rate-limit states.
- Pagination where supported.

## Phase 04 — Discovery
- Provider-supported featured/new/popular content only.
- Cache and stale-response protection.

## Phase 05 — Online Playback
- Resolve permitted playback source at play time.
- Integrate with existing player channel/MediaSession/Now Playing/Mini Player/Music Island.
- Queue integration with explicit online/local source type.
- No DSP changes.

## Phase 06 — Online Details
- Artist/album/track details pages.
- Navigation and artwork.

## Phase 07 — Online Favorites & Playlists (separate from local)
- New namespaced persistence.
- No mixing with local MediaStore IDs.

## Phase 08 — Reliability & Optimization
- Caching, retries/backoff, connectivity handling.
- Performance/accessibility/RTL/device tests.

## Open Decisions (owner approval needed)
- Which provider(s) are legally/technically approved for A Music.
- Whether online playback is stream-only or includes provider-authorized downloads.
- Product positioning of existing `OnlineMusicScreen` (Quran/recitations/browser) vs new Online Music catalog.
- Authentication/account requirements (prefer none unless required).
