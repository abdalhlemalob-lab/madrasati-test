\set ON_ERROR_STOP 0

-- ===================== الإعداد (مشرف) =====================
insert into auth.users (id, email, email_confirmed_at, raw_app_meta_data) values
  ('aaaaaaaa-0000-0000-0000-000000000001', 's1@x.com', null,  '{"provider":"email"}'),
  ('aaaaaaaa-0000-0000-0000-000000000002', 's2@x.com', now(), '{"provider":"google"}'),
  ('aaaaaaaa-0000-0000-0000-000000000003', 's3@x.com', now(), '{"provider":"email"}'),
  ('aaaaaaaa-0000-0000-0000-0000000000ff', 'adm@x.com', now(), '{"provider":"email"}');
insert into admin_users values ('aaaaaaaa-0000-0000-0000-0000000000ff');
insert into forbidden_alias_words values ('admin');

select t_eq('profiles created by trigger', (select count(*)::text from profiles), '4');
select t_eq('google email synced at signup', (select email from profiles where id = 'aaaaaaaa-0000-0000-0000-000000000002'), 's2@x.com');
select t_eq('unverified email stays null', (select (email is null)::text from profiles where id = 'aaaaaaaa-0000-0000-0000-000000000001'), 'true');

insert into books (subject_id, title_ar, storage_path)
  select id, 'كتاب اللغة العربية', 'books/arabic/1.pdf' from subjects where code = 'arabic';
insert into units (book_id, title_ar, unit_order)
  select id, 'الوحدة الأولى', 1 from books;
insert into review_questions (unit_id, book_id, question_type, question_text, options, correct_answer, explanation)
  select u.id, u.book_id, 'multiple_choice', 'سؤال مراجعة', '["أ","ب"]'::jsonb, '"أ"'::jsonb, 'الشرح'
  from units u;

insert into exam_sessions (title_ar, status, starts_at, ends_at, subject_duration_minutes)
  values ('الدورة التجريبية', 'open', now() - interval '1 hour', now() + interval '7 days', 120);
insert into exam_session_subjects (exam_session_id, track_id, subject_id, exam_day, opens_at, closes_at)
  select es.id, ts.track_id, ts.subject_id, ts.exam_order, now() - interval '1 hour', now() + interval '1 day'
  from exam_sessions es cross join track_subjects ts
  where es.title_ar = 'الدورة التجريبية';
insert into exam_questions (exam_session_subject_id, book_id, question_number, question_type, question_text, options, correct_answer, mark)
  select ess.id, b.id, n, 'multiple_choice', 'س' || n, '["أ","ب"]'::jsonb, '"أ"'::jsonb,
         case n when 1 then 60 else 40 end
  from exam_session_subjects ess
  cross join books b
  cross join (values (1), (2)) v(n);

