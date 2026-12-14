-- Order King Phase 1: Core schema (Supabase/PostgreSQL)
-- Full 24-table spec: see ../docs/master_specification.md

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. users (master account)
CREATE TABLE IF NOT EXISTS users (
  uid UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_no VARCHAR(20) UNIQUE,
  phone VARCHAR(20) UNIQUE NOT NULL,
  real_name VARCHAR(50),
  nickname VARCHAR(50),
  nickname_last_changed TIMESTAMPTZ,
  is_verified BOOLEAN DEFAULT FALSE,
  is_premium BOOLEAN DEFAULT FALSE,
  membership_expiry TIMESTAMPTZ,
  kakao_id VARCHAR(100),
  naver_id VARCHAR(100),
  last_mode VARCHAR(20) DEFAULT 'COMMON',
  pay_status JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  last_login TIMESTAMPTZ
);

-- 2. worker_profiles
CREATE TABLE IF NOT EXISTS worker_profiles (
  uid UUID PRIMARY KEY REFERENCES users(uid) ON DELETE CASCADE,
  trade_code VARCHAR(20),
  skill_level VARCHAR(20),
  home_address VARCHAR(100),
  work_regions TEXT[],
  award_title VARCHAR(50),
  id_card_path VARCHAR(255),
  bank_book_path VARCHAR(255),
  safety_edu_cert_path VARCHAR(255),
  is_profile_verified BOOLEAN DEFAULT FALSE,
  is_schedule_public BOOLEAN DEFAULT TRUE,
  is_phone_delivery_allowed BOOLEAN DEFAULT TRUE,
  no_show_expiry TIMESTAMPTZ
);

-- 3. order_profiles
CREATE TABLE IF NOT EXISTS order_profiles (
  uid UUID PRIMARY KEY REFERENCES users(uid) ON DELETE CASCADE,
  business_name VARCHAR(100),
  business_reg_no VARCHAR(20),
  penalty_expiry TIMESTAMPTZ,
  unrated_expiry TIMESTAMPTZ
);

-- 18. trade_codes (seed data)
CREATE TABLE IF NOT EXISTS trade_codes (
  trade_code VARCHAR(20) PRIMARY KEY,
  trade_name VARCHAR(50) NOT NULL,
  category_group VARCHAR(30),
  is_active BOOLEAN DEFAULT TRUE
);

INSERT INTO trade_codes (trade_code, trade_name, category_group) VALUES
  ('DEMOLITION', '철거', '준비'),
  ('WINDOW', '샷시', '설비'),
  ('PLUMBING', '설비', '설비'),
  ('METAL', '금속', '마감'),
  ('GLASS', '유리', '마감'),
  ('CARP_IN', '목공', '목공/마감'),
  ('ELECTRIC', '전기', '설비'),
  ('HVAC', '냉난방', '설비'),
  ('FIRE', '소방', '설비'),
  ('TILE', '타일', '마감'),
  ('FILM', '필름', '마감'),
  ('PAINT', '도장', '마감'),
  ('WALLPAPER', '도배', '마감'),
  ('FLOOR', '바닥재', '마감'),
  ('SINK', '싱크대', '마감'),
  ('SIGN', '간판', '마감'),
  ('CLEANING', '준공청소', '마감')
ON CONFLICT (trade_code) DO NOTHING;

-- 4. order_projects (sites)
CREATE TABLE IF NOT EXISTS order_projects (
  project_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  owner_id UUID NOT NULL REFERENCES users(uid),
  site_name VARCHAR(100) NOT NULL,
  address VARCHAR(255),
  start_date DATE,
  end_date DATE,
  tech_manpower_count NUMERIC DEFAULT 0,
  mid_manpower_count NUMERIC DEFAULT 0,
  begin_manpower_count NUMERIC DEFAULT 0,
  total_expected_budget BIGINT DEFAULT 0,
  task_budget_ranking VARCHAR(255),
  project_note TEXT,
  holiday_config JSONB DEFAULT '{}',
  use_legal_holidays BOOLEAN DEFAULT TRUE,
  rainbow_color_index INTEGER DEFAULT 0
);

-- 5. order_project_tasks
CREATE TABLE IF NOT EXISTS order_project_tasks (
  task_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID NOT NULL REFERENCES order_projects(project_id) ON DELETE CASCADE,
  trade_code VARCHAR(20) REFERENCES trade_codes(trade_code),
  target_pro_count INTEGER DEFAULT 0,
  target_inter_count INTEGER DEFAULT 0,
  target_begin_count INTEGER DEFAULT 0,
  task_start_date DATE,
  task_end_date DATE,
  contract_id UUID,
  task_calendar JSONB DEFAULT '{}'
);

-- 9. job_posts
CREATE TABLE IF NOT EXISTS job_posts (
  post_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  author_id UUID NOT NULL REFERENCES users(uid),
  project_id UUID REFERENCES order_projects(project_id),
  project_task_id UUID REFERENCES order_project_tasks(task_id),
  task_id VARCHAR(20),
  recruitment_type VARCHAR(20) DEFAULT 'INDIVIDUAL',
  title VARCHAR(200) NOT NULL,
  work_start_date DATE,
  work_end_date DATE,
  pay_method VARCHAR(10),
  master_count INTEGER DEFAULT 0,
  mid_count INTEGER DEFAULT 0,
  beginner_count INTEGER DEFAULT 0,
  master_wage BIGINT DEFAULT 0,
  mid_wage BIGINT DEFAULT 0,
  beginner_wage BIGINT DEFAULT 0,
  site_address VARCHAR(255),
  author_name VARCHAR(50),
  author_phone VARCHAR(20),
  content TEXT,
  view_count INTEGER DEFAULT 0,
  support_count INTEGER DEFAULT 0,
  status VARCHAR(20) DEFAULT 'RECRUITING',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Row Level Security (basic - refine per feature)
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE worker_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE job_posts ENABLE ROW LEVEL SECURITY;

-- Public read for job posts (recruiting only)
CREATE POLICY "job_posts_public_read" ON job_posts
  FOR SELECT USING (status = 'RECRUITING');
