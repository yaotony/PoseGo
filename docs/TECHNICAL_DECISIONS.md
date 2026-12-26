# PoseGo — Technical Decision Record

**Status:** Approved baseline for Phase 0  
**Product name:** 姿拍 PoseGo  
**Decision date:** 2026-12-25  
**Primary mode:** Tripod / self-timer  
**Content strategy:** Hybrid human demonstration + AI skeletal/diagram assets

## 1. Product and platform

| Decision | Selected | Rationale |
|---|---|---|
| Product | PoseGo | Working product name; trademark/domain checks are still required |
| Client platforms | iOS + Android | One cross-platform product |
| Mobile framework | Flutter | Shared UI and product logic; camera/pose features isolated behind platform adapters |
| Admin console | Web application, separate deployable | Content operations need desktop workflows |
| Capture priority | Tripod / self-timer | Primary use case is the user placing the phone and entering the frame |
| Content | Hybrid | Real human pose examples teach natural execution; generated skeleton diagrams explain joint placement |

## 2. Architecture

Use a modular monolith for the first release, not premature microservices.

- Mobile: Flutter; camera access through a camera abstraction and native plugin/platform channels where required.
- API: Python 3.12 + FastAPI + Pydantic v2.
- Persistence: PostgreSQL 17; JSONB for flexible pose instructions and landmark templates.
- Cache/rate limits: Redis 7.4.
- Media: S3-compatible private object storage in production; local MinIO can be added for development.
- AI orchestration: provider-neutral adapter in backend.
- On-device pose: MediaPipe Pose Landmarker (evaluate current official mobile SDK availability and license before implementation).
- Cloud AI: multimodal provider adapter for optional scene description and photo critique; no provider lock-in.
- Search: PostgreSQL filters first; pgvector only when semantic retrieval demonstrably improves recommendations.
- Deployment: Docker Compose for local development; managed container platform/Kubernetes decision deferred until scale and operations requirements are known.
- CI: GitHub Actions.

## 3. AI execution policy

### On-device first
Live camera frames are processed locally. The app extracts pose landmarks and compares them with pose templates. Only derived, minimal signals may be sent to the API when necessary and after appropriate notice/consent.

### Cloud on demand
Cloud model calls are reserved for:
- natural-language pose requests,
- scene understanding when the user requests it,
- optional post-capture photo critique after explicit upload,
- content authoring assistance for administrators.

### Deterministic coaching
Do not ask an LLM to calculate joint angles frame by frame. Use deterministic geometry and confidence thresholds for real-time coaching. Use an LLM to turn a known adjustment into friendly language, with templates as a fallback.

### Scoring
The score is pose-match / framing / technical quality feedback. Do not rank attractiveness, body shape, age, gender, or other sensitive traits. Make weights configurable and validate them against a human-reviewed test set.

## 4. Camera and capture

- Tripod workflow: setup guidance → phone placement → full-body framing check → countdown → burst capture → selection.
- Keep manual shutter and cancel controls available at all times.
- Auto-trigger only after stable pose confidence for a configurable duration.
- Include screen flash/audio/vibration options and accessible countdown.
- Handle screen rotation, camera interruption, thermal throttling, low light and permission denial.
- Do not promise reliable remote shutter control without validating Bluetooth accessory compatibility.

## 5. Data and API

- REST API under `/api/v1`.
- OpenAPI contract is maintained in `openapi/openapi.yaml`.
- UUID primary keys; UTC timestamps; JSONB for extensible structured pose metadata.
- Database migrations are mandatory (Alembic recommended).
- Use signed, short-lived object URLs for media access.
- Separate public pose content from private user photos and consent records.

## 6. Version baseline

- Python: 3.12.
- PostgreSQL: 17 major line.
- Redis: 7.4 major line.
- FastAPI / Pydantic: pin compatible versions in lockfile before implementation.
- Flutter: use Flutter stable and pin the exact tested SDK with FVM in Phase 0; do not use an unpinned `latest` channel in CI.
- GitHub Actions: pin actions to full commit SHA before production.
- Container images: pinned by immutable digest (backend base image, compose postgres/redis); Python dependencies are locked with hashes (`uv export` -> `requirements.txt`, installed with `--require-hashes`).

The above are baseline major/minor decisions, not a claim that every patch release has been validated on every target device. Phase 0 must record exact tested patch versions in `docs/BUILD_MATRIX.md`.

## 7. Explicitly deferred

- Kubernetes and multi-region deployment.
- Separate microservices.
- Public social feed / user-to-user messaging.
- Face recognition or identity matching.
- Automatic beauty/appearance scoring.
- Training foundation models on customer photos.
- Offline downloads of all content.
- Payment provider selection (must be decided after store policy and market review).
