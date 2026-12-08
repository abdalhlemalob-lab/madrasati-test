-- مدرستي — 002: الدوال والمشغلات (منطق العمل في الخادم)

-- ===== مساعدات =====

create or replace function is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from admin_users where user_id = auth.uid());
$$;

-- يُضبط داخل كل معاملة RPC ليسمح للمشغلات بالتعديل المقصود فقط
create or replace function allow_rpc_writes()
returns void
language sql
as $$
  select set_config('app.rpc', 'on', true);
$$;

create or replace function validate_alias(p_alias text)
returns void
language plpgsql
stable
set search_path = public
as $$
begin
  if p_alias is null or char_length(p_alias) not between 2 and 30 then
    raise exception 'alias_length_invalid';
  end if;
  if p_alias ~ '[<>@/]' or p_alias ~* 'https?:|www\.' then
    raise exception 'alias_chars_invalid';
  end if;
  if exists (
    select 1 from forbidden_alias_words w
    where position(w.word in lower(p_alias)) > 0
  ) then
    raise exception 'alias_forbidden';
  end if;
end;
$$;

-- ===== إنشاء الملف عند التسجيل =====

create or replace function handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into profiles (id, email, auth_provider, avatar_source)
  values (
    new.id,
    case when new.email_confirmed_at is not null then new.email end,
    coalesce(new.raw_app_meta_data ->> 'provider', 'email')::auth_provider,
    'default'
  );
  insert into student_settings (student_id) values (new.id);
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- ===== مزامنة البريد بعد التحقق =====

create or replace function sync_auth_email()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.email_confirmed_at is not null
     and (new.email is distinct from old.email
          or old.email_confirmed_at is null) then
    perform allow_rpc_writes();
    update profiles
       set email = new.email,
           email_changed_at = now()
     where id = new.id;
  end if;
  return new;
end;
$$;

drop trigger if exists on_auth_user_email_changed on auth.users;
create trigger on_auth_user_email_changed
  after update of email, email_confirmed_at on auth.users
  for each row execute function sync_auth_email();

-- ===== حماية حقول الملف =====
-- الطالب لا يعدّل الحقول الحساسة إلا عبر RPC. الاسم الحقيقي ثابت بعد حفظه.

create or replace function protect_profile_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if is_admin() then
    return new;
  end if;

  if new.username is distinct from old.username then
    raise exception 'username_locked';
  end if;

  if old.real_name is not null and new.real_name is distinct from old.real_name then
    raise exception 'real_name_locked';
  end if;

  if coalesce(current_setting('app.rpc', true), 'off') <> 'on' then
    if new.real_name is distinct from old.real_name
       or new.alias_name is distinct from old.alias_name
       or new.alias_changed_at is distinct from old.alias_changed_at
       or new.email is distinct from old.email
       or new.account_status is distinct from old.account_status then
      raise exception 'field_requires_rpc';
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists profiles_protect_fields on profiles;
create trigger profiles_protect_fields
  before update on profiles
  for each row execute function protect_profile_fields();

-- ===== RPC: إكمال الملف (الاسم الحقيقي والمستعار) =====