select id::text as sci_track from tracks where code = 'scientific' \gset
select t_set('sci_track', :'sci_track');
select id::text as lit_track from tracks where code = 'literary' \gset
select t_set('lit_track', :'lit_track');
select ess.id::text as sci_ar from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'arabic' and ess.track_id = :'sci_track' \gset
select t_set('sci_ar', :'sci_ar');
select ess.id::text as sci_rel from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'religious_education' and ess.track_id = :'sci_track' \gset
select t_set('sci_rel', :'sci_rel');
select ess.id::text as sci_eng from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'english' and ess.track_id = :'sci_track' \gset
select t_set('sci_eng', :'sci_eng');
select ess.id::text as sci_math from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'math_specialized' and ess.track_id = :'sci_track' \gset
select t_set('sci_math', :'sci_math');
select ess.id::text as sci_phy from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'physics' and ess.track_id = :'sci_track' \gset
select t_set('sci_phy', :'sci_phy');
select ess.id::text as sci_chem from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'chemistry' and ess.track_id = :'sci_track' \gset
select t_set('sci_chem', :'sci_chem');
select ess.id::text as sci_bio from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'biology' and ess.track_id = :'sci_track' \gset
select t_set('sci_bio', :'sci_bio');
select ts.id::text as bio_ts from track_subjects ts join subjects s on s.id = ts.subject_id where s.code = 'biology' and ts.track_id = :'sci_track' \gset
select t_set('bio_ts', :'bio_ts');
select ts.id::text as hist_ts from track_subjects ts join subjects s on s.id = ts.subject_id where s.code = 'history' and ts.track_id = :'lit_track' \gset
select t_set('hist_ts', :'hist_ts');
select ts.id::text as sci_arabic_ts from track_subjects ts join subjects s on s.id = ts.subject_id where s.code = 'arabic' and ts.track_id = :'sci_track' \gset
select t_set('sci_arabic_ts', :'sci_arabic_ts');
select ts.id::text as islam_ts from track_subjects ts join subjects s on s.id = ts.subject_id where s.code = 'islamic_studies' and ts.track_id = :'lit_track' \gset
select t_set('islam_ts', :'islam_ts');
select ess.id::text as lit_ar from exam_session_subjects ess join subjects s on s.id = ess.subject_id where s.code = 'arabic' and ess.track_id = :'lit_track' \gset
select t_set('lit_ar', :'lit_ar');

-- ===================== الطالب الأول (علمي) =====================
set role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', false);

select t_expect_fail($q$update profiles set real_name = 'تزوير' where id = auth.uid()$q$, 'field_requires_rpc');
select t_ok($q$select complete_profile('أحمد محمد', 'أحمد')$q$, 'إكمال الملف');
select t_expect_fail($q$select complete_profile('س ص', 'س ص')$q$, 'real_name_already_set');
select t_ok($q$select change_alias_name('أحمد علي')$q$, 'أول تغيير للمستعار');
select t_expect_fail($q$select change_alias_name('أحمد عمر')$q$, 'alias_change_too_soon');
select t_expect_fail($q$select start_exam_attempt('{sci_ar}'::uuid)$q$, 'subject_not_assigned');
select t_expect_fail($q$select confirm_elective_selection('{bio_ts}'::uuid)$q$, 'track_not_confirmed');

select t_ok($q$select confirm_track_selection('{sci_track}'::uuid)$q$, 'اختيار المساق العلمي');
select t_expect_fail($q$select confirm_elective_selection('{hist_ts}'::uuid)$q$, 'elective_not_in_track');
select t_expect_fail($q$select confirm_elective_selection('{sci_arabic_ts}'::uuid)$q$, 'not_an_elective');
select t_ok($q$select confirm_elective_selection('{bio_ts}'::uuid)$q$, 'تثبيت المادة الاختيارية (الأحياء)');
select t_expect_fail($q$select confirm_elective_selection('{bio_ts}'::uuid)$q$, 'elective_already_locked');
select t_expect_fail($q$select confirm_track_selection('{lit_track}'::uuid)$q$, 'track_locked_by_elective');
select t_eq('مواد الطالب السبع', (select count(*)::text from student_subjects), '7');
select t_eq('المادة الاختيارية في اليوم 7', (select exam_day::text from student_subjects where is_elective), '7');

select t_expect_fail($q$select correct_answer from review_questions limit 1$q$, 'permission denied');
select t_expect_fail($q$select explanation from review_questions limit 1$q$, 'permission denied');
select t_expect_fail($q$select * from exam_questions limit 1$q$, 'permission denied');
select t_expect_fail($q$select * from admin_users$q$, 'permission denied');
select t_expect_fail($q$select * from system_settings$q$, 'permission denied');

