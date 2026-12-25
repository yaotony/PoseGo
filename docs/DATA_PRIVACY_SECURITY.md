# PoseGo — Privacy and Security Requirements

## Data classification
- Account identifiers and preferences: personal data.
- Pose landmarks: potentially personal when linked to a user/session.
- Original photos/video: highly sensitive user content.
- Billing receipts and subscription state: financial/account metadata.
- Operational logs: must not contain photos, access tokens, or unnecessary personal data.

## Default behavior
1. Process live camera frames on-device.
2. Do not upload continuous video.
3. Do not upload photos unless the user explicitly chooses a cloud feature.
4. Do not use user media for model training by default.
5. Offer deletion of uploaded media and account data, subject to legal retention obligations.
6. Use short-lived signed URLs and private buckets.
7. Avoid logging raw landmarks if they are not needed for diagnostics.

## Account sync: favorites and capture sessions
Signed-in users get two things synced with the API (#39). Signed-out users stay fully local and the app makes no network calls for these features.

**Favorites** (`/api/v1/favorites`): the pose slug and the server-side creation time. Nothing else.

**Capture sessions** (`/api/v1/sessions`): uploaded once when a capture ends (only if at least one photo was taken). The upload contains exactly:
- `pose_slug`, `scene_slug`: which pose and scene were used (catalog identifiers, not free text);
- `started_at`, `ended_at`: when the capture started and ended;
- `photo_count`: how many photos were taken (a number; the photos themselves never leave the device);
- `used_countdown`: whether auto-countdown was on;
- `people_count`, `capture_mode`: fixed `1` and `tripod` for now;
- `client_session_id`: a random UUID so a retry does not create a duplicate.

A session upload never contains photos, video, frames, pose landmarks/keypoints, image-derived data, location, device identifiers or free text. The API rejects any other field (`422`), and the `sessions` table has no column for them.

Handling rules:
- Everything is filtered by the signed-in user; another user's rows are never returned (`404` for direct access).
- A failed upload does not affect capturing. The record waits in a local queue (at most 50) and is retried at the next app start or capture. Signing out clears the queue, so the next account never sends the previous account's records.
- These records are personal data (account-linked usage history). Retention period and deletion on account removal follow the account deletion workflow (see THREAT_MODEL DB-04, DB-06, SYN-06); both are still open decisions.
- The sync code must not log tokens, slugs together with user identifiers, or request bodies.

## Required controls
- TLS in transit; encryption at rest.
- Secrets stored in deployment secret manager, never committed.
- RBAC for admin console; MFA for privileged roles.
- Rate limits and abuse protection.
- Audit trail for admin content changes and sensitive access.
- Retention policy and deletion workflow.
- Vendor due diligence for AI providers, including retention, training use, region and subprocessors.
- Privacy notice and consent text reviewed for Taiwan PDPA and target-market laws.

## Consent events
Record the purpose, policy version, timestamp, user, and withdrawal where applicable. Consent must be granular for:
- optional cloud photo critique,
- optional cloud scene analysis,
- optional product-improvement data contribution (off by default).

## Incident response
Define breach triage, containment, notification decision process, credential rotation and evidence preservation before public launch.
