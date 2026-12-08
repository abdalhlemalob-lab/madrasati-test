-- مدرستي — 005: المهام الدورية (انتهاء الوقت وفوات الامتحان)
-- يتطلب تفعيل امتداد pg_cron من لوحة Supabase (Database ← Extensions).
-- إن لم يكن مفعّلاً يتخطى هذا الملف بدون خطأ، ويمكن تشغيل الدالة يدوياً.

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'madrasati-exam-deadlines';
    perform cron.schedule(
      'madrasati-exam-deadlines',
      '* * * * *',
      $cron$select public.process_exam_deadlines();$cron$
    );
  else
    raise notice 'pg_cron غير مفعّل: فعّله ثم أعد تشغيل هذا الملف.';
  end if;
end;
$$;
