# Changelog

## 1.0.0 - 2026-12-18

- Initial release of `sponsorhub/laravel-video-ads`.
- 7 prefixed database tables (`sh_ads_*`) with strict foreign keys, `scope_key`, and unique deduplication constraints.
- Short-lived HS256 session tokens (`POST /api/v1/ads/session`) with `iss`/`aud`/`jti` and revocation.
- Signed local media streaming (`GET /api/v1/ads/media/{uuid}`) with HTTP `200`/`206`/`416` Range, `ETag`, CSP, and Nginx/Apache acceleration.
- 3-tier policy resolution (`Video -> Campaign -> Global`), `ManifestBuilderService` with CSPRNG `slot_id`, atomic `FrequencyCapService`, and server-authoritative `TrackingService`.
- Reusable Admin REST APIs (`/api/v1/ads/admin/*`) and PHP integration contracts (`AdAuthorizationContract`, `SessionTokenContract`, `AdAnalyticsContract`).