# Online Music Phase 03 Report — Jamendo Provider Foundation

## Status
- Phase: **03 — Jamendo Provider Integration & Foundation**
- Date: 2026-12-29
- Branch: `dsp-verification`
- Starting HEAD: `edbf29ca4b3b9f8612b8f328acc3d110ed81c905`
- Final HEAD: (see commit/push verification in final report)

## Owner-approved decisions respected
- Primary MVP provider candidate: Jamendo.
- Internet Archive: future secondary source only (not implemented).
- Streaming-only MVP direction; no downloads.
- No end-user auth/OAuth for MVP.
- No mainstream commercial catalogs.
- Existing Quran/Recitations screen preserved (not repurposed).
- Local Music Library remains independent.

## Jamendo permission/verification gate (official docs re-checked 2026-12-29)

| Capability | Status | Evidence / notes |
|---|---|---|
| Official API exists (v3.0) | VERIFIED AND PERMITTED | https://developer.jamendo.com/v3.0/docs |
| Client ID required | VERIFIED WITH RESTRICTIONS | Docs state `client_id` required; obtain via Jamendo devportal. No credential created/stored. |
| Track search (`/tracks/`, `search`, `namesearch`/filters) | VERIFIED AND PERMITTED | https://developer.jamendo.com/v3.0/tracks |
| Artist search (`/artists/`, `namesearch`) | VERIFIED AND PERMITTED | https://developer.jamendo.com/v3.0/artists |
| Album search (`/albums/`, `namesearch`) | VERIFIED AND PERMITTED | https://developer.jamendo.com/v3.0/albums |
| Metadata fields (title/artist/album/image/duration/license/shareurl) | VERIFIED AND PERMITTED | Track/artist/album docs. |
| Artwork URLs (`image`/`album_image`, `imagesize`) | VERIFIED AND PERMITTED | Track/album docs; must handle missing/broken URLs. |
| Pagination (`offset`/`limit`, max 200) | VERIFIED AND PERMITTED | Read method docs. |
| Audio stream URL field (`audio`, mp31/mp32/ogg/flac) | VERIFIED WITH RESTRICTIONS | Track API returns `audio` URL; terms/CC-license compliance required before product use. |
| Full-track streaming in third-party app | VERIFIED WITH RESTRICTIONS / OWNER CONFIRMATION REQUIRED | Technically exposed by API; allowed use depends on Jamendo API Terms + content CC license + app compliance (non-commercial use stated as free; commercial requires contacting Jamendo). Owner must confirm app use case/commercial status and attribution/UI compliance. |
| Download | NOT IMPLEMENTED (MVP) / RESTRICTED | `audiodownload_allowed` exists per track; API terms prohibit apps designed for offline/cache-content access. MVP excludes downloads. |
| End-user OAuth | NOT NEEDED FOR MVP | OAuth exists for user write methods; read/search does not require end-user auth. |
| Attribution / branding | VERIFIED WITH RESTRICTIONS | Terms require crediting Jamendo member as creator, crediting Jamendo as provider, backlink to content page on Jamendo; do not replicate Jamendo experience/look. |
| Commercial use | VERIFIED WITH RESTRICTIONS | Terms: free for non-commercial uses; other uses (incl. commercial) require contacting licensing@jamendo.com. **Owner must confirm A Music status.** |
| Egypt availability | UNKNOWN — OWNER MUST CONFIRM | No explicit geo restriction found in checked docs; not guaranteed. |
| Rate limits | UNKNOWN — OWNER MUST CONFIRM | Terms mention restrictions/limitations may be imposed; exact numeric limits not found in checked pages. |

## Implementation (foundation only)

### Files created
- `lib/online/domain/online_entities.dart` — provider-neutral models (`OnlineTrack/Artist/Album/SearchResult/PlaybackSource`, refs/capabilities).
- `lib/online/domain/online_errors.dart` — normalized `OnlineException`/`OnlineErrorKind`.
- `lib/online/domain/online_repository.dart` — provider contract.
- `lib/online/data/jamendo_config.dart` — config (HTTPS base URL, timeouts, limits, `--dart-define=JAMENDO_CLIENT_ID`).
- `lib/online/data/jamendo_api_client.dart` — HTTPS-only GET client, timeout, JSON/HTTP/header error normalization.
- `lib/online/data/jamendo_models.dart` — Jamendo DTO parsing/mapping with required-field/HTTPS URL validation.
- `lib/online/data/jamendo_provider.dart` — Jamendo provider (search tracks/artists/albums, pagination bounds, playback-source resolver gated by validation; capability `streamPlayback=false`).
- `lib/online/presentation/jamendo_search_screen.dart` — minimal search UI (track search only) with config-missing/loading/empty/error states; metadata/license/source shown; no playback action.
- `test/online/jamendo_provider_test.dart` — DTO parsing/mapping/guards/config/playback-source validation tests.

### Files modified
- `lib/online_music.dart` — minimal entry point button to open Jamendo search screen; existing Quran/recitations/browser behavior preserved.
- `docs/PROJECT_MASTER_PLAN/README.md` — index updated.
- `docs/PROJECT_MASTER_PLAN/IMPLEMENTATION_STATUS.md` — Phase 03 status added.

## Playback integration
- **Not enabled in UI/product flow.** No Media3/MediaSession/PlaybackService/MainActivity/player channel changes.
- `resolvePlaybackSource()` exists as a guarded foundation method (validates provider/HTTPS URL) but is not wired to playback and capability reports `streamPlayback=false`.
- Playback must remain blocked in product until owner confirms Jamendo terms/attribution/commercial compliance and approves enabling.

## Local Library isolation
- No changes to local library scan/search/sort/playlists/favorites/persistence.
- No changes to local `Track` model identity.
- Online IDs are namespaced `online:jamendo:<id>`.
- No online/local result mixing.

## Security
- HTTPS enforced for API base URL and accepted artwork/audio/source URLs.
- No client ID hardcoded; uses `--dart-define=JAMENDO_CLIENT_ID=`.
- No secrets logged.
- Missing-config state is safe (throws normalized missingConfiguration / UI shows message).
- Bounded timeouts and normalized errors.
- No downloads/offline caching implementation.

## Tests / checks
- `dart format` on touched Dart files: PASS (formatted; package-resolution warnings from missing flutter_lints in env).
- `dart analyze` on online domain/config files: PASS (`No issues found!`).
- `dart analyze` on files importing unresolved Flutter/http packages in this environment: NOT FULLY EXECUTABLE here (missing pub deps / Flutter SDK not installed); no source syntax errors observed by format/analyze where resolvable.
- `flutter test` / `flutter analyze`: NOT EXECUTED (Flutter SDK unavailable).
- `test/online/jamendo_provider_test.dart`: added, NOT EXECUTED (Flutter test runtime unavailable).
- `git diff --check`: PASS.

## Remaining owner actions
1. Confirm A Music Jamendo usage is non-commercial OR contact Jamendo licensing for commercial permission.
2. Register Jamendo app and provide client ID via `--dart-define=JAMENDO_CLIENT_ID=...` (do not commit).
3. Confirm attribution/UI requirements (credit Jamendo + artist, backlink to Jamendo content page) for any future playback-capable screen.
4. Confirm Egypt availability/rate-limit expectations.
5. Approve whether/when to enable streaming playback after compliance confirmation.

## Next recommended phase
- Phase 04 (owner-gated): add Jamendo client-id config documentation + compliant attribution/backlink UI + owner-confirmed streaming playback integration through existing `playQueue` path, with explicit sourceType/online metadata and no DSP/local-library changes. Keep Internet Archive for later.
