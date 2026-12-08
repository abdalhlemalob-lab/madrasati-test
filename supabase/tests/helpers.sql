-- مساعدات الاختبار: تخزين المعرفات ومعالجة العناصر النائبة {name}
create table t_ids (name text primary key, id text);
grant all on t_ids to public;

create function t_set(n text, v text) returns void language sql as $f$
  insert into t_ids (name, id) values (n, v)
  on conflict (name) do update set id = excluded.id;
$f$;

create function t_x(q text) returns text language plpgsql as $f$
declare r record; out_q text := q;
begin
  for r in select name, id from t_ids loop
    out_q := replace(out_q, '{' || r.name || '}', r.id);
  end loop;
  return out_q;
end $f$;

create function t_expect_fail(q text, msg text) returns void language plpgsql as $f$
declare sq text := t_x(q);
begin
  execute sq;
  raise notice 'FAIL (لا خطأ، متوقع %): %', msg, left(sq, 80);
exception when others then
  if sqlerrm like '%' || msg || '%' then
    raise notice 'PASS (%)', msg;
  else
    raise notice 'FAIL (متوقع %، الناتج: %): %', msg, sqlerrm, left(sq, 80);
  end if;
end $f$;

create function t_ok(q text, label text) returns void language plpgsql as $f$
declare sq text := t_x(q);
begin
  execute sq;
  raise notice 'PASS (%)', label;
exception when others then
  raise notice 'FAIL (%): % -> %', label, sqlerrm, left(sq, 80);
end $f$;

create function t_eq(label text, actual text, expected text) returns void language plpgsql as $f$
begin
  if actual is not distinct from expected then
    raise notice 'PASS (%)', label;
  else
    raise notice 'FAIL (%): الناتج=% المتوقع=%', label, actual, expected;
  end if;
end $f$;
