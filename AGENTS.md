# Instructions for AI Coding Agents — PoseGo

You are implementing PoseGo, a cross-platform AI photo-pose coach.

## Non-negotiable decisions
- Product: 姿拍 PoseGo (Chinese name 姿拍, English name PoseGo).
- iOS + Android; Flutter client.
- Tripod/self-timer is the primary capture journey.
- Pose content is hybrid: properly licensed/original human demonstrations plus AI-generated skeleton/diagram assets.
- Hybrid AI: on-device pose estimation for live coaching; cloud AI only for optional higher-level tasks.
- Backend: Python 3.12, FastAPI, PostgreSQL 17, Redis 7.4.
- Local development uses Docker Compose.
- REST API prefix `/api/v1`.

## Working rules
1. Read `README.md` and all relevant files under `docs/` before coding.
2. Implement only the current Phase 0 work package unless explicitly instructed otherwise.
3. Do not invent credentials, provider keys, signing certificates, app identifiers or production infrastructure.
4. Never commit `.env`, secrets, private keys, photos or user camera frames.
5. Keep camera frames on-device by default. No upload or model training without explicit consent.
6. Use migrations for all database changes.
7. Add tests for every behavior and update OpenAPI when API behavior changes.
8. Prefer small, reviewable pull requests and conventional commits.
9. Do not introduce microservices, Kubernetes, face recognition, social feed or beauty scoring in Phase 0.
10. If a requirement is ambiguous or a third-party SDK capability is uncertain, document the question and build a replaceable adapter rather than guessing.

## Phase 0 sequence
1. Inspect repository and report current state.
2. Create/verify backend, database, OpenAPI, Docker and CI foundation.
3. Create Flutter app shell and pin exact SDK with FVM.
4. Run lint, type checks, tests, migration validation and builds.
5. Perform AI feasibility spike only after checking official current SDK docs and licensing.
6. Write `docs/BUILD_MATRIX.md`, `docs/AI_SPIKE_REPORT.md`, `docs/THREAT_MODEL.md`.
7. Finish with a concise implementation report, test evidence, known gaps and next recommended issues.

## Definition of done
- Reproducible local setup documented.
- CI green.
- No secrets in repository.
- Database migration succeeds on empty PostgreSQL.
- OpenAPI validates.
- iOS and Android app shells build (signing can be deferred).
- Technical assumptions and unsupported device cases are documented.

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `yaotony/PoseGo` (use the `gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the repo root plus `docs/adr/`. See `docs/agents/domain.md`.
