-- مدرستي — 001: الأنواع والجداول (قاعدة البيانات v1.2)

create extension if not exists pgcrypto;

-- ===== الأنواع =====
create type auth_provider as enum ('email', 'google', 'facebook');
create type avatar_source as enum ('uploaded', 'provider_imported', 'default');
create type account_status as enum ('active', 'suspended', 'deleted');
create type ranking_name_mode as enum ('real', 'alias');
create type track_selection_status as enum ('draft', 'confirmed', 'locked');
create type elective_status as enum ('confirmed', 'locked');
create type subject_type as enum ('core', 'elective');
create type question_type as enum ('multiple_choice', 'true_false');
create type review_attempt_status as enum ('started', 'completed', 'abandoned');
create type exam_session_status as enum ('draft', 'scheduled', 'open', 'closed', 'published');
create type exam_session_subject_status as enum ('scheduled', 'open', 'closed', 'grading');
create type exam_attempt_status as enum ('not_started', 'in_progress', 'submitted', 'expired', 'grading', 'graded', 'failed');
create type submitted_by_type as enum ('student', 'system', 'admin');
create type result_status as enum ('pending', 'grading', 'published', 'failed');
create type final_result_status as enum ('incomplete', 'complete', 'published');
create type notification_type as enum ('exam', 'result', 'ranking', 'system');

-- ===== إدارة النظام والإعدادات =====
create table admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade
);

create table system_settings (
  key text primary key,
  value text not null,
  updated_at timestamptz not null default now()
);

create table forbidden_alias_words (
  word text primary key check (word = lower(word))
);

-- ===== الطالب =====
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  real_name text,
  username text not null unique default ('user_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)),
  alias_name text,
  alias_changed_at timestamptz,
  email text unique,
  email_changed_at timestamptz,
  auth_provider auth_provider not null default 'email',
  avatar_path text,
  avatar_source avatar_source not null default 'default',
  account_status account_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint real_name_length check (real_name is null or char_length(real_name) between 2 and 100),
  constraint alias_length check (alias_name is null or char_length(alias_name) between 2 and 30)
);

create table student_settings (
  student_id uuid primary key references profiles(id) on delete cascade,
  exam_notifications boolean not null default true,
  result_notifications boolean not null default true,
  sound_enabled boolean not null default true,
  language text not null default 'ar',
  ranking_name_mode ranking_name_mode not null default 'alias',
  updated_at timestamptz not null default now()
);

