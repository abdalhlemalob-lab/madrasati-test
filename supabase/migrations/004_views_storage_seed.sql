-- مدرستي — 004: قيود الجدول، لوحة الترتيب، التخزين، والبيانات المرجعية فقط

-- ===== قيود جدول الامتحانات =====
-- المادة في جدول الدورة يجب أن تكون ضمن مواد المساق.
-- المادة الاختيارية تقع في اليوم السابع فقط.
-- لا تتداخل المواد الأساسية في اليوم نفسه داخل المساق الواحد.

create or replace function check_exam_session_subject()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  st subject_type;
begin
  select subject_type into st
    from track_subjects
   where track_id = new.track_id and subject_id = new.subject_id and is_active;
  if st is null then
    raise exception 'subject_not_in_track';
  end if;

  if st = 'elective' and new.exam_day <> 7 then
    raise exception 'elective_must_be_day_7';
  end if;

  if exists (
    select 1
      from exam_session_subjects o
      join track_subjects ots
        on ots.track_id = o.track_id and ots.subject_id = o.subject_id
     where o.exam_session_id = new.exam_session_id
       and o.track_id = new.track_id
       and o.exam_day = new.exam_day
       and o.id <> new.id
       and (st = 'core' or ots.subject_type = 'core')
  ) then
    raise exception 'exam_day_taken';
  end if;

  return new;
end;
$$;

drop trigger if exists exam_session_subject_check on exam_session_subjects;
create trigger exam_session_subject_check
  before insert or update on exam_session_subjects
  for each row execute function check_exam_session_subject();

-- ===== لوحة الترتيب =====
-- تعرض المكتملين فقط، ويختار الطالب الاسم الظاهر (حقيقي أو مستعار).
-- التعادل يأخذ المركز نفسه (rank).
-- تُنشأ بصلاحية المالك (security_invoker = false) لتتجاوز RLS، وتكشف الحقول المسموحة فقط.

create or replace view ranking_board as
select
  fr.track_id,
  fr.student_id,
  case when s.ranking_name_mode = 'real' then p.real_name else p.alias_name end as display_name,
  p.avatar_path,
  es.name_ar as elective_subject_name,
  fr.final_average,
  rank() over (partition by fr.track_id order by fr.final_average desc) as rank_position
from final_results fr
join profiles p on p.id = fr.student_id
join student_settings s on s.student_id = fr.student_id
join subjects es on es.id = fr.elective_subject_id
where fr.status = 'published'
  and p.account_status = 'active';

grant select on ranking_board to authenticated;

-- ===== التخزين =====
-- avatars: عامة للقراءة، والطالب يكتب داخل مجلده فقط.
-- books: خاصة، تُقرأ عبر signed URL، والإدارة وحدها ترفع.

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true),
       ('books', 'books', false)
on conflict (id) do nothing;

create policy avatars_read on storage.objects for select
  using (bucket_id = 'avatars');

create policy avatars_own_write on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy avatars_own_update on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy books_read on storage.objects for select to authenticated
  using (bucket_id = 'books');

create policy books_admin_write on storage.objects for all to authenticated
  using (bucket_id = 'books' and is_admin())
  with check (bucket_id = 'books' and is_admin());

-- ===== البيانات المرجعية فقط: المساقات والمواد =====
-- لا تُدخل أي بيانات طلاب أو درجات أو نتائج تجريبية.

insert into tracks (code, name_ar) values
  ('scientific', 'العلمي'),
  ('literary', 'الأدبي');

insert into subjects (code, name_ar) values
  -- المواد الأساسية (مشتركة بين المساقين عند تشابه الاسم)
  ('arabic', 'اللغة العربية'),
  ('religious_education', 'التربية الدينية'),
  ('english', 'اللغة الإنجليزية'),
  -- العلمي
  ('math_specialized', 'الرياضيات المتخصصة'),
  ('physics', 'الفيزياء'),
  ('chemistry', 'الكيمياء'),
  ('biology', 'الأحياء'),
  ('computer_science', 'علوم الحاسوب'),
  ('engineering_sciences', 'العلوم الهندسية'),
  ('family_sciences', 'العلوم الأسرية'),
  -- الأدبي
  ('math_basic', 'الرياضيات الأساسية'),
  ('geography_environment', 'الجغرافيا والدراسات البيئية'),
  ('history', 'التاريخ'),
  ('islamic_studies', 'الدراسات الإسلامية'),
  ('english_literature', 'الأدب الإنجليزي'),
  ('french', 'اللغة الفرنسية'),
  -- مشتركة بين المساقين كمواد اختيارية
  ('arts_design', 'الفنون والتصميم');

-- ربط المواد بالمساقات
insert into track_subjects (track_id, subject_id, subject_type, exam_order)
select t.id, s.id, v.subject_type::subject_type, v.exam_order
from (values
  -- العلمي: 6 أساسية
  ('scientific', 'arabic',              'core',     1),
  ('scientific', 'religious_education', 'core',     2),
  ('scientific', 'english',             'core',     3),
  ('scientific', 'math_specialized',    'core',     4),
  ('scientific', 'physics',             'core',     5),
  ('scientific', 'chemistry',           'core',     6),
  -- العلمي: اختيارية (اليوم السابع)
  ('scientific', 'biology',              'elective', 7),
  ('scientific', 'computer_science',     'elective', 7),
  ('scientific', 'engineering_sciences', 'elective', 7),
  ('scientific', 'family_sciences',      'elective', 7),
  ('scientific', 'arts_design',          'elective', 7),
  -- الأدبي: 6 أساسية
  ('literary', 'arabic',                'core',     1),
  ('literary', 'religious_education',   'core',     2),
  ('literary', 'english',               'core',     3),
  ('literary', 'math_basic',            'core',     4),
  ('literary', 'geography_environment', 'core',     5),
  ('literary', 'history',               'core',     6),
  -- الأدبي: اختيارية (اليوم السابع)
  ('literary', 'islamic_studies',        'elective', 7),
  ('literary', 'english_literature',     'elective', 7),
  ('literary', 'french',                 'elective', 7),
  ('literary', 'arts_design',            'elective', 7)
) as v(track_code, subject_code, subject_type, exam_order)
join tracks t on t.code = v.track_code
join subjects s on s.code = v.subject_code;

-- إعدادات النظام الافتراضية
insert into system_settings (key, value) values
  ('expired_attempt_policy', 'zero');   -- zero: انتهاء الوقت دون تسليم = صفر (قرار قابل للتغيير)
