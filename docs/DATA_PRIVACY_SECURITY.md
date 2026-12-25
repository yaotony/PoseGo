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
