# PoseGo — Phase 0 Execution Plan

## Goal
Create a reproducible engineering foundation and validate the riskiest technical assumptions before building the full consumer experience.

## Deliverables
1. GitHub repository with branch protection and issue templates.
2. Flutter app shell with FVM-pinned SDK and iOS/Android build checks.
3. FastAPI backend with health/readiness endpoints.
4. PostgreSQL schema migrations and seed data.
5. Docker Compose local environment.
6. OpenAPI contract and generated/validated API docs.
7. CI for formatting, linting, tests, dependency checks and container build.
8. Architecture decisions and exact build matrix.
9. Pose-estimation spike on representative iOS and Android devices.
10. Privacy threat model and camera/media data-flow diagram.

## Work packages

### P0-01 Repository and governance
- Create GitHub repo `posego`.
- Add `main` protection, PR reviews, CODEOWNERS, issue templates.
- Add `AGENTS.md`, README, conventional commits and semantic versioning.

### P0-02 Backend foundation
- FastAPI app, config validation, structured logging.
- `/health` and `/ready` endpoints.
- SQLAlchemy 2 + Alembic integration.
- PostgreSQL and Redis connectivity tests.
- OpenAPI contract validation.

### P0-03 Database
- Apply initial schema through Alembic migration.
- Add seed data for scenes, styles and sample poses.
- Verify foreign keys, indexes, uniqueness and cascade rules.

### P0-04 Mobile shell
- Pin Flutter stable with FVM.
- Create iOS and Android app shells.
- Add routing, theme, localization (zh-TW), permission explanation screens.
- Add camera abstraction but do not yet implement full capture.

### P0-05 AI feasibility spike
- Evaluate current MediaPipe Pose Landmarker mobile support and licensing.
- Test single-person landmarks in daylight, low light, partial occlusion and different camera distances.
- Record FPS, latency, battery/thermal behavior and confidence.
- Compare normalized joint-angle template matching with landmark-distance matching.
- Do not upload raw camera frames during the spike.

### P0-06 CI/CD
- Backend lint/type-check/unit tests.
- SQL migration validation.
- OpenAPI lint.
- Docker image build.
- Flutter format/analyze/test/build checks.
- Dependency and secret scanning.

## Exit criteria
- New developer can run backend and dependencies using documented steps.
- CI passes on a clean pull request.
- Database migration applies to an empty database.
- API contract validates.
- Flutter app builds for both target platforms in CI (signing may be deferred).
- AI spike report contains measured results and supported-device recommendation.
- No secrets are committed.
