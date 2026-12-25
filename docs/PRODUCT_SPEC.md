# PoseGo — Product Requirements (Phase 0 baseline)

## Product promise
Help people who do not know how to pose take better photos through guided pose discovery, real-time pose coaching, tripod self-timer capture, and optional photo review.

## Primary journey
1. Choose number of people (1, 2, 3, 4, 5+).
2. Choose scene (beach, mountain, city, garden, café, landmark, indoor, other).
3. Choose style (natural, romantic, friends, family, playful, editorial).
4. Browse recommended pose cards.
5. Read pose instructions and view human demonstration + skeleton diagram.
6. Place phone on tripod and follow camera framing instructions.
7. Align with on-screen guide; receive local real-time corrections.
8. Start countdown manually or enable auto-countdown after stable pose.
9. Review burst; optionally request cloud AI critique.
10. Save locally or explicitly upload/share.

## Personas
- Solo traveller: needs tripod-friendly full-body poses.
- Couple/friends: needs clear positioning and interaction.
- Family/group: needs simple formation and everyone visible.
- Social creator: needs style-led pose inspiration and shareable results.

## Functional requirements

### P0 — MVP
- Browse/search/filter pose library.
- Filter by people count, scene, style, difficulty and camera angle.
- Pose detail: instructions by body region, camera placement, framing tips, safety note.
- Favorites and recent poses.
- Camera permission onboarding and tripod setup guide.
- Camera preview, grid, timer (3/5/10 seconds), burst capture and manual shutter.
- Single-person on-device pose landmark detection and pose-template comparison.
- Coaching prompts for a small curated set of validated poses.
- Content admin CRUD for pose, scene, style and assets.
- Consent and privacy controls.

### P1 — Enhanced
- Group pose detection and person-to-role assignment.
- Scene classification / recommendation.
- Optional cloud photo critique after explicit upload.
- Subscription entitlements and usage limits.
- Personalization based on explicit preferences and usage history.

### P2 — Later
- Natural-language pose planning.
- More robust 3D pose and occlusion handling.
- Destination-specific pose packs and creator collaborations.
- Optional remote capture integrations after compatibility testing.

## Non-functional requirements
- Live inference target: 15–30 FPS on a defined supported-device matrix; degrade gracefully on older devices.
- Coaching response target: under 500 ms for local feedback on supported devices.
- API recommendation target: p95 under 2 seconds excluding external provider latency.
- Accessibility: large controls, captions, haptics, voice prompts that can be disabled.
- Localization: Traditional Chinese first; architecture supports English and other locales.
- Reliability: manual shutter remains available if AI fails.
- Privacy: local-first video processing; explicit opt-in for cloud photo analysis.

## Acceptance principles
- Do not ship real-time coaching until pose templates have human-reviewed reference landmarks and device testing.
- Do not claim group mode accuracy based only on single-person tests.
- AI output must be framed as guidance, not an objective judgement of attractiveness.
