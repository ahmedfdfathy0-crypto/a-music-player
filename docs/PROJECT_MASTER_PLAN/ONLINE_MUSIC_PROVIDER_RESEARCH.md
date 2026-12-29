# Online Music Provider Research (Phase 02)

## Status
- Phase: **02 — Provider Research, Evaluation & Approval**
- Type: **Research/evaluation only** (no implementation)
- Research date: **2026-12-29** (official docs checked via web fetch)
- Baseline: `49e22569376174677d7877028d6ca2dca82dbeb3` (`dsp-verification`)

## Scope / Rules
- Official documentation and official terms were used where available.
- No provider was integrated. No credentials created. No code/deps changed.
- Any claim not directly supported by checked official source is marked **UNVERIFIED — OWNER MUST CONFIRM**.

## Providers Investigated
Spotify, YouTube (YouTube Data API / YouTube API Services), Deezer, SoundCloud, Jamendo, Internet Archive, Audiomack (limited: official public API evidence insufficient). Also considered "open/licensed catalogs" class.

## Evidence Sources (checked)
| Provider | Official source | Notes | Date checked |
|---|---|---|---|
| Spotify Web API | https://developer.spotify.com/documentation/web-api | Metadata/search/control concepts; access tiers/rate limits/policy links | 2026-12-29 |
| Spotify Developer Terms | https://developer.spotify.com/terms | Binding terms; restrictions on use/content/AI/training/caching/branding | 2026-12-29 |
| Spotify Developer Policy | https://developer.spotify.com/policy (linked from docs) | Must be reviewed before any implementation | 2026-12-29 |
| YouTube API Services Terms | https://developers.google.com/youtube/terms/api-services-terms-of-service | Strict API terms; compliance/branding/limited use; no unauthorized access/use | 2026-12-29 |
| YouTube Developer Policies | https://developers.google.com/youtube/terms/developer-policies | Must review for playback/UI/restrictions (**UNVERIFIED details not fully fetched**) | 2026-12-29 |
| Deezer API | https://developers.deezer.com/api | Landing page confirms API exists but detailed capabilities/terms not fully exposed in fetched page | 2026-12-29 |
| SoundCloud API Guide | https://developers.soundcloud.com/docs/api/guide | Official API auth/search/stream/upload/terms links; OAuth/stream URL behavior | 2026-12-29 |
| Jamendo API docs | https://developer.jamendo.com/v3.0/docs | Official REST-like API, read methods, OAuth for write/user features, terms link | 2026-12-29 |
| Internet Archive Developer APIs | https://archive.org/developers/index-apis.html | Official metadata/search/item APIs; content licenses vary by item | 2026-12-29 |

## Comparison Table

| Provider | Official API | Track Search | Artist Search | Album Search | Full Playback | Preview | Android Support | Egypt Availability | Authentication | Cost | Licensing Restrictions |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Spotify | YES | YES (Web API) | YES | YES | LIMITED / NOT APPLICABLE via Media3 direct | LIMITED/UNKNOWN | LIMITED (official SDK constraints; no direct Media3 stream URL) | UNKNOWN | YES (OAuth/app setup) | Dev free tier limits; end-user Premium likely for playback (**UNVERIFIED — OWNER MUST CONFIRM**) | HIGH: strict developer terms/policy, branding, no extraction/caching/training, commercial restrictions |
| YouTube Data API | YES | YES (videos/metadata) | LIMITED (channels) | LIMITED (playlists) | NO (not authorized as plain audio stream for custom player) | N/A | LIMITED (official embed/SDK patterns; not ExoPlayer direct audio extraction) | UNKNOWN | YES (API key/OAuth depending) | API quota-based; user cost N/A | VERY HIGH: YouTube API Services Terms/Developer Policies; no unauthorized separation/access/circumvention |
| Deezer | YES (exists) | LIKELY YES | LIKELY YES | LIKELY YES | UNKNOWN/LIMITED | LIKELY 30s previews (**UNVERIFIED**) | UNKNOWN | UNKNOWN | LIKELY required for some features | UNKNOWN | UNKNOWN/RESTRICTIVE — must confirm official terms |
| SoundCloud | YES | YES | YES (users) | LIMITED (playlists/sets) | LIMITED (authorized stream endpoints; track availability/rights/geo restrictions) | PARTIAL (depends on track/access) | YES for API integration; playback via stream URLs/official rules | UNKNOWN | YES (OAuth client id/secret) | Dev registration; app approval/rate limits apply | HIGH: Terms of Use, attribution, no misuse, track access may be blocked/private/geo-limited |
| Jamendo | YES | YES | YES | YES | YES for Jamendo catalog where permitted by API/terms/licensing | N/A | YES (HTTP API) | LIKELY global (**UNVERIFIED**) | API client id; OAuth for user/write features | Free API tier (**UNVERIFIED limits**) | MEDIUM: must follow Jamendo API Terms/licensing/attribution; catalog is independent/Creative Commons style, not mainstream commercial catalog |
| Internet Archive | YES | YES (metadata/search) | LIMITED (metadata) | LIMITED (metadata) | LIMITED (item-dependent; direct files when permitted) | N/A | YES (HTTP APIs) | LIKELY global (**UNVERIFIED**) | NO for public read (generally) | Free | MEDIUM/HIGH VARIABILITY: per-item license/rights vary; must verify each item/collection rights |
| Audiomack | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | INSUFFICIENT INFORMATION — official public API terms not verified |