-- بدء امتحان العربي وتسليمه
select (start_exam_attempt(:'sci_ar'::uuid)).id as att_ar \gset
select t_set('att_ar', :'att_ar');
select t_eq('بدء امتحان مرتين يعيد المحاولة نفسها', (select (start_exam_attempt(:'sci_ar'::uuid)).id::text), :'att_ar');
select t_eq('أسئلة المحاولة النشطة', (select count(*)::text from get_exam_questions(:'att_ar'::uuid)), '2');
select id::text as q1 from get_exam_questions(:'att_ar'::uuid) where question_number = 1 \gset
select id::text as q2 from get_exam_questions(:'att_ar'::uuid) where question_number = 2 \gset
select t_set('q1', :'q1');
select t_set('q2', :'q2');
select t_ok($q$select save_exam_answer('{att_ar}'::uuid, '{q1}'::uuid, '"أ"'::jsonb)$q$, 'حفظ إجابة صحيحة');
select t_ok($q$select save_exam_answer('{att_ar}'::uuid, '{q2}'::uuid, '"ب"'::jsonb)$q$, 'حفظ إجابة خاطئة');
select t_expect_fail($q$select save_exam_answer('{att_ar}'::uuid, '00000000-0000-0000-0000-000000000000'::uuid, '"أ"'::jsonb)$q$, 'question_not_in_exam');
select t_eq('تسليم المحاولة', (select submit_exam_attempt(:'att_ar'::uuid)), 'submitted');
select t_expect_fail($q$select submit_exam_attempt('{att_ar}'::uuid)$q$, 'attempt_not_active');
select t_eq('درجة العربي = 60', (select (score = 60)::text from subject_results where exam_session_subject_id = :'sci_ar'::uuid), 'true');

-- بدء الامتحان الديني ثم انتهاء وقته دون تسليم
select (start_exam_attempt(:'sci_rel'::uuid)).id as att_rel \gset
select t_set('att_rel', :'att_rel');

-- ===================== المشرف: إغلاق النوافذ وفحص المواعيد =====================
reset role;
update exam_attempts set expires_at = now() - interval '1 minute' where id = :'att_rel'::uuid;
update exam_session_subjects set closes_at = now() - interval '1 minute'
  where id in (:'sci_chem'::uuid, :'sci_eng'::uuid, :'sci_math'::uuid, :'sci_phy'::uuid);
select process_exam_deadlines();

select t_eq('الديني منتهٍ بدون تسليم', (select status::text from exam_attempts where id = :'att_rel'::uuid), 'expired');
select t_eq('درجة الديني = 0', (select (score = 0)::text from subject_results where exam_session_subject_id = :'sci_rel'::uuid), 'true');
select t_eq('الكيمياء فاتها الامتحان: failed', (select status::text from exam_attempts where exam_session_subject_id = :'sci_chem'::uuid), 'failed');
select t_eq('الكيمياء درجة 0', (select (score = 0)::text from subject_results where exam_session_subject_id = :'sci_chem'::uuid), 'true');
select t_eq('المحاولة المنتهية لا تُحسب مرة ثانية', (select count(*)::text from subject_results where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), '6');

select t_expect_fail($q$update exam_session_subjects set exam_day = 1 where id = '{sci_phy}'::uuid$q$, 'exam_day_taken');
select t_expect_fail($q$update exam_session_subjects set exam_day = 3 where id = '{sci_bio}'::uuid$q$, 'elective_must_be_day_7');

-- ===================== الطالب الأول: الامتحان الأخير وإغلاق السبع =====================
set role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', false);
select t_eq('إعادة الفتح تُرجع المحاولة المنتهية بحالتها', (select status::text from start_exam_attempt(:'sci_rel'::uuid)), 'expired');
select (start_exam_attempt(:'sci_bio'::uuid)).id as att_bio \gset
select t_set('att_bio', :'att_bio');
select t_eq('تسليم الأحياء', (select submit_exam_attempt(:'att_bio'::uuid)), 'submitted');

select t_eq('نتيجة نهائية بعد 7 مواد', (select status::text from final_results where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), 'published');
select t_eq('المتوسط = 60/7', (select final_average::text from final_results where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), '8.57');

