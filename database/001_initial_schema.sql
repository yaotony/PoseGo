-- PoseGo 初始 schema（僅供參考）。
-- 正本是 Alembic migration：backend/migrations/versions/0001_initial_schema.py。
-- 本檔不再由 docker compose 自動套用，也不要手動在任何環境執行；schema 變更一律新增 Alembic migration。
-- 檔尾的參考資料 INSERT 已改由 `uv run python -m app.seed` 以 slug upsert，名稱以 backend/app/seed.py 為準。
-- backend/tests/test_migrations.py 會比對本檔與 migration 建出的 schema（欄位、約束、索引）必須相同。
BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_subject VARCHAR(255) UNIQUE,
    email VARCHAR(320) UNIQUE,
    display_name VARCHAR(100),
    locale VARCHAR(12) NOT NULL DEFAULT 'zh-TW',
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'suspended', 'deleted')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE user_preferences (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    preferred_styles JSONB NOT NULL DEFAULT '[]'::jsonb,
    preferred_people_counts JSONB NOT NULL DEFAULT '[1,2]'::jsonb,
    coaching_voice_enabled BOOLEAN NOT NULL DEFAULT true,
    haptics_enabled BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE pose_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug VARCHAR(80) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    description TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE scenes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug VARCHAR(80) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE styles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug VARCHAR(80) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE poses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id UUID REFERENCES pose_categories(id) ON DELETE SET NULL,
    slug VARCHAR(120) NOT NULL UNIQUE,
    name VARCHAR(160) NOT NULL,
    description TEXT NOT NULL,
    people_min SMALLINT NOT NULL DEFAULT 1 CHECK (people_min >= 1),
    people_max SMALLINT NOT NULL DEFAULT 1 CHECK (people_max >= people_min),
    difficulty VARCHAR(20) NOT NULL DEFAULT 'beginner'
        CHECK (difficulty IN ('beginner', 'intermediate', 'advanced')),
    camera_angle VARCHAR(40),
    tripod_friendly BOOLEAN NOT NULL DEFAULT true,
    body_instructions JSONB NOT NULL DEFAULT '{}'::jsonb,
    safety_notes TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'published', 'archived')),
    content_version INTEGER NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE pose_assets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pose_id UUID NOT NULL REFERENCES poses(id) ON DELETE CASCADE,
    asset_type VARCHAR(30) NOT NULL
        CHECK (asset_type IN ('human_demo_image', 'human_demo_video', 'skeleton_diagram', 'thumbnail')),
    storage_key TEXT NOT NULL,
    alt_text TEXT,
    license_source TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE pose_keypoints (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pose_id UUID NOT NULL REFERENCES poses(id) ON DELETE CASCADE,
    template_name VARCHAR(120) NOT NULL,
    landmark_schema VARCHAR(40) NOT NULL,
    coordinate_space VARCHAR(30) NOT NULL DEFAULT 'normalized_2d',
    keypoints JSONB NOT NULL,
    confidence_threshold NUMERIC(4,3) NOT NULL DEFAULT 0.50,
    version INTEGER NOT NULL DEFAULT 1,
    UNIQUE (pose_id, template_name, version)
);

CREATE TABLE pose_scene_mapping (
    pose_id UUID NOT NULL REFERENCES poses(id) ON DELETE CASCADE,
    scene_id UUID NOT NULL REFERENCES scenes(id) ON DELETE CASCADE,
    relevance SMALLINT NOT NULL DEFAULT 3 CHECK (relevance BETWEEN 1 AND 5),
    PRIMARY KEY (pose_id, scene_id)
);

CREATE TABLE pose_style_mapping (
    pose_id UUID NOT NULL REFERENCES poses(id) ON DELETE CASCADE,
    style_id UUID NOT NULL REFERENCES styles(id) ON DELETE CASCADE,
    PRIMARY KEY (pose_id, style_id)
);

