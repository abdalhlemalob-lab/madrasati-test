-- مدرستي — 003: سياسات RLS والصلاحيات
-- القاعدة: لا شيء مفتوح افتراضياً. كل جدول يُفعَّل عليه RLS، وتُمنح الصلاحيات صراحةً.

-- ===== سحب الصلاحيات الافتراضية من anon و authenticated =====
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- ===== تفعيل RLS على كل الجداول =====
alter table admin_users enable row level security;
alter table system_settings enable row level security;
alter table forbidden_alias_words enable row level security;
alter table profiles enable row level security;
alter table student_settings enable row level security;
alter table tracks enable row level security;
alter table subjects enable row level security;
alter table track_subjects enable row level security;
alter table student_track_selections enable row level security;
alter table student_elective_selections enable row level security;
alter table student_subjects enable row level security;
alter table books enable row level security;
alter table units enable row level security;
alter table review_questions enable row level security;
alter table review_attempts enable row level security;
alter table review_answers enable row level security;
alter table exam_sessions enable row level security;
alter table exam_session_subjects enable row level security;
alter table exam_questions enable row level security;
alter table exam_attempts enable row level security;
alter table exam_answers enable row level security;
alter table subject_results enable row level security;
alter table final_results enable row level security;
alter table points_ledger enable row level security;
alter table badges enable row level security;
alter table student_badges enable row level security;
alter table notifications enable row level security;

-- ===== جداول الإدارة والإعدادات: لا وصول للعميل =====
-- admin_users و system_settings و forbidden_alias_words تُقرأ من الدوال الداخلية فقط.

-- ===== الملف الشخصي =====
grant select, update on profiles to authenticated;
create policy profiles_select_own on profiles for select to authenticated
  using (id = auth.uid() or is_admin());
create policy profiles_update_own on profiles for update to authenticated
  using (id = auth.uid() or is_admin())
  with check (id = auth.uid() or is_admin());

grant select, update on student_settings to authenticated;
create policy settings_own on student_settings for all to authenticated
  using (student_id = auth.uid() or is_admin())
  with check (student_id = auth.uid() or is_admin());

-- ===== المساقات والمواد: قراءة للجميع، كتابة للإدارة =====
grant select, insert, update, delete on tracks, subjects, track_subjects to authenticated;

create policy tracks_read on tracks for select to authenticated using (true);
create policy tracks_admin on tracks for all to authenticated using (is_admin()) with check (is_admin());
create policy subjects_read on subjects for select to authenticated using (true);
create policy subjects_admin on subjects for all to authenticated using (is_admin()) with check (is_admin());
create policy track_subjects_read on track_subjects for select to authenticated using (true);
create policy track_subjects_admin on track_subjects for all to authenticated using (is_admin()) with check (is_admin());

-- ===== اختيار الطالب: قراءة الخاص به فقط. الكتابة عبر RPC =====
grant select on student_track_selections, student_elective_selections, student_subjects to authenticated;
create policy track_sel_own on student_track_selections for select to authenticated
  using (student_id = auth.uid() or is_admin());
create policy elective_sel_own on student_elective_selections for select to authenticated
  using (student_id = auth.uid() or is_admin());
create policy student_subjects_own on student_subjects for select to authenticated
  using (student_id = auth.uid() or is_admin());

-- ===== الكتب والوحدات =====
grant select, insert, update, delete on books, units to authenticated;
create policy books_read on books for select to authenticated using (is_active or is_admin());
create policy books_admin on books for all to authenticated using (is_admin()) with check (is_admin());
create policy units_read on units for select to authenticated using (is_active or is_admin());
create policy units_admin on units for all to authenticated using (is_admin()) with check (is_admin());

-- ===== أسئلة المراجعة =====
-- correct_answer و explanation لا يُقرآن أبداً من العميل.
-- تُقرأ الأسئلة بالأعمدة المسموحة فقط، وتُقرأ الإجابة الصحيحة عبر answer_review_question.
grant select (id, unit_id, book_id, question_type, question_text, options, is_active, version, created_at)
  on review_questions to authenticated;
grant insert, update, delete on review_questions to authenticated;
create policy review_q_read on review_questions for select to authenticated
  using (is_active or is_admin());
create policy review_q_admin on review_questions for all to authenticated
  using (is_admin()) with check (is_admin());

-- ===== محاولات المراجعة وإجاباتها =====
grant select, insert, update on review_attempts to authenticated;
create policy review_attempts_own on review_attempts for all to authenticated
  using (student_id = auth.uid() or is_admin())
  with check (student_id = auth.uid() or is_admin());

grant select on review_answers to authenticated;
create policy review_answers_own on review_answers for select to authenticated
  using (
    exists (
      select 1 from review_attempts ra
       where ra.id = review_answers.attempt_id
         and (ra.student_id = auth.uid() or is_admin())
    )
  );

-- ===== جدول الامتحانات =====
grant select, insert, update, delete on exam_sessions, exam_session_subjects to authenticated;
create policy exam_sessions_read on exam_sessions for select to authenticated using (true);
create policy exam_sessions_admin on exam_sessions for all to authenticated using (is_admin()) with check (is_admin());
create policy ess_read on exam_session_subjects for select to authenticated using (true);
create policy ess_admin on exam_session_subjects for all to authenticated using (is_admin()) with check (is_admin());

-- ===== أسئلة الامتحان: لا قراءة للعميل إطلاقاً، والوصول عبر get_exam_questions =====
grant insert, update, delete on exam_questions to authenticated;
create policy exam_q_admin on exam_questions for all to authenticated
  using (is_admin()) with check (is_admin());

-- ===== محاولات الامتحان وإجاباتها: قراءة الخاص فقط =====
grant select on exam_attempts, exam_answers to authenticated;
create policy exam_attempts_own on exam_attempts for select to authenticated
  using (student_id = auth.uid() or is_admin());
create policy exam_answers_own on exam_answers for select to authenticated
  using (
    exists (
      select 1 from exam_attempts a
       where a.id = exam_answers.attempt_id
         and (a.student_id = auth.uid() or is_admin())
    )
  );

-- ===== النتائج =====
grant select on subject_results, final_results, points_ledger to authenticated;
create policy subject_results_own on subject_results for select to authenticated
  using (student_id = auth.uid() or is_admin());
create policy final_results_own on final_results for select to authenticated
  using (student_id = auth.uid() or is_admin());
create policy points_own on points_ledger for select to authenticated
  using (student_id = auth.uid() or is_admin());

-- ===== الشارات =====
grant select on badges to authenticated;
grant select on student_badges to authenticated;
create policy badges_read on badges for select to authenticated using (is_active or is_admin());
create policy student_badges_own on student_badges for select to authenticated
  using (student_id = auth.uid() or is_admin());

-- ===== الإشعارات =====
grant select, update on notifications to authenticated;
create policy notifications_own on notifications for select to authenticated
  using (student_id = auth.uid() or is_admin());
create policy notifications_mark_read on notifications for update to authenticated
  using (student_id = auth.uid())
  with check (student_id = auth.uid());

-- ===== صلاحيات تنفيذ الدوال للعميل =====
-- الدوال التي يستدعيها التطبيق فقط
grant execute on function
  complete_profile(text, text),
  change_alias_name(text),
  set_avatar(text, avatar_source),
  confirm_track_selection(uuid),
  confirm_elective_selection(uuid),
  start_exam_attempt(uuid),
  get_exam_questions(uuid),
  save_exam_answer(uuid, uuid, jsonb),
  submit_exam_attempt(uuid),
  answer_review_question(uuid, uuid, jsonb),
  request_account_deletion(),
  is_admin()
to authenticated;