select t_eq('الترتيب: الاسم المستعار افتراضياً', (select display_name from ranking_board where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), 'أحمد علي');
select t_ok($q$update student_settings set ranking_name_mode = 'real' where student_id = auth.uid()$q$, 'تغيير وضع العرض إلى الحقيقي');
select t_eq('الترتيب: الاسم الحقيقي بعد الاختيار', (select display_name from ranking_board where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), 'أحمد محمد');
select t_eq('الترتيب: المركز الأول', (select rank_position::text from ranking_board where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), '1');

-- ===================== الطالبة (أدبي): العزل وتعارض المساق =====================
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000002', false);
select t_expect_fail($q$select complete_profile('سارة علي', 'admin')$q$, 'alias_forbidden');
select t_ok($q$select complete_profile('سارة علي', 'سارة')$q$, 'إكمال ملف الطالبة');
select t_expect_fail($q$select start_exam_attempt('{sci_ar}'::uuid)$q$, 'subject_not_assigned');
select t_eq('الطالبة لا ترى محاولات غيرها', (select count(*)::text from exam_attempts where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), '0');
select t_eq('الطالبة لا ترى نتائج غيرها', (select count(*)::text from final_results where student_id = 'aaaaaaaa-0000-0000-0000-000000000001'), '0');
select t_ok($q$select confirm_track_selection('{lit_track}'::uuid)$q$, 'اختيار المساق الأدبي');
select t_expect_fail($q$select start_exam_attempt('{sci_ar}'::uuid)$q$, 'subject_not_assigned');
select t_ok($q$select confirm_elective_selection('{islam_ts}'::uuid)$q$, 'اختيار الدراسات الإسلامية');
select t_eq('مواد الطالبة السبع', (select count(*)::text from student_subjects), '7');

-- امتحان الأدبي العربي: يبدأ بعد الفتح ويُحسب
select (start_exam_attempt(:'lit_ar'::uuid)).id as att_lit \gset
select t_set('att_lit', :'att_lit');
select t_ok($q$select submit_exam_attempt('{att_lit}'::uuid)$q$, 'تسليم امتحان أدبي');

-- المراجعة: التصحيح على الخادم، ولا تُقرأ الإجابة الصحيحة
insert into review_attempts (student_id, unit_id) select auth.uid(), u.id from units u limit 1;
select t_eq('إجابة المراجعة الصحيحة', (select is_correct::text from answer_review_question(
  (select id from review_attempts where student_id = auth.uid() limit 1),
  (select id from review_questions limit 1), '"أ"'::jsonb)), 'true');
select t_eq('نص الشرح يُعاد بعد الإجابة', (select explanation from answer_review_question(
  (select id from review_attempts where student_id = auth.uid() limit 1),
  (select id from review_questions limit 1), '"ب"'::jsonb)), 'الشرح');

-- ===================== الزوار: لا وصول =====================
reset role;
set role anon;
select t_expect_fail($q$select * from profiles$q$, 'permission denied');
select t_expect_fail($q$select * from exam_questions$q$, 'permission denied');
reset role;

-- ===================== التحقق من البريد =====================
update auth.users set email_confirmed_at = now(), email = 's1@x.com' where id = 'aaaaaaaa-0000-0000-0000-000000000001';
select t_eq('البريد يُزامَن بعد التحقق', (select email from profiles where id = 'aaaaaaaa-0000-0000-0000-000000000001'), 's1@x.com');

-- ===================== حذف الحساب =====================
set role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000003', false);
select t_ok($q$select request_account_deletion()$q$, 'طلب حذف الحساب');
reset role;
select t_eq('الحساب المحذوف لا يظهر في الترتيب', (select count(*)::text from ranking_board where student_id = 'aaaaaaaa-0000-0000-0000-000000000003'), '0');
select t_eq('الحساب المحذوف بحالة deleted', (select account_status::text from profiles where id = 'aaaaaaaa-0000-0000-0000-000000000003'), 'deleted');