## Provider Notes

### Spotify
- **Confirmed:** Official Web API for metadata/catalog/user/playlist operations; developer terms apply.
- **Playback reality:** Spotify content playback is tightly controlled by Spotify terms/policies and usually requires official Spotify playback mechanisms and authorized user context. Direct audio extraction/Media3 stream URLs are not an approved path. **UNVERIFIED — OWNER MUST CONFIRM** exact current mobile playback SDK status for this use case.
- **Fit for A Music current Media3 architecture:** LOW for full in-app streaming.

### YouTube Data API
- **Confirmed:** Official API exists but governed by YouTube API Services Terms/Developer Policies.
- **Playback reality:** Not suitable as plain background-audio music catalog playback in custom player without strict compliance; API data/use restrictions are significant. **No direct audio extraction/circumvention.**
- **Fit:** NO for planned Media3 music streaming architecture.

### Deezer
- **Confirmed:** Developer API portal exists.
- **Unverified:** current playback/SDK/territory/terms for third-party Android full playback. Treat as INSUFFICIENT INFORMATION until official terms/docs reviewed in detail.

### SoundCloud
- **Confirmed:** Official API with OAuth, search, tracks/playlists, stream URL resolution, access restrictions (`playable/preview/blocked`), rate limits, terms.
- **Playback reality:** possible only within SoundCloud API terms and available stream permissions; tracks may be blocked/geo/private/preview-only. Requires app registration/credentials and careful attribution/UX compliance.
- **Fit:** MEDIUM technically, HIGH policy/product risk.

### Jamendo
- **Confirmed:** Official API with tracks/artists/albums/playlists/radios/stream/file endpoints; OAuth for user features.
- **Playback reality:** technically straightforward over HTTPS; catalog is independent music (not mainstream commercial hits). Licensing/terms must be followed.
- **Fit:** HIGH for a legal no-mainstream-catalog online mode / discovery.

### Internet Archive
- **Confirmed:** Official metadata/search/download APIs.
- **Playback reality:** playable when item media file is publicly accessible and rights permit; metadata quality inconsistent; not a curated music service.
- **Fit:** MEDIUM for public-domain/authorized collections only.

## Missing Information / Unverified
- Spotify: exact current Android playback SDK availability/policy for third-party full-track playback in Egypt. **UNVERIFIED — OWNER MUST CONFIRM**.
- Deezer: official terms, playback rights, Android SDK, Egypt availability. **UNVERIFIED — OWNER MUST CONFIRM**.
- SoundCloud: commercial use terms, Egypt-specific availability/restrictions, long-term stream URL stability. **UNVERIFIED — OWNER MUST CONFIRM**.
- Jamendo: complete API terms/commercial attribution details/rate limits. **UNVERIFIED — OWNER MUST CONFIRM**.
- Internet Archive: per-item rights for any curated collection. **UNVERIFIED — OWNER MUST CONFIRM**.
- Audiomack: no official public API evidence found in this pass. **UNVERIFIED — OWNER MUST CONFIRM**.
