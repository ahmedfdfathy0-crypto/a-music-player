# Online Music Product Decisions (Phase 02)

## Status
- Research date: 2026-12-29
- Purpose: owner decision support only (no implementation)

## 1. Existing `OnlineMusicScreen` (`lib/online_music.dart`)

Current reality (verified): screen is Quran recitations + browser shortcuts, not a general online music catalog.

### Option 1 — Keep existing screen, add separate Music Online screen
- Pros: zero regression risk; clear separation; preserves existing user feature.
- Cons: two "online" entries possible if named poorly.
- Complexity: low.

### Option 2 — Rename existing screen, then create dedicated Online Music screen
- Pros: navigation clarity ("Quran/Recitations" vs "Online Music").
- Cons: requires localization/nav string updates and UX review.
- Complexity: low-medium.

### Option 3 — Integrate into one redesigned Online section with categories
- Pros: one entry point.
- Cons: mixes very different content; higher UX/regression risk.
- Complexity: medium.

**Recommendation:** Option 2 (or Option 1 if minimal change preferred). Do not silently repurpose existing Quran screen.

## 2. Streaming vs Download

### Streaming-only (recommended for MVP)
- Search/play authorized streams; no permanent audio files.
- Temporary metadata/artwork cache only where permitted.
- Lower legal/storage complexity.

### Authorized downloads (later, only if explicitly permitted)
- Requires explicit provider permission, license terms, storage/expiration rules, DRM/account constraints.
- Not for copyrighted content without authorization.

**Recommendation:** Streaming-only MVP. No downloads until provider explicitly authorizes and owner approves.

## 3. Authentication Policy

### No-auth (recommended MVP)
- Best for low friction/privacy.
- Fits Jamendo/Internet Archive public catalog path (subject to limits).

### Optional auth
- Useful later for personalized features/favorites sync/provider account features.
- More complexity/token storage/security.

### Required auth
- Highest friction; only if provider requires it.

**Recommendation:** No-auth MVP; design optional auth adapter for future providers.

## 4. Multi-provider Architecture
- Keep provider-independent contracts from Phase 01.
- MVP may use one provider, but architecture must support multiple.
- Normalize metadata/errors/capabilities; isolate provider failures.

**Recommendation:** Single-provider MVP implementation behind multi-provider-ready interface.

## 5. Initial Feature Scope (proposed)
- Online search (tracks/artists/albums as supported).
- Results list + basic detail.
- Play authorized stream via existing player integration.
- Loading/empty/error/offline states.
- No accounts, no downloads, no background sync, no online favorites/playlists in MVP.

## Owner Decisions Needed
- Primary provider approval.
- Existing OnlineMusicScreen rename/placement.
- Streaming-only confirmation.
- No-auth confirmation.