CREATE TABLE sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    scene_id UUID REFERENCES scenes(id) ON DELETE SET NULL,
    people_count SMALLINT NOT NULL DEFAULT 1 CHECK (people_count >= 1),
    style_id UUID REFERENCES styles(id) ON DELETE SET NULL,
    selected_pose_id UUID REFERENCES poses(id) ON DELETE SET NULL,
    capture_mode VARCHAR(20) NOT NULL DEFAULT 'tripod'
        CHECK (capture_mode IN ('tripod', 'assisted')),
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ended_at TIMESTAMPTZ
);

CREATE TABLE session_participants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
    role_label VARCHAR(40),
    participant_order SMALLINT NOT NULL DEFAULT 1,
    UNIQUE (session_id, participant_order)
);

CREATE TABLE photo_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
    storage_key TEXT,
    local_only BOOLEAN NOT NULL DEFAULT true,
    uploaded_at TIMESTAMPTZ,
    captured_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

CREATE TABLE photo_evaluations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    photo_id UUID NOT NULL REFERENCES photo_records(id) ON DELETE CASCADE,
    evaluation_type VARCHAR(30) NOT NULL
        CHECK (evaluation_type IN ('pose_match', 'framing', 'technical_quality')),
    score NUMERIC(5,2) CHECK (score >= 0 AND score <= 100),
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    model_provider VARCHAR(80),
    model_version VARCHAR(120),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE favorites (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pose_id UUID NOT NULL REFERENCES poses(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, pose_id)
);

CREATE TABLE recommendations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    session_id UUID REFERENCES sessions(id) ON DELETE SET NULL,
    request_context JSONB NOT NULL DEFAULT '{}'::jsonb,
    recommended_pose_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    selected_pose_id UUID REFERENCES poses(id) ON DELETE SET NULL,
    provider VARCHAR(80),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider VARCHAR(40) NOT NULL,
    provider_subscription_id VARCHAR(255),
    plan_code VARCHAR(40) NOT NULL,
    status VARCHAR(20) NOT NULL
        CHECK (status IN ('trialing', 'active', 'past_due', 'cancelled', 'expired')),
    current_period_start TIMESTAMPTZ,
    current_period_end TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (provider, provider_subscription_id)
);

CREATE TABLE ai_usage_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    feature VARCHAR(60) NOT NULL,
    provider VARCHAR(80),
    model VARCHAR(120),
    input_units INTEGER NOT NULL DEFAULT 0,
    output_units INTEGER NOT NULL DEFAULT 0,
    estimated_cost_usd NUMERIC(12,6),
    latency_ms INTEGER,
    status VARCHAR(20) NOT NULL DEFAULT 'success',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE consent_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    purpose VARCHAR(80) NOT NULL,
    policy_version VARCHAR(40) NOT NULL,
    granted BOOLEAN NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    withdrawn_at TIMESTAMPTZ
);

CREATE INDEX idx_poses_status_people ON poses(status, people_min, people_max);
CREATE INDEX idx_poses_category ON poses(category_id);
CREATE INDEX idx_pose_assets_pose ON pose_assets(pose_id, sort_order);
CREATE INDEX idx_sessions_user_started ON sessions(user_id, started_at DESC);
CREATE INDEX idx_photo_records_session ON photo_records(session_id);
CREATE INDEX idx_ai_usage_user_created ON ai_usage_logs(user_id, created_at DESC);
CREATE INDEX idx_recommendations_created ON recommendations(created_at DESC);

INSERT INTO scenes (slug, name) VALUES
 ('beach', '海邊'), ('mountain', '山景'), ('city-street', '城市街道'),
 ('garden', '花園'), ('cafe', '咖啡廳'), ('landmark', '觀光地標'),
 ('indoor', '室內'), ('other', '其他')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO styles (slug, name) VALUES
 ('natural', '自然'), ('romantic', '浪漫'), ('friends', '朋友互動'),
 ('family', '家庭'), ('playful', '趣味搞笑'), ('editorial', '時尚大片')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO pose_categories (slug, name, sort_order) VALUES
 ('solo', '一人姿勢', 1), ('duo', '雙人姿勢', 2),
 ('group', '多人姿勢', 3), ('funny', '趣味創意', 4)
ON CONFLICT (slug) DO NOTHING;

COMMIT;