create or replace function complete_profile(p_real_name text, p_alias text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  cur profiles%rowtype;
  rn text := trim(p_real_name);
  al text := trim(p_alias);
begin
  if uid is null then raise exception 'not_authenticated'; end if;

  select * into cur from profiles where id = uid for update;
  if not found then raise exception 'profile_missing'; end if;
  if cur.real_name is not null then raise exception 'real_name_already_set'; end if;

  if char_length(rn) not between 2 and 100 then raise exception 'real_name_invalid'; end if;
  perform validate_alias(al);

  perform allow_rpc_writes();
  update profiles set real_name = rn, alias_name = al where id = uid;
end;
$$;

-- ===== RPC: تغيير الاسم المستعار (مرة كل 30 يوماً) =====

create or replace function change_alias_name(p_alias text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  cur profiles%rowtype;
  al text := trim(p_alias);
begin
  if uid is null then raise exception 'not_authenticated'; end if;

  select * into cur from profiles where id = uid for update;
  if cur.alias_name is null then raise exception 'alias_not_set'; end if;
  if cur.alias_changed_at is not null
     and cur.alias_changed_at > now() - interval '30 days' then
    raise exception 'alias_change_too_soon';
  end if;

  perform validate_alias(al);

  perform allow_rpc_writes();
  update profiles set alias_name = al, alias_changed_at = now() where id = uid;
end;
$$;

-- ===== RPC: تحديث صورة الملف =====

create or replace function set_avatar(p_path text, p_source avatar_source)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if p_path is not null and p_path not like auth.uid()::text || '/%' then
    raise exception 'avatar_path_invalid';
  end if;
  update profiles set avatar_path = p_path, avatar_source = p_source where id = auth.uid();
end;
$$;

-- ===== RPC: اختيار المساق =====

create or replace function confirm_track_selection(p_track_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  cur student_track_selections%rowtype;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if not exists (select 1 from tracks where id = p_track_id and is_active) then
    raise exception 'track_invalid';
  end if;

  select * into cur from student_track_selections where student_id = uid for update;
  if found then
    if cur.status = 'locked' then raise exception 'track_locked'; end if;
    if exists (select 1 from student_elective_selections where student_id = uid) then
      raise exception 'track_locked_by_elective';
    end if;
  end if;

  insert into student_track_selections (student_id, track_id, status, selected_at)
  values (uid, p_track_id, 'confirmed', now())
  on conflict (student_id) do update
    set track_id = excluded.track_id,
        status = 'confirmed',
        selected_at = now();
end;
$$;

-- ===== RPC: اعتماد المادة الاختيارية وإنشاء مواد الطالب السبع =====

create or replace function confirm_elective_selection(p_track_subject_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  t uuid;
  ts track_subjects%rowtype;
  core_count int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;

  select track_id into t
    from student_track_selections
   where student_id = uid and status in ('confirmed', 'locked');
  if t is null then raise exception 'track_not_confirmed'; end if;

  if exists (select 1 from student_elective_selections where student_id = uid) then
    raise exception 'elective_already_locked';
  end if;

  select * into ts
    from track_subjects
   where id = p_track_subject_id and track_id = t and is_active;
  if not found then raise exception 'elective_not_in_track'; end if;
  if ts.subject_type <> 'elective' then raise exception 'not_an_elective'; end if;

  select count(*) into core_count
    from track_subjects
   where track_id = t and subject_type = 'core' and is_active;
  if core_count <> 6 then raise exception 'core_count_invalid'; end if;

  insert into student_elective_selections (student_id, track_subject_id, status, selected_at, locked_at)
  values (uid, ts.id, 'locked', now(), now());

  insert into student_subjects (student_id, subject_id, track_subject_id, is_elective, exam_day)
  select uid, c.subject_id, c.id, false, c.exam_order
    from track_subjects c
   where c.track_id = t and c.subject_type = 'core' and c.is_active;

  insert into student_subjects (student_id, subject_id, track_subject_id, is_elective, exam_day)
  values (uid, ts.subject_id, ts.id, true, ts.exam_order);
end;
$$;

-- ===== الامتحان: البدء =====

create or replace function start_exam_attempt(p_exam_session_subject_id uuid)
returns exam_attempts
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  ess exam_session_subjects%rowtype;
  dur int;
  att exam_attempts%rowtype;
  now_ts timestamptz := now();
begin
  if uid is null then raise exception 'not_authenticated'; end if;

  select * into ess from exam_session_subjects where id = p_exam_session_subject_id;
  if not found then raise exception 'exam_not_found'; end if;

  if not exists (
    select 1
      from student_subjects ss
      join student_track_selections st on st.student_id = ss.student_id
     where ss.student_id = uid
       and ss.subject_id = ess.subject_id
       and st.track_id = ess.track_id
  ) then
    raise exception 'subject_not_assigned';
  end if;

  select * into att from exam_attempts
   where student_id = uid and exam_session_subject_id = ess.id;
  if found then return att; end if;

  if now_ts < ess.opens_at then raise exception 'exam_not_open_yet'; end if;
  if now_ts >= ess.closes_at then raise exception 'exam_window_closed'; end if;

  select subject_duration_minutes into dur
    from exam_sessions where id = ess.exam_session_id;

  insert into exam_attempts (student_id, exam_session_subject_id, status, started_at, expires_at)
  values (
    uid,
    ess.id,
    'in_progress',
    now_ts,
    least(now_ts + make_interval(mins => dur), ess.closes_at)
  )
  returning * into att;

  -- أول امتحان يقفل المساق
  update student_track_selections
     set status = 'locked', locked_at = now_ts
   where student_id = uid and status <> 'locked';

  return att;
end;
$$;

-- ===== الامتحان: أسئلة المحاولة النشطة فقط (بدون الإجابات) =====

create or replace function get_exam_questions(p_attempt_id uuid)
returns table (
  id uuid,
  question_number int,
  question_type question_type,
  question_text text,
  options jsonb,
  mark numeric
)
language plpgsql
security definer
set search_path = public
as $$
declare
  att exam_attempts%rowtype;
begin
  select * into att from exam_attempts
   where exam_attempts.id = p_attempt_id and student_id = auth.uid();
  if not found then raise exception 'attempt_not_found'; end if;
  if att.status <> 'in_progress' or now() >= att.expires_at then
    raise exception 'attempt_not_active';
  end if;

  return query
    select q.id, q.question_number, q.question_type, q.question_text, q.options, q.mark
      from exam_questions q
     where q.exam_session_subject_id = att.exam_session_subject_id
       and q.is_active
     order by q.question_number;
end;
$$;

-- ===== الامتحان: حفظ إجابة =====

create or replace function save_exam_answer(p_attempt_id uuid, p_question_id uuid, p_answer jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  att exam_attempts%rowtype;
begin
  select * into att from exam_attempts
   where exam_attempts.id = p_attempt_id and student_id = auth.uid();
  if not found then raise exception 'attempt_not_found'; end if;
  if att.status <> 'in_progress' or now() >= att.expires_at then
    raise exception 'attempt_not_active';
  end if;
  if not exists (
    select 1 from exam_questions q
     where q.id = p_question_id and q.exam_session_subject_id = att.exam_session_subject_id
  ) then
    raise exception 'question_not_in_exam';
  end if;

  insert into exam_answers (attempt_id, exam_question_id, answer_value, saved_at)
  values (att.id, p_question_id, p_answer, now())
  on conflict (attempt_id, exam_question_id) do update
    set answer_value = excluded.answer_value,
        saved_at = now();
end;
$$;

-- ===== التصحيح والنتائج (داخلية) =====

-- سياسة المحاولة المنتهية: 'zero' يعني صفر، وأي قيمة أخرى تعني تصحيح الإجابات المحفوظة.
create or replace function grade_exam_attempt(p_attempt_id uuid, p_use_saved_answers boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  att exam_attempts%rowtype;
  raw_score numeric := 0;
  correct int := 0;
  final_score numeric;
begin
  select * into att from exam_attempts where id = p_attempt_id for update;
  if not found then return; end if;

  if p_use_saved_answers then
    select coalesce(sum(q.mark) filter (where a.answer_value is not null and a.answer_value = q.correct_answer), 0),
           count(*) filter (where a.answer_value is not null and a.answer_value = q.correct_answer)
      into raw_score, correct
      from exam_questions q
      left join exam_answers a
        on a.exam_question_id = q.id and a.attempt_id = att.id
     where q.exam_session_subject_id = att.exam_session_subject_id
       and q.is_active;
  end if;

  final_score := least(greatest(raw_score, 0), 100);

  insert into subject_results (
    student_id, exam_session_subject_id, attempt_id,
    score, max_score, correct_count, status, graded_at, published_at
  )
  values (
    att.student_id, att.exam_session_subject_id, att.id,
    final_score, 100, correct, 'published', now(), now()
  )
  on conflict (student_id, exam_session_subject_id) do update
    set attempt_id = excluded.attempt_id,
        score = excluded.score,
        correct_count = excluded.correct_count,
        status = 'published',
        graded_at = now(),
        published_at = now();

  if att.status = 'submitted' then
    update exam_attempts set status = 'graded' where id = att.id;
  end if;

  perform recalculate_final_result(att.student_id);
end;
$$;

-- ===== RPC: تسليم الامتحان =====

-- يُرجع 'submitted' عند النجاح، و'expired' إن انتهى الوقت قبل التسليم.
-- لا يرمي استثناءً في حالة الانتهاء، لأن الاستثناء يلغي التصحيح المحفوظ في المعاملة نفسها.
create or replace function submit_exam_attempt(p_attempt_id uuid)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  att exam_attempts%rowtype;
  policy text;
begin
  select * into att from exam_attempts
   where exam_attempts.id = p_attempt_id and student_id = auth.uid()
   for update;
  if not found then raise exception 'attempt_not_found'; end if;
  if att.status <> 'in_progress' then raise exception 'attempt_not_active'; end if;

  if now() > att.expires_at then
    -- انتهى الوقت قبل التسليم: تُعامل كمحاولة منتهية
    select value into policy from system_settings where key = 'expired_attempt_policy';
    update exam_attempts set status = 'expired', submitted_by = 'system' where id = att.id;
    perform grade_exam_attempt(att.id, coalesce(policy, 'zero') <> 'zero');
    return 'expired';
  end if;

  update exam_attempts
     set status = 'submitted', submitted_at = now(), submitted_by = 'student'
   where id = att.id;
  update exam_answers set is_final = true where attempt_id = att.id;

  perform grade_exam_attempt(att.id, true);
  return 'submitted';
end;
$$;

-- ===== معالجة المواعيد: انتهاء الوقت وفوات الامتحان =====
-- تُستدعى دورياً من pg_cron (انظر 005_cron.sql)

create or replace function process_exam_deadlines()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  policy text;
  new_attempt uuid;
begin
  select value into policy from system_settings where key = 'expired_attempt_policy';

  -- محاولات انتهى وقتها دون تسليم
  for r in
    select id from exam_attempts
     where status = 'in_progress' and expires_at <= now()
  loop
    update exam_attempts set status = 'expired', submitted_by = 'system' where id = r.id;
    perform grade_exam_attempt(r.id, coalesce(policy, 'zero') <> 'zero');
  end loop;

  -- طلاب لم يبدأوا امتحان مادتهم حتى أُغلق: صفر
  for r in
    select st.student_id, ess.id as ess_id
      from exam_session_subjects ess
      join student_track_selections st on st.track_id = ess.track_id
      join student_subjects ss on ss.student_id = st.student_id and ss.subject_id = ess.subject_id
     where ess.closes_at <= now()
       and not exists (
         select 1 from exam_attempts a
          where a.student_id = st.student_id and a.exam_session_subject_id = ess.id
       )
  loop
    insert into exam_attempts (student_id, exam_session_subject_id, status, submitted_by)
    values (r.student_id, r.ess_id, 'failed', 'system')
    returning id into new_attempt;

    insert into subject_results (
      student_id, exam_session_subject_id, attempt_id,
      score, max_score, correct_count, status, graded_at, published_at
    )
    values (r.student_id, r.ess_id, new_attempt, 0, 100, 0, 'published', now(), now())
    on conflict (student_id, exam_session_subject_id) do nothing;

    perform recalculate_final_result(r.student_id);
  end loop;
end;
$$;

-- ===== النتيجة النهائية =====
-- لا تُحسب إلا بعد نشر نتائج المواد السبع.

create or replace function recalculate_final_result(p_student_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  st student_track_selections%rowtype;
  elective_subject uuid;
  cnt int;
  total numeric;
  session_id uuid;
begin
  select * into st from student_track_selections where student_id = p_student_id;
  if not found then return; end if;

  select ts.subject_id into elective_subject
    from student_elective_selections se
    join track_subjects ts on ts.id = se.track_subject_id
   where se.student_id = p_student_id;

  select count(distinct ss.subject_id), coalesce(sum(r.score), 0)
    into cnt, total
    from student_subjects ss
    join exam_session_subjects ess
      on ess.subject_id = ss.subject_id and ess.track_id = st.track_id
    join subject_results r
      on r.exam_session_subject_id = ess.id
     and r.student_id = p_student_id
     and r.status = 'published'
   where ss.student_id = p_student_id;

  select ess.exam_session_id into session_id
    from exam_session_subjects ess
   where ess.track_id = st.track_id
   order by ess.opens_at desc
   limit 1;

  insert into final_results (
    student_id, exam_session_id, track_id, elective_subject_id,
    completed_subjects, total_subjects, total_score, final_average,
    status, calculated_at, published_at
  )
  values (
    p_student_id, session_id, st.track_id, elective_subject,
    cnt, 7,
    case when cnt = 7 then total end,
    case when cnt = 7 then round(total / 7, 2) end,
    case when cnt = 7 then 'published'::final_result_status else 'incomplete'::final_result_status end,
    now(),
    case when cnt = 7 then now() end
  )
  on conflict (student_id) do update
    set exam_session_id = excluded.exam_session_id,
        track_id = excluded.track_id,
        elective_subject_id = excluded.elective_subject_id,
        completed_subjects = excluded.completed_subjects,
        total_score = excluded.total_score,
        final_average = excluded.final_average,
        status = excluded.status,
        calculated_at = excluded.calculated_at,
        published_at = excluded.published_at;
end;
$$;

-- ===== المراجعة: الإجابة وإرجاع التصحيح =====

create or replace function answer_review_question(p_attempt_id uuid, p_question_id uuid, p_answer jsonb)
returns table (is_correct boolean, explanation text)
language plpgsql
security definer
set search_path = public
as $$
declare
  ra review_attempts%rowtype;
  q review_questions%rowtype;
  ok boolean;
begin
  select * into ra from review_attempts
   where review_attempts.id = p_attempt_id and student_id = auth.uid();
  if not found then raise exception 'review_attempt_not_found'; end if;
  if ra.status <> 'started' then raise exception 'review_not_active'; end if;

  select * into q from review_questions
   where review_questions.id = p_question_id and unit_id = ra.unit_id and is_active;
  if not found then raise exception 'question_not_in_unit'; end if;

  ok := (p_answer = q.correct_answer);

  insert into review_answers (attempt_id, question_id, answer_value, is_correct, answered_at)
  values (ra.id, q.id, p_answer, ok, now())
  on conflict (attempt_id, question_id) do update
    set answer_value = excluded.answer_value,
        is_correct = excluded.is_correct,
        answered_at = now();

  return query select ok, q.explanation;
end;
$$;

-- ===== حذف الحساب (الخطوة الأولى: تعطيل فوري، والحذف النهائي عبر Edge Function) =====

create or replace function request_account_deletion()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  perform allow_rpc_writes();
  update profiles set account_status = 'deleted' where id = auth.uid();
end;
$$;

-- ===== الصلاحيات الداخلية =====
-- الدوال الداخلية لا تُستدعى من العميل مباشرة
revoke execute on function grade_exam_attempt(uuid, boolean) from public, anon, authenticated;
revoke execute on function recalculate_final_result(uuid) from public, anon, authenticated;
revoke execute on function process_exam_deadlines() from public, anon, authenticated;
revoke execute on function validate_alias(text) from public, anon, authenticated;
revoke execute on function handle_new_user() from public, anon, authenticated;
revoke execute on function sync_auth_email() from public, anon, authenticated;
revoke execute on function protect_profile_fields() from public, anon, authenticated;
revoke execute on function allow_rpc_writes() from public, anon, authenticated;
