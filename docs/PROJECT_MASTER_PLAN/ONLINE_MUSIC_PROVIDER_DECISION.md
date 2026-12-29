# Online Music Provider Decision (Phase 02)

## Status
- Research date: 2026-12-29
- Decision state: **OWNER APPROVAL REQUIRED**
- No provider implemented.

## Decision Matrix

| Provider | Recommendation | Reason |
|---|---|---|
| Jamendo | RECOMMENDED (Phase 02 candidate) | Official API, clear music catalog endpoints, HTTPS, technically compatible with existing Media3 URI playback; suitable for legal independent-music discovery. Not mainstream catalog. |
| Internet Archive | CONDITIONALLY RECOMMENDED (curated collections only) | Official APIs and accessible media possible, but per-item rights/metadata quality vary; needs curated collection policy. |
| SoundCloud | CONDITIONALLY RECOMMENDED (metadata/authorized stream only, after terms review) | Official API/search/streams exist, but access/auth/rate limits/track restrictions/attribution/terms make it risky as primary. |
| Spotify | NOT RECOMMENDED for Phase 03 full playback | Strong metadata API but playback is controlled by Spotify terms/official mechanisms; not compatible with direct Media3 custom-player streaming approach. |
| YouTube Data API | NOT RECOMMENDED | API terms/policies make it unsuitable for custom audio-music playback use; no extraction/circumvention. |
| Deezer | INSUFFICIENT INFORMATION | API exists but playback/terms/SDK/Egypt details not fully verified. |
| Audiomack | INSUFFICIENT INFORMATION | No official public API evidence verified. |

## Best Candidates (evidence-based)
1. **Best primary provider candidate (legal/technical MVP): Jamendo** — for independent/open catalog search + stream/playback metadata.
2. **Best secondary provider candidate: Internet Archive (curated public/authorized audio collections)**.
3. **Best option for legally permitted full playback:** Jamendo (within Jamendo API terms/licensing). **UNVERIFIED — OWNER MUST CONFIRM** commercial/attribution specifics.
4. **Best option for metadata and discovery (mainstream): Spotify** (metadata/search only, no unapproved playback).
5. **Best option for no-auth experience:** Jamendo/Internet Archive public endpoints (subject to limits/terms). **UNVERIFIED — OWNER MUST CONFIRM**.
6. **Best option for Egyptian market (safe MVP):** Jamendo/Internet Archive public catalogs; mainstream Egyptian/global commercial catalogs require official agreements/provider SDKs/rights.
7. **Biggest technical risk:** assuming a provider gives direct playable audio URLs usable by Media3 when it actually requires official SDK/tokenized/restricted playback.
8. **Biggest legal/licensing risk:** unauthorized streaming/downloading/caching/circumvention of copyrighted mainstream content.

## Recommended Strategy (owner approval required)
- **Option C/D hybrid (safe):** start with open/licensed catalogs (Jamendo) as Online Catalog MVP; optionally add Internet Archive curated collections. Keep provider-independent architecture.
- Do **not** start with Spotify/YouTube/Deezer full playback.
- Treat SoundCloud as Phase 02b legal/technical spike only after owner approves and terms are reviewed.

## Rejected / Not for MVP
- YouTube as audio streaming source for custom player.
- Spotify full playback via direct Media3 URLs.
- Any unofficial scraping/downloader/source-ripping.

## Owner Approval Required
- Approve primary MVP provider: Jamendo? yes/no.
- Approve secondary: Internet Archive curated collections? yes/no.
- Approve whether SoundCloud should be investigated further under official terms.
- Approve product scope: independent/open catalog MVP vs wait for mainstream commercial provider agreements.