-- ===== المساقات والمواد =====
create table tracks (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code in ('scientific', 'literary')),
  name_ar text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table subjects (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name_ar text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table track_subjects (
  id uuid primary key default gen_random_uuid(),
  track_id uuid not null references tracks(id) on delete cascade,
  subject_id uuid not null references subjects(id) on delete cascade,
  subject_type subject_type not null,
  exam_order int check (exam_order between 1 and 7),
  is_active boolean not null default true,
  unique (track_id, subject_id)
);

-- كل مساق له بالضبط 6 مواد أساسية بترتيب فريد (1 إلى 6)
create unique index track_subjects_core_order_uidx
  on track_subjects (track_id, exam_order)
  where subject_type = 'core';

-- ===== اختيار الطالب =====
create table student_track_selections (
  student_id uuid primary key references profiles(id) on delete cascade,
  track_id uuid not null references tracks(id),
  status track_selection_status not null default 'draft',
  selected_at timestamptz not null default now(),
  locked_at timestamptz
);

create table student_elective_selections (
  student_id uuid primary key references profiles(id) on delete cascade,
  track_subject_id uuid not null references track_subjects(id),
  status elective_status not null default 'locked',
  selected_at timestamptz not null default now(),
  locked_at timestamptz,
  changed_by_admin boolean not null default false
);

-- مواد الطالب السبع (تُنشأ عند اعتماد الاختيار المباشر)
create table student_subjects (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references profiles(id) on delete cascade,
  subject_id uuid not null references subjects(id),
  track_subject_id uuid not null references track_subjects(id),
  is_elective boolean not null,
  exam_day int not null check (exam_day between 1 and 7),
  status text not null default 'active' check (status in ('active', 'excluded')),
  unique (student_id, subject_id)
);

-- ===== الكتب والوحدات =====
create table books (
  id uuid primary key default gen_random_uuid(),
  subject_id uuid not null references subjects(id) on delete cascade,
  title_ar text not null,
  storage_path text not null unique,
  file_size bigint,
  version text not null default '1',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- الوحدات تابعة للكتاب، لأن المادة الواحدة قد تملك أكثر من كتاب
create table units (
  id uuid primary key default gen_random_uuid(),
  book_id uuid not null references books(id) on delete cascade,
  title_ar text not null,
  unit_order int not null check (unit_order > 0),
  is_active boolean not null default true,
  unique (book_id, unit_order)
);

-- ===== المراجعة =====
create table review_questions (
  id uuid primary key default gen_random_uuid(),
  unit_id uuid not null references units(id) on delete cascade,
  book_id uuid not null references books(id) on delete cascade,
  question_type question_type not null,
  question_text text not null,
  options jsonb,
  correct_answer jsonb not null,
  explanation text,
  is_active boolean not null default true,
  version int not null default 1,
  created_at timestamptz not null default now(),
  constraint review_options_check check (
    question_type = 'true_false'
    or (options is not null and jsonb_typeof(options) = 'array' and jsonb_array_length(options) between 2 and 6)
  )
);

create table review_attempts (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references profiles(id) on delete cascade,
  unit_id uuid not null references units(id) on delete cascade,
  status review_attempt_status not null default 'started',
  score numeric(5, 2),
  started_at timestamptz not null default now(),
  completed_at timestamptz
);
create index review_attempts_student_unit_idx on review_attempts (student_id, unit_id);

create table review_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references review_attempts(id) on delete cascade,
  question_id uuid not null references review_questions(id) on delete cascade,
  answer_value jsonb not null,
  is_correct boolean not null,
  answered_at timestamptz not null default now(),
  unique (attempt_id, question_id)
);

-- ===== الامتحان الرسمي =====
create table exam_sessions (
  id uuid primary key default gen_random_uuid(),
  title_ar text not null,
  status exam_session_status not null default 'draft',
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  subject_duration_minutes int not null default 120 check (subject_duration_minutes > 0),
  created_at timestamptz not null default now(),
  constraint exam_session_window check (ends_at > starts_at)
);

-- جدول امتحانات الدورة. المواد الاختيارية كلها في اليوم السابع، وكل طالب يمتحن مادته فقط.
create table exam_session_subjects (
  id uuid primary key default gen_random_uuid(),
  exam_session_id uuid not null references exam_sessions(id) on delete cascade,
  track_id uuid not null references tracks(id),
  subject_id uuid not null references subjects(id),
  exam_day int not null check (exam_day between 1 and 7),
  opens_at timestamptz not null,
  closes_at timestamptz not null,
  max_score numeric(5, 2) not null default 100 check (max_score = 100),
  status exam_session_subject_status not null default 'scheduled',
  unique (exam_session_id, track_id, subject_id),
  constraint exam_subject_window check (closes_at > opens_at)
);
create index exam_session_subjects_track_day_idx on exam_session_subjects (track_id, exam_day);

create table exam_questions (
  id uuid primary key default gen_random_uuid(),
  exam_session_subject_id uuid not null references exam_session_subjects(id) on delete cascade,
  book_id uuid not null references books(id),
  question_number int not null check (question_number > 0),
  question_type question_type not null,
  question_text text not null,
  options jsonb,
  correct_answer jsonb not null,
  mark numeric(5, 2) not null default 1 check (mark > 0),
  is_active boolean not null default true,
  unique (exam_session_subject_id, question_number),
  constraint exam_options_check check (
    question_type = 'true_false'
    or (options is not null and jsonb_typeof(options) = 'array' and jsonb_array_length(options) between 2 and 6)
  )
);

create table exam_attempts (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references profiles(id) on delete cascade,
  exam_session_subject_id uuid not null references exam_session_subjects(id) on delete cascade,
  status exam_attempt_status not null default 'not_started',
  started_at timestamptz,
  submitted_at timestamptz,
  expires_at timestamptz,
  submitted_by submitted_by_type,
  created_at timestamptz not null default now(),
  unique (student_id, exam_session_subject_id)
);

create table exam_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references exam_attempts(id) on delete cascade,
  exam_question_id uuid not null references exam_questions(id) on delete cascade,
  answer_value jsonb,
  saved_at timestamptz not null default now(),
  is_final boolean not null default false,
  unique (attempt_id, exam_question_id)
);

-- ===== النتائج =====
create table subject_results (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references profiles(id) on delete cascade,
  exam_session_subject_id uuid not null references exam_session_subjects(id) on delete cascade,
  attempt_id uuid references exam_attempts(id) on delete set null,
  score numeric(5, 2) not null check (score between 0 and 100),
  max_score numeric(5, 2) not null default 100,
  correct_count int,
  status result_status not null default 'pending',
  graded_at timestamptz,
  published_at timestamptz,
  unique (student_id, exam_session_subject_id)
);

create table final_results (
  student_id uuid primary key references profiles(id) on delete cascade,
  exam_session_id uuid references exam_sessions(id),
  track_id uuid not null references tracks(id),
  elective_subject_id uuid references subjects(id),
  completed_subjects int not null default 0 check (completed_subjects between 0 and 7),
  total_subjects int not null default 7,
  total_score numeric(6, 2),
  final_average numeric(5, 2),
  status final_result_status not null default 'incomplete',
  calculated_at timestamptz,
  published_at timestamptz
);
create index final_results_track_avg_idx on final_results (track_id, final_average desc);

-- ===== التحفيز =====
create table points_ledger (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references profiles(id) on delete cascade,
  event_type text not null,
  points int not null,
  reference_id uuid,
  idempotency_key text not null,
  created_at timestamptz not null default now(),
  unique (student_id, idempotency_key)
);

create table badges (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name_ar text not null,
  description_ar text not null,
  rule_key text not null,
  is_active boolean not null default true
);

create table student_badges (
  student_id uuid not null references profiles(id) on delete cascade,
  badge_id uuid not null references badges(id) on delete cascade,
  awarded_at timestamptz not null default now(),
  source_event_id uuid,
  primary key (student_id, badge_id)
);

-- ===== الإشعارات =====
create table notifications (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references profiles(id) on delete cascade,
  type notification_type not null,
  title_ar text not null,
  body_ar text not null,
  reference_id uuid,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_student_idx on notifications (student_id, created_at desc);
