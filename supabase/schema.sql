-- AI Marker: схема базы для Supabase.
-- Выполните этот файл целиком в Supabase → SQL Editor. Повторный запуск безопасен.
--
-- Браузер не читает таблицы напрямую: RLS включён без политик, а все действия
-- идут через функции ниже. Учитель определяется по auth.uid(), студент — по
-- токену попытки, который он получает при входе по коду.

create table if not exists public.exams (
  id bigint generated always as identity primary key,
  teacher_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  type text not null,      -- quiz: тест (автопроверка); text: открытые вопросы; mixed: и то и другое
  status text not null default 'draft' check (status in ('draft', 'published', 'closed')),
  code text unique,
  created_at timestamptz not null default now(),
  published_at timestamptz
);
-- Добавлено позже: класс или группа (для анализа по классам).
alter table public.exams add column if not exists class_name text;
-- Экзамен в «Сообществе»: shared_at не пустой. Другие учителя видят вопросы и могут скопировать
-- экзамен себе черновиком (copied_from — откуда скопирован, для счётчика копий).
alter table public.exams add column if not exists shared_at timestamptz;
alter table public.exams add column if not exists share_note text;
alter table public.exams add column if not exists copied_from bigint references public.exams(id) on delete set null;
create index if not exists exams_shared on public.exams(shared_at) where shared_at is not null;
create index if not exists exams_copied_from on public.exams(copied_from) where copied_from is not null;
-- Добавлено позже: смешанный экзамен (тест + открытые вопросы) и перемешивание для каждого ученика.
alter table public.exams drop constraint if exists exams_type_check;
alter table public.exams add constraint exams_type_check check (type in ('quiz', 'text', 'mixed'));
alter table public.exams add column if not exists shuffle boolean not null default false;
-- Добавлено позже: разрешённые на экзамене инструменты (открываются панелями прямо на странице ученика).
--   calculator — научный калькулятор; gc — графический калькулятор с клавиатурой (как школьный);
--   graph — простой графический калькулятор; code — свободный запуск Python / Java;
--   periodic — таблица Менделеева; sheet — справочный лист учителя (его текст в tools_sheet).
alter table public.exams add column if not exists tools text[] not null default '{}';
alter table public.exams add column if not exists tools_sheet text;
-- Добавлено позже: строгий режим. Экзамен идёт на весь экран, копирование, вставка и правый клик
-- запрещены; после max_leaves уходов со страницы (null — без блокировки) работа ученика
-- блокируется (participants.locked_at), пока учитель её не разблокирует.
alter table public.exams add column if not exists strict_mode boolean not null default false;
alter table public.exams add column if not exists max_leaves int;
-- Добавлено позже: каждому ученику — свой вариант из pick_count случайных вопросов экзамена (null — все вопросы).
alter table public.exams add column if not exists pick_count int;
-- Добавлено позже: примерная оценка ученику сразу после сдачи.
--   off  — ученик видит только «Работа сдана»;
--   auto — примерный балл за то, что проверяется автоматически (тест, формулы, таблицы), открытые вопросы ждут учителя;
--   ai   — открытые вопросы и код сразу оценивает недорогая модель ИИ (функция grade, action "estimate").
-- Ученик видит только итог и предупреждение, что учитель может изменить оценку (верных ответов и комментариев — нет).
alter table public.exams add column if not exists instant_score text not null default 'ai';
alter table public.exams drop constraint if exists exams_instant_score_check;
alter table public.exams add constraint exams_instant_score_check check (instant_score in ('off', 'auto', 'ai'));

create table if not exists public.questions (
  id bigint generated always as identity primary key,
  exam_id bigint not null references public.exams(id) on delete cascade,
  position int not null,
  text text not null,
  options jsonb,          -- массив вариантов (только quiz)
  correct_index int       -- индекс верного варианта (только quiz)
);

-- Добавлено позже: максимальный балл и эталонный ответ / критерии (для оценки текстовых ответов).
alter table public.questions add column if not exists points int not null default 1;
alter table public.questions add column if not exists reference text;
-- Добавлено позже: вид вопроса.
--   choice    — один верный вариант из нескольких (correct_index);
--   truefalse — «Верно / Неверно» (options из двух подписей, correct_index 0 или 1);
--   order     — расставить по порядку (options в верном порядке, ответ — индексы через запятую);
--   text      — открытый ответ, оценивает учитель или ИИ;
--   code      — программа на Python или Java (code_lang): запускается в браузере,
--               оценивают тесты учителя (tests), ИИ или сам учитель;
--   formula   — формула или реакция (химия, физика, биология) с индексами: вписать пропуски
--               или написать целиком (spec); проверяется автоматически, учитель или ИИ могут исправить балл;
--   table     — «Заполни таблицу»: часть ячеек пустые (spec), проверка как у formula.
alter table public.questions add column if not exists kind text;
update public.questions q set kind = case when e.type = 'text' then 'text' else 'choice' end
  from public.exams e where e.id = q.exam_id and q.kind is null;
alter table public.questions alter column kind set default 'choice';
alter table public.questions alter column kind set not null;
alter table public.questions drop constraint if exists questions_kind_check;
alter table public.questions add constraint questions_kind_check check (kind in ('choice', 'truefalse', 'order', 'text', 'code', 'formula', 'table'));
-- Добавлено позже: вопросы с кодом. code_lang — python | java; starter — заготовка кода для ученика;
-- tests — [{ "input": "...", "output": "..." }]: что подать на вход и что программа должна вывести (ученик их не видит).
alter table public.questions add column if not exists code_lang text;
alter table public.questions add column if not exists starter text;
alter table public.questions add column if not exists tests jsonb;
-- Добавлено позже: критерии оценки (рубрика) открытого вопроса или кода:
-- [{ "text": "Названа главная мысль", "points": 2 }, ...]; баллы вопроса = сумма баллов критериев.
alter table public.questions add column if not exists rubric jsonb;
-- Добавлено позже: устройство вопроса formula или table (верные ответы внутри, ученику уходит без них):
--   formula, пропуски: { "mode": "blanks", "template": "2H₂ + [O₂] → 2H₂O", "chem": true, "cs": true }
--            — в [скобках] то, что вписывает ученик; варианты верного ответа через | ([O₂|O2]);
--   formula, целиком:  { "mode": "full", "answers": ["2H₂ + O₂ → 2H₂O"], "chem": true, "cs": true };
--   table:             { "rows": [[{"v": "Вещество"}, {"v": "Формула"}], [{"v": "Вода"}, {"v": "H₂O", "b": true}]],
--                        "header": true, "chem": false, "cs": false } — b: ячейку заполняет ученик, v — верный ответ.
-- chem — цифры после букв сами становятся индексами (H2O → H₂O), cs — учитывать регистр (Co ≠ CO).
-- Ответ ученика: для пропусков и таблицы — JSON-массив строк по порядку, для «целиком» — сама строка.
alter table public.questions add column if not exists spec jsonb;

create table if not exists public.participants (
  id bigint generated always as identity primary key,
  exam_id bigint not null references public.exams(id) on delete cascade,
  name text not null,
  token uuid not null unique default gen_random_uuid(),
  joined_at timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  submitted_at timestamptz
);
alter table public.participants add column if not exists locked_at timestamptz;
-- Оценка ИИ сразу после сдачи: когда запрошена и чем кончилась (pending | done | failed | skipped).
-- Одна попытка на работу, чтобы сдача не стала способом без конца тратить деньги на ИИ.
alter table public.participants add column if not exists estimate_at timestamptz;
alter table public.participants add column if not exists estimate_status text;

create table if not exists public.answers (
  participant_id bigint not null references public.participants(id) on delete cascade,
  question_id bigint not null references public.questions(id) on delete cascade,
  value text not null,
  updated_at timestamptz not null default now(),
  primary key (participant_id, question_id)
);

-- Оценка текстового ответа или кода. source: teacher (поставил учитель) | ai (предложил ИИ) | tests (тесты учителя).
create table if not exists public.grades (
  participant_id bigint not null references public.participants(id) on delete cascade,
  question_id bigint not null references public.questions(id) on delete cascade,
  score numeric not null,
  comment text,
  source text not null check (source in ('teacher', 'ai')),
  updated_at timestamptz not null default now(),
  primary key (participant_id, question_id)
);
alter table public.grades drop constraint if exists grades_source_check;
alter table public.grades add constraint grades_source_check check (source in ('teacher', 'ai', 'tests'));
-- Добавлено позже: баллы по каждому критерию рубрики, по порядку ([2, 0.5, 1]); score — их сумма.
alter table public.grades add column if not exists criteria jsonb;

-- Отзыв ученику по всему экзамену: сильные стороны, ошибки, что повторить.
-- source: ai (составил ИИ) | teacher (написал или исправил учитель).
create table if not exists public.feedback (
  participant_id bigint primary key references public.participants(id) on delete cascade,
  text text not null,
  source text not null check (source in ('teacher', 'ai')),
  updated_at timestamptz not null default now()
);

-- type: join | leave | return | paste | submit | lock | unlock
create table if not exists public.events (
  id bigint generated always as identity primary key,
  exam_id bigint not null references public.exams(id) on delete cascade,
  participant_id bigint not null references public.participants(id) on delete cascade,
  type text not null,
  detail jsonb,
  created_at timestamptz not null default now()
);

-- Библиотека учителя: эталонные ответы, конспекты, документы по темам.
-- Текст (content) ИИ использует при проверке экзаменов, к которым материал привязан;
-- файл (если есть) лежит в Supabase Storage, корзина library, папка <id учителя>.
create table if not exists public.materials (
  id bigint generated always as identity primary key,
  teacher_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  topic text,
  content text,
  file_path text,
  file_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.exam_materials (
  exam_id bigint not null references public.exams(id) on delete cascade,
  material_id bigint not null references public.materials(id) on delete cascade,
  primary key (exam_id, material_id)
);

create index if not exists exams_teacher on public.exams(teacher_id);
create index if not exists questions_exam on public.questions(exam_id, position);
create index if not exists participants_exam on public.participants(exam_id);
create index if not exists events_exam on public.events(exam_id, id);
create index if not exists events_participant on public.events(participant_id);
create index if not exists materials_teacher on public.materials(teacher_id);

alter table public.exams enable row level security;
alter table public.questions enable row level security;
alter table public.participants enable row level security;
alter table public.answers enable row level security;
alter table public.events enable row level security;
alter table public.grades enable row level security;
alter table public.materials enable row level security;
alter table public.exam_materials enable row level security;
alter table public.feedback enable row level security;

-- ---------- Настройки ----------

-- Вставка от стольких символов считается «большой».
create or replace function public.large_paste_chars() returns int
language sql immutable as $$ select 200 $$;

-- Студент без heartbeat дольше этого считается офлайн.
create or replace function public.online_window() returns interval
language sql immutable as $$ select interval '30 seconds' $$;

-- ---------- Вспомогательные (не вызываются из браузера) ----------

create or replace function public._exam_json(e public.exams) returns jsonb
language sql stable as $$
  select jsonb_build_object(
    'id', e.id, 'title', e.title, 'type', e.type, 'status', e.status, 'code', e.code,
    'createdAt', e.created_at, 'publishedAt', e.published_at, 'className', e.class_name, 'shuffle', e.shuffle,
    'tools', to_jsonb(e.tools), 'toolsSheet', e.tools_sheet,
    'strictMode', e.strict_mode, 'maxLeaves', e.max_leaves, 'pickCount', e.pick_count,
    'instantScore', e.instant_score)
$$;

create or replace function public._questions_json(p_exam_id bigint, p_with_answers boolean) returns jsonb
language sql stable as $$
  select coalesce(jsonb_agg(
    jsonb_strip_nulls(jsonb_build_object(
      'id', q.id, 'kind', q.kind, 'text', q.text, 'options', q.options, 'points', q.points,
      'correctIndex', case when p_with_answers then q.correct_index end,
      'reference', case when p_with_answers then q.reference end,
      'rubric', case when p_with_answers then q.rubric end,
      'lang', q.code_lang, 'starter', q.starter,
      'tests', case when p_with_answers then q.tests end,
      'spec', case when p_with_answers then q.spec end))
    order by q.position), '[]'::jsonb)
  from public.questions q where q.exam_id = p_exam_id
$$;

-- Вариант ученика: при pick_count — столько случайных вопросов экзамена, свои для каждого
-- ученика (seed — его токен) и одни и те же при перезагрузке; без pick_count — все вопросы.
create or replace function public._picked_ids(e public.exams, p_seed text) returns bigint[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(id), '{}') from (
    select id from questions where exam_id = e.id
    order by md5(p_seed || ':pick:' || id) limit e.pick_count) s
$$;

-- Вопросы, которые достались ученику.
create or replace function public._p_questions(p public.participants) returns setof public.questions
language sql stable security definer set search_path = public as $$
  select q.* from questions q join exams e on e.id = q.exam_id
  where q.exam_id = p.exam_id and (e.pick_count is null or q.id = any(_picked_ids(e, p.token::text)))
$$;

-- ---------- Формулы и таблицы: сравнение ответов ----------
-- Приводит запись к виду для сравнения: без пробелов, стрелки (->, =, ⟶) — «→», равновесие (<=>, ⇄) — «⇌»,
-- знаки умножения — «·», десятичная запятая — точка, без учёта регистра, если cs = false.
-- Слагаемые между «+» в каждой части реакции сортируются: «O₂ + 2H₂» = «2H₂ + O₂».
-- Тот же алгоритм — Sci.norm в public/science.js; менять оба вместе.
create or replace function public._sci_norm(s text, cs boolean) returns text
language plpgsql immutable as $$
declare
  v text := coalesce(s, '');
  res text := '';
  terms text[] := '{}';
  cur text := '';
  depth int := 0;
  ch text;
begin
  v := translate(v, '−–', '--');
  v := replace(replace(v, '<->', '⇌'), '<=>', '⇌');
  v := translate(v, '⇄↔', '⇌⇌');
  v := replace(replace(replace(v, '-->', '→'), '->', '→'), '=>', '→');
  v := translate(v, '⟶⇒=', '→→→');
  v := translate(v, '*×⋅∙', '····');
  v := regexp_replace(v, '(\d),(?=\d)', '\1.', 'g');
  v := regexp_replace(v, '\s+', '', 'g');
  if not coalesce(cs, false) then v := replace(lower(v), 'ё', 'е'); end if;
  for i in 1 .. length(v) loop
    ch := substr(v, i, 1);
    if ch in ('(', '[', '{') then depth := depth + 1;
    elsif ch in (')', ']', '}') then depth := greatest(depth - 1, 0); end if;
    if depth = 0 and ch in ('→', '⇌') then
      res := res || (select string_agg(x, '+' order by x collate "C") from unnest(array_append(terms, cur)) x) || ch;
      terms := '{}'; cur := '';
    elsif depth = 0 and ch = '+' then
      terms := array_append(terms, cur); cur := '';
    else
      cur := cur || ch;
    end if;
  end loop;
  return res || (select string_agg(x, '+' order by x collate "C") from unnest(array_append(terms, cur)) x);
end $$;

-- Совпадает ли ответ ученика с одним из верных (варианты через |).
create or replace function public._sci_match(expected text, given text, cs boolean) returns boolean
language sql immutable as $$
  select _sci_norm(given, cs) <> ''
     and exists (select 1 from unnest(string_to_array(coalesce(expected, ''), '|')) a where _sci_norm(a, cs) = _sci_norm(given, cs))
$$;

-- Верные ответы пропусков формулы: то, что в [скобках], по порядку.
create or replace function public._sci_blanks(template text) returns text[]
language sql immutable as $$
  select coalesce(array_agg(m[1] order by n), '{}')
  from regexp_matches(coalesce(template, ''), '\[([^][]*)\]', 'g') with ordinality t(m, n)
$$;

-- Верные ответы вопроса formula (пропуски) или table по порядку.
create or replace function public._sci_expected(q public.questions) returns text[]
language sql immutable as $$
  select case when q.kind = 'formula' then _sci_blanks(q.spec->>'template')
    else (select coalesce(array_agg(c.cell->>'v' order by r.rn, c.cn), '{}')
          from jsonb_array_elements(q.spec->'rows') with ordinality r(rw, rn)
          cross join lateral jsonb_array_elements(r.rw) with ordinality c(cell, cn)
          where c.cell->'b' = 'true'::jsonb) end
$$;

-- Автоматический балл за formula или table: доля верных пропусков или ячеек (с шагом 0.5),
-- а за формулу целиком — всё или ничего.
create or replace function public._auto_score(q public.questions, v text) returns numeric
language plpgsql immutable as $$
declare
  cs boolean := coalesce((q.spec->>'cs')::boolean, q.kind = 'formula');
  exp text[];
  given jsonb;
  ok int := 0;
  n int;
begin
  if v is null or q.spec is null or q.kind not in ('formula', 'table') then return 0; end if;
  if q.kind = 'formula' and q.spec->>'mode' = 'full' then
    return case when exists (select 1 from jsonb_array_elements_text(q.spec->'answers') a where _sci_match(a, v, cs))
                then q.points else 0 end;
  end if;
  begin
    given := v::jsonb;
  exception when others then
    return 0;
  end;
  if jsonb_typeof(given) <> 'array' then return 0; end if;
  exp := _sci_expected(q);
  n := coalesce(array_length(exp, 1), 0);
  if n = 0 then return 0; end if;
  for i in 1 .. n loop
    if _sci_match(exp[i], given->>(i - 1), cs) then ok := ok + 1; end if;
  end loop;
  return trim_scale(round(q.points * ok * 2.0 / n) / 2);
end $$;

-- Устройство вопроса formula или table для ученика — без верных ответов.
create or replace function public._student_spec(q public.questions) returns jsonb
language sql immutable as $$
  select case
    when q.kind = 'formula' and q.spec->>'mode' = 'blanks' then jsonb_strip_nulls(jsonb_build_object(
      'mode', 'blanks', 'chem', q.spec->'chem',
      'parts', to_jsonb(regexp_split_to_array(q.spec->>'template', '\[[^][]*\]'))))
    when q.kind = 'formula' then jsonb_strip_nulls(jsonb_build_object('mode', 'full', 'chem', q.spec->'chem'))
    when q.kind = 'table' then jsonb_strip_nulls(jsonb_build_object(
      'header', q.spec->'header', 'chem', q.spec->'chem',
      'rows', (select jsonb_agg((select jsonb_agg(case when c.cell->'b' = 'true'::jsonb then '{"b": true}'::jsonb else c.cell end order by c.cn)
                                 from jsonb_array_elements(r.rw) with ordinality c(cell, cn)) order by r.rn)
               from jsonb_array_elements(q.spec->'rows') with ordinality r(rw, rn))))
  end
$$;

-- Верен ли ответ на вопрос с автопроверкой (для открытого вопроса — null).
create or replace function public._is_correct(q public.questions, v text) returns boolean
language sql immutable as $$
  select case q.kind
    when 'text' then null
    when 'code' then null
    when 'formula' then _auto_score(q, v) = q.points
    when 'table' then _auto_score(q, v) = q.points
    when 'order' then v = (select string_agg(i::text, ',' order by i) from generate_series(0, jsonb_array_length(q.options) - 1) i)
    else v = q.correct_index::text end
$$;

-- Балл за вопрос: автопроверка или оценка учителя / ИИ (g) для открытого вопроса.
-- formula и table: оценка учителя или ИИ, если она есть, иначе автоматическая.
create or replace function public._q_score(q public.questions, v text, g numeric) returns numeric
language sql immutable as $$
  select case when q.kind in ('text', 'code') then g when q.kind in ('formula', 'table') then coalesce(g, _auto_score(q, v))
              when _is_correct(q, v) then q.points else 0 end
$$;

-- Вопросы для ученика: без верных ответов. Варианты приходят как {i, text}, где i — номер
-- варианта у учителя (его ученик и отправляет). Порядок для «расставь по порядку» всегда
-- перемешан; при включённом shuffle перемешаны и вопросы, и варианты. Перемешивание своё
-- для каждого ученика (seed — его токен) и не меняется при перезагрузке страницы.
create or replace function public._student_questions(e public.exams, p_seed text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  q questions;
  res jsonb := '[]'::jsonb;
  perm int[];
  n int;
begin
  for q in select * from questions where exam_id = e.id
             and (e.pick_count is null or id = any(_picked_ids(e, p_seed)))
           order by case when e.shuffle then md5(p_seed || ':q' || id) end, position loop
    if q.kind in ('text', 'code', 'formula', 'table') or q.options is null then
      res := res || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object('id', q.id, 'kind', q.kind, 'text', q.text, 'points', q.points,
        'lang', q.code_lang, 'starter', q.starter, 'spec', _student_spec(q))));
      continue;
    end if;
    n := jsonb_array_length(q.options);
    if q.kind = 'order' or (q.kind = 'choice' and e.shuffle) then
      select array_agg(i order by md5(p_seed || ':' || q.id || ':' || i)) into perm from generate_series(0, n - 1) i;
      -- для «по порядку» перемешанный список не должен совпасть с верным
      if q.kind = 'order' and perm = (select array_agg(i order by i) from generate_series(0, n - 1) i) then
        select array_agg(perm[k] order by k desc) into perm from generate_subscripts(perm, 1) k;
      end if;
    else
      select array_agg(i order by i) into perm from generate_series(0, n - 1) i;
    end if;
    res := res || jsonb_build_array(jsonb_build_object('id', q.id, 'kind', q.kind, 'text', q.text, 'points', q.points,
      'options', (select jsonb_agg(jsonb_build_object('i', perm[k], 'text', q.options->>perm[k]) order by k)
                  from generate_subscripts(perm, 1) k)));
  end loop;
  return res;
end $$;

-- Экзамен текущего учителя или ошибка.
create or replace function public._own_exam(p_exam_id bigint) returns public.exams
language plpgsql stable security definer set search_path = public as $$
declare e public.exams;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select * into e from exams where id = p_exam_id and teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
  return e;
end $$;

-- Попытка студента по токену; заодно отмечает, что он на связи.
create or replace function public._attempt(p_token uuid) returns public.participants
language plpgsql security definer set search_path = public as $$
declare p public.participants;
begin
  update participants set last_seen = now() where token = p_token returning * into p;
  if not found then raise exception 'unauthorized'; end if;
  return p;
end $$;

create or replace function public._add_event(p public.participants, p_type text, p_detail jsonb) returns void
language sql security definer set search_path = public as $$
  insert into events (exam_id, participant_id, type, detail) values (p.exam_id, p.id, p_type, p_detail)
$$;

create or replace function public._save_answers(p public.participants, p_answers jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_answers is null or jsonb_typeof(p_answers) <> 'object' then return; end if;
  insert into answers (participant_id, question_id, value, updated_at)
  select p.id, q.id, left(a.value, 50000), now()
  from jsonb_each_text(p_answers) a
  join _p_questions(p) q on q.id::text = a.key
  where a.value is not null
  on conflict (participant_id, question_id) do update set value = excluded.value, updated_at = excluded.updated_at;
end $$;

create or replace function public._check_writable(p public.participants) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if p.submitted_at is not null then raise exception 'already_submitted'; end if;
  if (select status from exams where id = p.exam_id) <> 'published' then raise exception 'exam_not_open'; end if;
  if p.locked_at is not null then raise exception 'attempt_locked'; end if;
end $$;

-- Сколько раз ученик уходил со страницы после последней разблокировки.
create or replace function public._leaves_since_unlock(p_participant_id bigint) returns bigint
language sql stable security definer set search_path = public as $$
  select count(*) from events
  where participant_id = p_participant_id and type = 'leave'
    and id > coalesce((select max(id) from events where participant_id = p_participant_id and type = 'unlock'), 0)
$$;

revoke execute on function public._sci_norm(text, boolean), public._sci_match(text, text, boolean), public._sci_blanks(text),
  public._sci_expected(public.questions), public._auto_score(public.questions, text), public._student_spec(public.questions)
  from public, anon, authenticated;

revoke execute on function public._is_correct(public.questions, text), public._q_score(public.questions, text, numeric),
  public._student_questions(public.exams, text), public._picked_ids(public.exams, text), public._p_questions(public.participants)
  from public, anon, authenticated;

revoke execute on function public._own_exam(bigint), public._attempt(uuid),
  public._add_event(public.participants, text, jsonb), public._save_answers(public.participants, jsonb),
  public._check_writable(public.participants), public._leaves_since_unlock(bigint)
  from public, anon, authenticated;

-- ---------- Учитель ----------

create or replace function public.list_exams() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((
    select jsonb_agg(_exam_json(e) || jsonb_strip_nulls(jsonb_build_object(
      'participantCount', (select count(*) from participants p where p.exam_id = e.id),
      'sharedAt', e.shared_at))   -- опубликован в «Сообществе»
      order by e.created_at desc)
    from exams e where e.teacher_id = auth.uid()), '[]'::jsonb);
end $$;

drop function if exists public.create_exam(text, text);
create or replace function public.create_exam(p_title text, p_type text, p_shuffle boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if coalesce(trim(p_title), '') = '' then raise exception 'title_required'; end if;
  if p_type not in ('quiz', 'text', 'mixed') or p_type is null then raise exception 'invalid_type'; end if;
  insert into exams (teacher_id, title, type, shuffle)
  values (auth.uid(), trim(p_title), p_type, coalesce(p_shuffle, false)) returning * into e;
  return _exam_json(e);
end $$;

-- Перемешивать вопросы и варианты для каждого ученика. Можно менять и во время экзамена.
create or replace function public.set_exam_shuffle(p_exam_id bigint, p_shuffle boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  update exams set shuffle = coalesce(p_shuffle, false) where id = e.id returning * into e;
  return _exam_json(e);
end $$;

-- Разрешённые инструменты и текст справочного листа. Можно менять и во время экзамена:
-- ученик увидит изменения, когда перезагрузит страницу.
create or replace function public.set_exam_tools(p_exam_id bigint, p_tools text[], p_sheet text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if exists (select from unnest(coalesce(p_tools, '{}')) x
             where x is null or x not in ('calculator', 'gc', 'graph', 'code', 'periodic', 'sheet')) then
    raise exception 'invalid_tool';
  end if;
  update exams set
    tools = (select coalesce(array_agg(distinct x order by x), '{}') from unnest(coalesce(p_tools, '{}')) x),
    tools_sheet = nullif(left(coalesce(p_sheet, ''), 20000), '')
  where id = e.id returning * into e;
  return _exam_json(e);
end $$;

-- Строгий режим и после скольких уходов блокировать работу (null — не блокировать).
create or replace function public.set_exam_strict(p_exam_id bigint, p_strict boolean, p_max_leaves int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if p_max_leaves is not null and (p_max_leaves < 1 or p_max_leaves > 100) then raise exception 'invalid_request'; end if;
  update exams set strict_mode = coalesce(p_strict, false), max_leaves = p_max_leaves where id = e.id returning * into e;
  return _exam_json(e);
end $$;

-- Варианты: каждому ученику p_count случайных вопросов экзамена (null — все вопросы).
-- Менять можно только в черновике, чтобы у учеников, уже начавших работу, не поменялись вопросы.
create or replace function public.set_exam_pick(p_exam_id bigint, p_count int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if e.status <> 'draft' then raise exception 'exam_locked'; end if;
  if p_count is not null and (p_count < 1 or p_count > 500) then raise exception 'invalid_request'; end if;
  update exams set pick_count = p_count where id = e.id returning * into e;
  return _exam_json(e);
end $$;

create or replace function public.get_exam(p_exam_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  return _exam_json(e) || jsonb_build_object(
    'questions', _questions_json(e.id, true),
    'materialIds', coalesce((select jsonb_agg(material_id order by material_id) from exam_materials where exam_id = e.id), '[]'::jsonb));
end $$;

-- Рубрика вопроса из JSON: [{ "text": "...", "points": 2 }, ...] или null, если её нет.
-- Баллы критериев — целые от 1, в сумме не больше 100 (это и есть баллы вопроса).
create or replace function public._norm_rubric(q jsonb) returns jsonb
language plpgsql immutable as $$
declare r jsonb := q->'rubric';
begin
  if r is null or jsonb_typeof(r) = 'null' or (jsonb_typeof(r) = 'array' and jsonb_array_length(r) = 0) then return null; end if;
  if jsonb_typeof(r) <> 'array' or jsonb_array_length(r) > 20
     or exists (select 1 from jsonb_array_elements(r) x
                where jsonb_typeof(x) <> 'object' or jsonb_typeof(x->'text') is distinct from 'string'
                   or trim(x->>'text') = '' or length(x->>'text') > 500
                   or jsonb_typeof(x->'points') is distinct from 'number'
                   or (x->>'points')::numeric <> floor((x->>'points')::numeric) or (x->>'points')::numeric < 1)
     or (select sum((x->>'points')::numeric) from jsonb_array_elements(r) x) > 100 then
    raise exception 'invalid_rubric';
  end if;
  return (select jsonb_agg(jsonb_build_object('text', trim(x->>'text'), 'points', (x->>'points')::int) order by n)
          from jsonb_array_elements(r) with ordinality t(x, n));
end $$;

-- Проверяет и очищает spec вопроса formula или table (см. questions.spec). Ошибки: invalid_formula, invalid_table.
create or replace function public._norm_spec(q jsonb, k text) returns jsonb
language plpgsql immutable as $$
declare
  s jsonb := q->'spec';
  tpl text;
  n int;
  w int;
  blanks text[];
begin
  if jsonb_typeof(s) is distinct from 'object' then
    raise exception '%', case when k = 'formula' then 'invalid_formula' else 'invalid_table' end;
  end if;
  if k = 'formula' then
    if s->>'mode' = 'blanks' then
      tpl := trim(coalesce(s->>'template', ''));
      blanks := _sci_blanks(tpl);
      if jsonb_typeof(s->'template') <> 'string' or length(tpl) > 2000 or cardinality(blanks) not between 1 and 50
         or exists (select 1 from unnest(blanks) b where trim(replace(b, '|', '')) = '') then
        raise exception 'invalid_formula';
      end if;
      return jsonb_build_object('mode', 'blanks', 'template', tpl,
        'chem', coalesce(s->'chem' = 'true'::jsonb, false), 'cs', coalesce(s->'cs' <> 'false'::jsonb, true));
    elsif s->>'mode' = 'full' then
      if jsonb_typeof(s->'answers') <> 'array'
         or exists (select 1 from jsonb_array_elements(s->'answers') a where jsonb_typeof(a) <> 'string' or length(a #>> '{}') > 1000)
         or (select count(*) from jsonb_array_elements_text(s->'answers') a where trim(a) <> '') not between 1 and 20 then
        raise exception 'invalid_formula';
      end if;
      return jsonb_build_object('mode', 'full',
        'answers', (select jsonb_agg(trim(a) order by i) from jsonb_array_elements_text(s->'answers') with ordinality t(a, i) where trim(a) <> ''),
        'chem', coalesce(s->'chem' = 'true'::jsonb, false), 'cs', coalesce(s->'cs' <> 'false'::jsonb, true));
    end if;
    raise exception 'invalid_formula';
  end if;
  -- table
  if jsonb_typeof(s->'rows') is distinct from 'array' then raise exception 'invalid_table'; end if;
  n := jsonb_array_length(s->'rows');
  w := case when n > 0 and jsonb_typeof(s->'rows'->0) = 'array' then jsonb_array_length(s->'rows'->0) end;
  if n not between 1 and 30 or w is null or w not between 1 and 10
     or exists (select 1 from jsonb_array_elements(s->'rows') r where jsonb_typeof(r) <> 'array' or jsonb_array_length(r) <> w
                or exists (select 1 from jsonb_array_elements(r) c
                           where jsonb_typeof(c) <> 'object' or (c ? 'v' and jsonb_typeof(c->'v') <> 'string')
                              or length(c->>'v') > 500
                              or (c->'b' = 'true'::jsonb and trim(replace(coalesce(c->>'v', ''), '|', '')) = '')))
     or not exists (select 1 from jsonb_array_elements(s->'rows') r, jsonb_array_elements(r) c where c->'b' = 'true'::jsonb) then
    raise exception 'invalid_table';
  end if;
  return jsonb_build_object(
    'rows', (select jsonb_agg((select jsonb_agg(case when c->'b' = 'true'::jsonb
                                                     then jsonb_build_object('v', trim(c->>'v'), 'b', true)
                                                     else jsonb_build_object('v', trim(coalesce(c->>'v', ''))) end order by cn)
                               from jsonb_array_elements(r) with ordinality t2(c, cn)) order by rn)
             from jsonb_array_elements(s->'rows') with ordinality t(r, rn)),
    'header', coalesce(s->'header' = 'true'::jsonb, false),
    'chem', coalesce(s->'chem' = 'true'::jsonb, false), 'cs', coalesce(s->'cs' = 'true'::jsonb, false));
end $$;

-- Проверяет один вопрос из JSON и возвращает его вид (kind). p_type — тип экзамена
-- (quiz | text | mixed); null — любой вид (банк вопросов).
create or replace function public._check_question(q jsonb, p_type text) returns text
language plpgsql immutable as $$
declare
  opts jsonb;
  k text;
begin
  if jsonb_typeof(q) <> 'object' or coalesce(trim(q->>'text'), '') = '' then raise exception 'question_text_required'; end if;
  if q ? 'points' and (jsonb_typeof(q->'points') is distinct from 'number'
     or (q->>'points')::numeric <> floor((q->>'points')::numeric)
     or (q->>'points')::numeric not between 1 and 100) then
    raise exception 'invalid_points';
  end if;
  k := coalesce(q->>'kind', case when p_type = 'text' then 'text' else 'choice' end);
  -- formula и table — в экзаменах любого типа
  if k not in ('choice', 'truefalse', 'order', 'text', 'code', 'formula', 'table')
     or (p_type = 'quiz' and k in ('text', 'code')) or (p_type = 'text' and k not in ('text', 'code', 'formula', 'table')) then
    raise exception 'invalid_kind';
  end if;
  if k = 'code' then
    if coalesce(q->>'lang', '') not in ('python', 'java') then raise exception 'invalid_code_lang'; end if;
    if q ? 'tests' and jsonb_typeof(q->'tests') <> 'null' and (jsonb_typeof(q->'tests') <> 'array'
       or jsonb_array_length(q->'tests') > 30
       or exists (select 1 from jsonb_array_elements(q->'tests') x
                  where jsonb_typeof(x) <> 'object' or jsonb_typeof(x->'output') is distinct from 'string'
                     or (x ? 'input' and jsonb_typeof(x->'input') <> 'string')
                     or length(x->>'input') > 10000 or length(x->>'output') > 10000)) then
      raise exception 'invalid_tests';
    end if;
  end if;
  if k in ('text', 'code') then
    perform _norm_rubric(q);
  elsif k in ('formula', 'table') then
    perform _norm_spec(q, k);
  else
    opts := q->'options';
    if opts is null or jsonb_typeof(opts) <> 'array' or jsonb_array_length(opts) < 2
       or (k = 'truefalse' and jsonb_array_length(opts) <> 2)
       or exists (select 1 from jsonb_array_elements(opts) o where jsonb_typeof(o) <> 'string' or trim(o #>> '{}') = '') then
      raise exception 'quiz_needs_options';
    end if;
  end if;
  if k in ('choice', 'truefalse') then
    if jsonb_typeof(q->'correctIndex') is distinct from 'number'
       or (q->>'correctIndex')::numeric <> floor((q->>'correctIndex')::numeric)
       or (q->>'correctIndex')::int not between 0 and jsonb_array_length(opts) - 1 then
      raise exception 'quiz_needs_correct';
    end if;
  end if;
  return k;
end $$;

-- Поля вопроса для записи в таблицу (общие для экзамена и банка вопросов). Вопрос уже проверен _check_question.
drop function if exists public._question_fields(jsonb, text);
create or replace function public._question_fields(q jsonb, k text)
returns table (options jsonb, correct_index int, points int, reference text, rubric jsonb, code_lang text, starter text, tests jsonb, spec jsonb)
language sql immutable as $$
  select
    case when k in ('choice', 'truefalse', 'order') then (select jsonb_agg(trim(o) order by n) from jsonb_array_elements_text(q->'options') with ordinality t(o, n)) end,
    case when k in ('choice', 'truefalse') then (q->>'correctIndex')::int end,
    case when k in ('text', 'code') and _norm_rubric(q) is not null
         then (select sum((x->>'points')::int) from jsonb_array_elements(_norm_rubric(q)) x)::int
         else coalesce((q->>'points')::int, 1) end,
    nullif(left(trim(coalesce(q->>'reference', '')), 5000), ''),
    case when k in ('text', 'code') then _norm_rubric(q) end,
    case when k = 'code' then q->>'lang' end,
    case when k = 'code' then nullif(left(coalesce(q->>'starter', ''), 20000), '') end,
    case when k = 'code' and jsonb_typeof(q->'tests') = 'array' and jsonb_array_length(q->'tests') > 0 then
      (select jsonb_agg(jsonb_build_object('input', coalesce(x->>'input', ''), 'output', x->>'output') order by n)
       from jsonb_array_elements(q->'tests') with ordinality t(x, n)) end,
    case when k in ('formula', 'table') then _norm_spec(q, k) end
$$;

-- Сохраняет название и весь список вопросов черновика целиком.
-- p_questions: [{ "kind": "choice", "text": "...", "options": ["a","b"], "correctIndex": 0, "points": 1, "reference": "..." }, ...]
-- kind по умолчанию: choice в тесте, text в экзамене с открытыми вопросами.
-- Вопрос с кодом: { "kind": "code", "lang": "python", "starter": "...", "tests": [{"input": "2 3", "output": "5"}], ... }
-- (только в экзаменах с открытыми вопросами и смешанных).
-- Открытый вопрос и код могут иметь рубрику: "rubric": [{"text": "...", "points": 2}]; тогда баллы вопроса — её сумма.
create or replace function public.save_exam(p_exam_id bigint, p_title text, p_questions jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  e exams := _own_exam(p_exam_id);
  q jsonb;
  k text;
  idx int := 0;
begin
  if e.status <> 'draft' then raise exception 'exam_locked'; end if;
  if coalesce(trim(p_title), '') = '' then raise exception 'title_required'; end if;
  if p_questions is null or jsonb_typeof(p_questions) <> 'array' then raise exception 'invalid_questions'; end if;

  for q in select value from jsonb_array_elements(p_questions) loop
    perform _check_question(q, e.type);
  end loop;

  update exams set title = trim(p_title) where id = e.id;
  delete from questions where exam_id = e.id;
  for q in select value from jsonb_array_elements(p_questions) loop
    k := _check_question(q, e.type);
    insert into questions (exam_id, position, kind, text, options, correct_index, points, reference, rubric, code_lang, starter, tests, spec)
    select e.id, idx, k, trim(q->>'text'), f.* from _question_fields(q, k) f;
    idx := idx + 1;
  end loop;
  return get_exam(e.id);
end $$;

-- «Подтвердить»: фиксирует вопросы и выдаёт код экзамена.
create or replace function public.publish_exam(p_exam_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if e.status <> 'draft' then raise exception 'exam_locked'; end if;
  if not exists (select 1 from questions where exam_id = e.id) then raise exception 'no_questions'; end if;
  -- _new_code (ниже, в разделе «Классная работа») не повторяет коды экзаменов и классных работ.
  update exams set status = 'published', code = _new_code(), published_at = now() where id = e.id returning * into e;
  return _exam_json(e);
end $$;

create or replace function public.close_exam(p_exam_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if e.status <> 'published' then raise exception 'exam_not_open'; end if;
  update exams set status = 'closed' where id = e.id returning * into e;
  return _exam_json(e);
end $$;

-- Копия экзамена — новый черновик с теми же вопросами, классом, перемешиванием, инструментами и материалами.
-- Ответы учеников и оценки не копируются. Копировать можно экзамен в любом статусе.
create or replace function public.copy_exam(p_exam_id bigint, p_title text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  e exams := _own_exam(p_exam_id);
  c exams;
begin
  if coalesce(trim(p_title), '') = '' then raise exception 'title_required'; end if;
  insert into exams (teacher_id, title, type, class_name, shuffle, strict_mode, max_leaves, tools, tools_sheet, pick_count, instant_score)
  values (e.teacher_id, left(trim(p_title), 200), e.type, e.class_name, e.shuffle, e.strict_mode, e.max_leaves, e.tools, e.tools_sheet, e.pick_count, e.instant_score)
  returning * into c;
  insert into questions (exam_id, position, kind, text, options, correct_index, points, reference, rubric, code_lang, starter, tests, spec)
  select c.id, position, kind, text, options, correct_index, points, reference, rubric, code_lang, starter, tests, spec
  from questions where exam_id = e.id order by position;
  insert into exam_materials (exam_id, material_id) select c.id, material_id from exam_materials where exam_id = e.id;
  return _exam_json(c);
end $$;

create or replace function public.delete_exam(p_exam_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  delete from exams where id = e.id;
end $$;

-- Мониторинг: участники со сводкой + события с id больше p_after.
create or replace function public.exam_monitor(p_exam_id bigint, p_after bigint default 0) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  e exams := _own_exam(p_exam_id);
  qs jsonb := _questions_json(e.id, true);
begin
  return jsonb_build_object(
    'exam', _exam_json(e),
    'largePasteChars', large_paste_chars(),
    'questionCount', least(jsonb_array_length(qs), coalesce(e.pick_count, jsonb_array_length(qs))),
    'participants', coalesce((
      select jsonb_agg(row order by joined_at) from (
        select p.joined_at, jsonb_strip_nulls(jsonb_build_object(
          'id', p.id,
          'name', p.name,
          'joinedAt', p.joined_at,
          'lastSeen', p.last_seen,
          'submittedAt', p.submitted_at,
          'status', case
            when p.submitted_at is not null then 'submitted'
            when p.locked_at is not null then 'locked'
            when now() - p.last_seen > online_window() then 'offline'
            when (select ev.type from events ev where ev.participant_id = p.id and ev.type in ('leave', 'return')
                  order by ev.id desc limit 1) = 'leave' then 'away'
            else 'online' end,
          'leaveCount', (select count(*) from events ev where ev.participant_id = p.id and ev.type = 'leave'),
          'awayMs', (select coalesce(sum((ev.detail->>'awayMs')::bigint), 0) from events ev
                     where ev.participant_id = p.id and ev.type = 'return'),
          'largePasteCount', (select count(*) from events ev where ev.participant_id = p.id and ev.type = 'paste'
                              and (ev.detail->>'large')::boolean),
          'answeredCount', (select count(*) from answers a where a.participant_id = p.id),
          'score', case when e.type <> 'text' and p.submitted_at is not null then jsonb_build_object(
            'correct', (select count(*) from questions q join answers a on a.question_id = q.id and a.participant_id = p.id
                        where q.exam_id = e.id and _is_correct(q, a.value)),
            'total', (select count(*) from _p_questions(p) q where q.kind not in ('text', 'code'))) end
        )) as row
        from participants p where p.exam_id = e.id
      ) s), '[]'::jsonb),
    'events', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', ev.id, 'type', ev.type, 'detail', ev.detail, 'createdAt', ev.created_at,
        'participantId', p.id, 'name', p.name) order by ev.id)
      from (select * from events where exam_id = e.id and id > coalesce(p_after, 0) order by id limit 500) ev
      join participants p on p.id = ev.participant_id), '[]'::jsonb)
  );
end $$;

-- Ответы и оценки по каждому студенту.
-- Вопросы теста оцениваются автоматически (верный ответ = баллы вопроса),
-- открытые — по таблице grades (учитель или ИИ).
create or replace function public.exam_results(p_exam_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  return jsonb_build_object(
    'exam', _exam_json(e),
    'questions', _questions_json(e.id, true),
    'materials', coalesce((
      select jsonb_agg(jsonb_build_object('id', m.id, 'title', m.title, 'topic', m.topic, 'content', m.content) order by m.title)
      from exam_materials em join materials m on m.id = em.material_id where em.exam_id = e.id), '[]'::jsonb),
    'maxScore', (select coalesce(sum(points), 0) from questions where exam_id = e.id),
    'participants', coalesce((
      select jsonb_agg(r.row order by r.name) from (
        select p.name, jsonb_build_object(
          'id', p.id,
          'name', p.name,
          'joinedAt', p.joined_at,
          'submittedAt', p.submitted_at,
          'feedback', (select jsonb_build_object('text', f.text, 'source', f.source, 'updatedAt', f.updated_at)
                       from feedback f where f.participant_id = p.id),
          'answers', coalesce((
            select jsonb_object_agg(q.id::text, jsonb_strip_nulls(jsonb_build_object(
              'value', a.value,
              'score', _q_score(q, a.value, g.score),
              'comment', g.comment,
              'criteria', g.criteria,
              'source', case when q.kind in ('formula', 'table') then coalesce(g.source, 'auto')
                             when q.kind not in ('text', 'code') then 'auto' else g.source end,
              'auto', case when q.kind in ('formula', 'table') then _auto_score(q, a.value) end)))
            from _p_questions(p) q
            left join answers a on a.question_id = q.id and a.participant_id = p.id
            left join grades g on g.question_id = q.id and g.participant_id = p.id
            where a.value is not null or g.score is not null), '{}'::jsonb),
          'total', (
            select sum(_q_score(q, a.value, g.score))
            from _p_questions(p) q
            left join answers a on a.question_id = q.id and a.participant_id = p.id
            left join grades g on g.question_id = q.id and g.participant_id = p.id),
          'gradedCount', (select count(*) from _p_questions(p) q
                          left join grades g on g.question_id = q.id and g.participant_id = p.id
                          where q.kind not in ('text', 'code') or g.score is not null),
          -- при вариантах (pick_count) у каждого ученика свои вопросы и свой максимум
          'questionIds', case when e.pick_count is not null then (select jsonb_agg(q.id) from _p_questions(p) q) end,
          'maxScore', (select coalesce(sum(q.points), 0) from _p_questions(p) q)
        ) as row
        from participants p where p.exam_id = e.id
      ) r), '[]'::jsonb));
end $$;

-- Баллы по критериям рубрики: массив чисел той же длины, что рубрика вопроса, каждое от 0 до баллов
-- критерия с шагом 0.5. Иначе (или если у вопроса нет рубрики) — null.
create or replace function public._clean_criteria(q public.questions, c jsonb) returns jsonb
language sql immutable as $$
  select case when q.rubric is not null and jsonb_typeof(c) = 'array' and jsonb_array_length(c) = jsonb_array_length(q.rubric)
              and not exists (select 1 from jsonb_array_elements(c) x where jsonb_typeof(x) <> 'number') then
    (select jsonb_agg(trim_scale(greatest(0, least((r->>'points')::numeric, round((c->>(n - 1)::int)::numeric * 2) / 2))) order by n)
     from jsonb_array_elements(q.rubric) with ordinality t(r, n)) end
$$;

-- Сумма баллов по критериям.
create or replace function public._criteria_sum(c jsonb) returns numeric
language sql immutable as $$ select (select sum(x::numeric) from jsonb_array_elements_text(c) x) $$;

revoke execute on function public._norm_rubric(jsonb), public._check_question(jsonb, text), public._question_fields(jsonb, text),
  public._norm_spec(jsonb, text),
  public._clean_criteria(public.questions, jsonb), public._criteria_sum(jsonb)
  from public, anon, authenticated;

-- Учитель ставит или исправляет оценку текстового ответа. p_criteria — баллы по критериям рубрики
-- (если они переданы и подходят к рубрике, оценка — их сумма).
drop function if exists public.set_grade(bigint, bigint, numeric, text);
create or replace function public.set_grade(p_participant_id bigint, p_question_id bigint, p_score numeric, p_comment text default null,
  p_criteria jsonb default null)
returns void
language plpgsql security definer set search_path = public as $$
declare
  p participants;
  q questions;
  e exams;
  c jsonb;
begin
  select * into p from participants where id = p_participant_id;
  if not found then raise exception 'not_found'; end if;
  e := _own_exam(p.exam_id);
  select * into q from questions where id = p_question_id and exam_id = e.id;
  if not found then raise exception 'not_found'; end if;
  if q.kind not in ('text', 'code', 'formula', 'table') then raise exception 'not_gradable'; end if;
  -- formula и table: пустой балл — снова автоматическая проверка
  if p_score is null and q.kind in ('formula', 'table') then
    delete from grades where participant_id = p.id and question_id = q.id;
    return;
  end if;
  c := _clean_criteria(q, p_criteria);
  if c is not null then p_score := _criteria_sum(c); end if;
  if p_score is null or p_score < 0 or p_score > q.points then raise exception 'invalid_score'; end if;
  insert into grades (participant_id, question_id, score, comment, source, criteria, updated_at)
  values (p.id, q.id, p_score, nullif(left(trim(coalesce(p_comment, '')), 5000), ''), 'teacher', c, now())
  on conflict (participant_id, question_id) do update
    set score = excluded.score, comment = excluded.comment, source = 'teacher', criteria = excluded.criteria, updated_at = now();
end $$;

-- Сохраняет оценки ИИ (вызывается из функции supabase/functions/grade).
-- Оценки, которые учитель поставил сам или посчитали тесты, ИИ не перезаписывает.
-- p_grades: [{ "participantId": 1, "questionId": 2, "score": 3.5, "comment": "...", "criteria": [2, 1.5] }, ...]
-- criteria (необязательно) — баллы по критериям рубрики; если они подходят, оценка — их сумма.
create or replace function public.save_ai_grades(p_exam_id bigint, p_grades jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  e exams := _own_exam(p_exam_id);
  n int;
begin
  if e.type = 'quiz' and not exists (select 1 from questions where exam_id = e.id and kind in ('formula', 'table')) then
    raise exception 'not_gradable';
  end if;
  if p_grades is null or jsonb_typeof(p_grades) <> 'array' then raise exception 'invalid_grades'; end if;
  insert into grades (participant_id, question_id, score, comment, source, criteria, updated_at)
  select p.id, q.id,
         trim_scale(greatest(0, least(q.points, coalesce(_criteria_sum(c.v), round((g->>'score')::numeric * 2) / 2)))),
         nullif(left(trim(coalesce(g->>'comment', '')), 5000), ''),
         'ai', c.v, now()
  from jsonb_array_elements(p_grades) g
  join participants p on p.id = (g->>'participantId')::bigint and p.exam_id = e.id
  join questions q on q.id = (g->>'questionId')::bigint and q.exam_id = e.id and q.kind in ('text', 'code', 'formula', 'table')
  cross join lateral (select _clean_criteria(q, g->'criteria') as v) c
  where jsonb_typeof(g->'score') = 'number' and q.id in (select pq.id from _p_questions(p) pq)
  on conflict (participant_id, question_id) do update
    set score = excluded.score, comment = excluded.comment, source = 'ai', criteria = excluded.criteria, updated_at = now()
    where grades.source = 'ai';
  get diagnostics n = row_count;
  return n;
end $$;

-- Сохраняет баллы за код по тестам учителя. Тесты запускаются в браузере учителя
-- на странице «Ответы и оценки»; оценку, поставленную учителем вручную, они не трогают.
-- p_grades: [{ "participantId": 1, "questionId": 2, "score": 1.5, "comment": "Тесты: 3 из 4" }, ...]
create or replace function public.save_test_grades(p_exam_id bigint, p_grades jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  e exams := _own_exam(p_exam_id);
  n int;
begin
  if p_grades is null or jsonb_typeof(p_grades) <> 'array' then raise exception 'invalid_grades'; end if;
  insert into grades (participant_id, question_id, score, comment, source, updated_at)
  select p.id, q.id,
         trim_scale(greatest(0, least(q.points, round((g->>'score')::numeric * 2) / 2))),
         nullif(left(trim(coalesce(g->>'comment', '')), 5000), ''),
         'tests', now()
  from jsonb_array_elements(p_grades) g
  join participants p on p.id = (g->>'participantId')::bigint and p.exam_id = e.id
  join questions q on q.id = (g->>'questionId')::bigint and q.exam_id = e.id and q.kind = 'code'
  where jsonb_typeof(g->'score') = 'number'
  on conflict (participant_id, question_id) do update
    set score = excluded.score, comment = excluded.comment, source = 'tests', criteria = null, updated_at = now()
    where grades.source in ('ai', 'tests');
  get diagnostics n = row_count;
  return n;
end $$;

-- Сохраняет отзыв ученику. p_source: teacher (учитель на странице результатов)
-- или ai (функция supabase/functions/grade). Пустой текст удаляет отзыв.
create or replace function public.save_feedback(p_participant_id bigint, p_text text, p_source text default 'teacher')
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  p participants;
  v text := left(trim(coalesce(p_text, '')), 10000);
begin
  if p_source not in ('teacher', 'ai') then raise exception 'invalid_request'; end if;
  select * into p from participants where id = p_participant_id;
  if not found then raise exception 'not_found'; end if;
  perform _own_exam(p.exam_id);
  if v = '' then
    delete from feedback where participant_id = p.id;
    return null;
  end if;
  insert into feedback (participant_id, text, source, updated_at) values (p.id, v, p_source, now())
  on conflict (participant_id) do update set text = excluded.text, source = excluded.source, updated_at = now();
  return jsonb_build_object('text', v, 'source', p_source, 'updatedAt', now());
end $$;

-- Учитель удаляет ученика из своего экзамена вместе с его ответами, оценками,
-- отзывом и событиями (они удаляются каскадом). Других учеников это не касается.
create or replace function public.delete_participant(p_participant_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare p participants;
begin
  select * into p from participants where id = p_participant_id;
  if not found then raise exception 'not_found'; end if;
  perform _own_exam(p.exam_id);
  delete from participants where id = p.id;
end $$;

-- Снимает блокировку строгого режима: ученик продолжает работу, счёт уходов начинается заново.
create or replace function public.unlock_participant(p_participant_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare p participants;
begin
  select * into p from participants where id = p_participant_id;
  if not found then raise exception 'not_found'; end if;
  perform _own_exam(p.exam_id);
  if p.locked_at is null then return; end if;
  update participants set locked_at = null where id = p.id;
  perform _add_event(p, 'unlock', null);
end $$;

-- ---------- Студент (без аккаунта: код + имя) ----------

create or replace function public.exam_by_code(p_code text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams;
begin
  select * into e from exams where code = upper(trim(p_code));
  if not found then raise exception 'exam_not_found'; end if;
  return jsonb_build_object('title', e.title, 'type', e.type, 'status', e.status, 'code', e.code);
end $$;

create or replace function public.join_exam(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  e exams;
  p participants;
begin
  select * into e from exams where code = upper(trim(p_code));
  if not found then raise exception 'exam_not_found'; end if;
  if e.status <> 'published' then raise exception 'exam_not_open'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'name_required'; end if;
  insert into participants (exam_id, name) values (e.id, left(trim(p_name), 100)) returning * into p;
  perform _add_event(p, 'join', null);
  return p.token;
end $$;

create or replace function public.get_attempt(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  p participants := _attempt(p_token);
  e exams;
begin
  select * into e from exams where id = p.exam_id;
  return jsonb_build_object(
    'name', p.name,
    'submitted', p.submitted_at is not null,
    'exam', jsonb_build_object('title', e.title, 'type', e.type, 'status', e.status,
      'tools', _attempt_tools(p)->'tools', 'toolsSheet', _attempt_tools(p)->'toolsSheet',
      'toolRequests', _attempt_tools(p)->'requests',
      'strictMode', e.strict_mode, 'maxLeaves', e.max_leaves),
    'locked', p.locked_at is not null,
    'leaveCount', _leaves_since_unlock(p.id),
    'estimate', _attempt_estimate(p),
    'questions', _student_questions(e, p.token::text),
    'answers', coalesce((select jsonb_object_agg(a.question_id::text, a.value) from answers a where a.participant_id = p.id), '{}'::jsonb));
end $$;

create or replace function public.save_answers(p_token uuid, p_answers jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare p participants := _attempt(p_token);
begin
  perform _check_writable(p);
  perform _save_answers(p, p_answers);
end $$;

create or replace function public.heartbeat(p_token uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform _attempt(p_token);
end $$;

-- p_type: leave {reason} | return {awayMs} | paste {text, questionId, blocked}
-- В строгом режиме уход номер max_leaves блокирует работу (событие lock).
create or replace function public.log_event(p_token uuid, p_type text, p_detail jsonb default '{}') returns void
language plpgsql security definer set search_path = public as $$
declare
  p participants := _attempt(p_token);
  d jsonb := coalesce(p_detail, '{}'::jsonb);
  pasted text;
  len int;
  last_focus text;
  e exams;
begin
  if p.submitted_at is not null then return; end if;
  -- уход и возвращение чередуются: повторный «ушёл» или «вернулся» без ухода не пишем
  select type into last_focus from events
  where participant_id = p.id and type in ('leave', 'return') order by id desc limit 1;
  if p_type = 'leave' and last_focus = 'leave' then return; end if;
  if p_type = 'return' and last_focus is distinct from 'leave' then return; end if;
  if p_type = 'leave' then
    perform _add_event(p, 'leave', jsonb_build_object('reason', left(coalesce(d->>'reason', 'hidden'), 20)));
    select * into e from exams where id = p.exam_id;
    if e.strict_mode and e.max_leaves is not null and p.locked_at is null and e.status = 'published'
       and _leaves_since_unlock(p.id) >= e.max_leaves then
      update participants set locked_at = now() where id = p.id;
      perform _add_event(p, 'lock', jsonb_build_object('leaves', e.max_leaves));
    end if;
  elsif p_type = 'return' then
    perform _add_event(p, 'return', jsonb_build_object(
      'awayMs', greatest(0, least(coalesce((d->>'awayMs')::numeric, 0), 86400000))::bigint));
  elsif p_type = 'paste' then
    pasted := coalesce(d->>'text', '');
    len := length(pasted);
    perform _add_event(p, 'paste', jsonb_build_object(
      'length', len,
      'large', len >= large_paste_chars() and d->'blocked' is distinct from 'true'::jsonb,
      'blocked', coalesce(d->'blocked' = 'true'::jsonb, false),
      'questionId', case when jsonb_typeof(d->'questionId') = 'number' then (d->>'questionId')::bigint end,
      'snippet', left(pasted, 500)));
  else
    raise exception 'invalid_event';
  end if;
end $$;

create or replace function public.submit_attempt(p_token uuid, p_answers jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare p participants := _attempt(p_token);
begin
  perform _check_writable(p);
  perform _save_answers(p, p_answers);
  update participants set submitted_at = now() where id = p.id;
  perform _add_event(p, 'submit', null);
end $$;

-- ---------- Профиль, анализ по классам, библиотека ----------

-- Баллы каждого участника экзамена. graded — сколько вопросов уже оценено
-- (вопросы теста — все сразу, открытые — по таблице grades).
-- max и qn — максимум и число вопросов варианта этого ученика.
drop function if exists public._participant_scores(bigint);
create or replace function public._participant_scores(p_exam_id bigint)
returns table (participant_id bigint, name text, submitted boolean, total numeric, graded bigint, max numeric, qn bigint)
language sql stable security definer set search_path = public as $$
  select p.id, p.name, p.submitted_at is not null,
    coalesce(sum(_q_score(q, a.value, g.score)), 0),
    count(q.id) filter (where q.kind not in ('text', 'code') or g.score is not null),
    coalesce(sum(q.points), 0), count(q.id)
  from participants p
  left join lateral _p_questions(p) q on true
  left join answers a on a.question_id = q.id and a.participant_id = p.id
  left join grades g on g.question_id = q.id and g.participant_id = p.id
  where p.exam_id = p_exam_id
  group by p.id, p.name, p.submitted_at
$$;

-- Сводка экзамена: сколько сдали и средний процент по полностью оценённым работам.
create or replace function public._exam_summary(e public.exams) returns jsonb
language sql stable security definer set search_path = public as $$
  with m as (select coalesce(sum(points), 0) as max, count(*) as qn from questions where exam_id = e.id),
       s as (select * from _participant_scores(e.id))
  select _exam_json(e) || jsonb_build_object(
    'maxScore', m.max,
    'participants', (select count(*) from s),
    'submitted', (select count(*) from s where s.submitted),
    'graded', (select count(*) from s where s.submitted and s.graded = s.qn and s.qn > 0),
    'avgPercent', (select round(avg(s.total * 100.0 / nullif(s.max, 0)), 1) from s
                   where s.submitted and s.graded = s.qn and s.qn > 0))
  from m
$$;

-- Результаты всех учеников учителя: одна строка на участника
-- (экзамен без участников — одна строка с пустым именем).
-- pct — процент от максимума, только если работа сдана и полностью оценена.
create or replace function public._teacher_results(p_teacher uuid)
returns table (cls text, exam_id bigint, created_at timestamptz, name text, pct numeric)
language sql stable security definer set search_path = public as $$
  select coalesce(e.class_name, ''), e.id, e.created_at, s.name,
    case when s.submitted and s.graded = s.qn and s.qn > 0 and s.max > 0 then s.total * 100.0 / s.max end
  from exams e
  left join lateral _participant_scores(e.id) s on true
  where e.teacher_id = p_teacher
$$;

-- Профиль учителя: все экзамены со сводкой, классы и ученики по классам.
create or replace function public.teacher_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return jsonb_build_object(
    'exams', coalesce((select jsonb_agg(_exam_summary(e) order by e.created_at desc)
                       from exams e where e.teacher_id = auth.uid()), '[]'::jsonb),
    'materials', (select count(*) from materials where teacher_id = auth.uid()),
    'students', (select count(distinct lower(r.name)) from _teacher_results(auth.uid()) r),
    'classes', coalesce((
      with r as (select * from _teacher_results(auth.uid())),
      st as (
        select r.cls, min(r.name) as name, count(distinct r.exam_id) as exams,
               round(avg(r.pct), 1) as avg_pct,
               round((array_agg(r.pct order by r.created_at desc) filter (where r.pct is not null))[1], 1) as last_pct
        from r where r.name is not null group by r.cls, lower(r.name)),
      c as (
        select r.cls, count(distinct r.exam_id) as exams, count(distinct lower(r.name)) as students,
               round(avg(r.pct), 1) as avg_pct
        from r group by r.cls)
      select jsonb_agg(jsonb_build_object(
        'className', c.cls, 'exams', c.exams, 'students', c.students, 'avgPercent', c.avg_pct,
        'studentList', (select jsonb_agg(jsonb_build_object(
                          'name', st.name, 'exams', st.exams, 'avgPercent', st.avg_pct, 'lastPercent', st.last_pct)
                          order by st.avg_pct desc nulls last, st.name)
                        from st where st.cls = c.cls))
        order by c.cls = '', c.cls)
      from c), '[]'::jsonb));
end $$;

-- Класс экзамена и материалы библиотеки, которые ИИ учитывает при проверке.
-- Можно менять в любой момент, в том числе после публикации.
create or replace function public.update_exam_meta(p_exam_id bigint, p_class_name text, p_material_ids bigint[])
returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  update exams set class_name = nullif(left(trim(coalesce(p_class_name, '')), 50), '') where id = e.id;
  delete from exam_materials where exam_id = e.id;
  insert into exam_materials (exam_id, material_id)
  select e.id, m.id from materials m
  where m.teacher_id = auth.uid() and m.id = any(coalesce(p_material_ids, '{}'));
  return get_exam(e.id);
end $$;

-- Классы, которые учитель уже указывал (для подсказки при вводе).
create or replace function public.list_classes() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((select jsonb_agg(distinct class_name) from exams
                   where teacher_id = auth.uid() and class_name is not null), '[]'::jsonb);
end $$;

create or replace function public._material_json(m public.materials) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', m.id, 'title', m.title, 'topic', m.topic, 'content', m.content,
    'filePath', m.file_path, 'fileName', m.file_name, 'createdAt', m.created_at, 'updatedAt', m.updated_at,
    'examCount', (select count(*) from exam_materials where material_id = m.id))
$$;

create or replace function public.list_materials() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((select jsonb_agg(_material_json(m) order by lower(coalesce(m.topic, '')), lower(m.title))
                   from materials m where m.teacher_id = auth.uid()), '[]'::jsonb);
end $$;

-- Создаёт (p_id = null) или изменяет материал. Файл загружает браузер в Storage,
-- сюда передаётся только путь: он должен лежать в папке этого учителя.
create or replace function public.save_material(p_id bigint, p_title text, p_topic text, p_content text,
  p_file_path text default null, p_file_name text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m materials;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if coalesce(trim(p_title), '') = '' then raise exception 'title_required'; end if;
  if length(coalesce(p_content, '')) > 100000 then raise exception 'material_too_long'; end if;
  if p_file_path is not null and p_file_path not like auth.uid()::text || '/%' then raise exception 'invalid_file'; end if;
  if coalesce(trim(p_content), '') = '' and p_file_path is null then raise exception 'material_empty'; end if;
  if p_id is null then
    insert into materials (teacher_id, title, topic, content, file_path, file_name)
    values (auth.uid(), left(trim(p_title), 200), nullif(left(trim(coalesce(p_topic, '')), 100), ''),
            nullif(trim(coalesce(p_content, '')), ''), p_file_path, left(p_file_name, 200))
    returning * into m;
  else
    update materials set title = left(trim(p_title), 200), topic = nullif(left(trim(coalesce(p_topic, '')), 100), ''),
      content = nullif(trim(coalesce(p_content, '')), ''), file_path = p_file_path,
      file_name = left(p_file_name, 200), updated_at = now()
    where id = p_id and teacher_id = auth.uid() returning * into m;
    if not found then raise exception 'not_found'; end if;
  end if;
  return _material_json(m);
end $$;

-- Удаляет материал; возвращает путь файла, чтобы браузер удалил его из Storage.
create or replace function public.delete_material(p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m materials;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  delete from materials where id = p_id and teacher_id = auth.uid() returning * into m;
  if not found then raise exception 'not_found'; end if;
  return jsonb_build_object('filePath', m.file_path);
end $$;

revoke execute on function public._participant_scores(bigint), public._exam_summary(public.exams),
  public._teacher_results(uuid), public._material_json(public.materials)
  from public, anon, authenticated;

-- Файлы библиотеки: закрытая корзина library, каждый учитель видит только свою папку.
-- (Блок пропускается там, где нет Supabase Storage, например в тестах.)
do $do$
begin
  if exists (select from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit)
    values ('library', 'library', false, 10485760) on conflict (id) do nothing;
    drop policy if exists "library: own files read" on storage.objects;
    drop policy if exists "library: own files upload" on storage.objects;
    drop policy if exists "library: own files delete" on storage.objects;
    create policy "library: own files read" on storage.objects for select to authenticated
      using (bucket_id = 'library' and (storage.foldername(name))[1] = auth.uid()::text);
    create policy "library: own files upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'library' and (storage.foldername(name))[1] = auth.uid()::text);
    create policy "library: own files delete" on storage.objects for delete to authenticated
      using (bucket_id = 'library' and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
end $do$;

-- ---------- Администратор ----------

-- Кто видит страницу admin.html. Добавить себя (подставьте свою почту, с которой входите на сайт):
--   insert into public.admins (user_id) select id from auth.users where email = 'ваша@почта' on conflict do nothing;
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.admins enable row level security;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select from admins where user_id = auth.uid())
$$;

-- ---------- Организации, мини-админы и блокировка ----------
-- Главный администратор (таблица admins) создаёт организации (школа, отдел образования и т. п.),
-- добавляет в них пользователей и назначает админов организации. Админ организации видит в admin.html
-- только пользователей своей организации и может их блокировать, удалять и (если главный админ разрешил
-- это организации) открывать им общий ключ ИИ. Один пользователь — не больше одной организации.
create table if not exists public.organizations (
  id bigint generated always as identity primary key,
  name text not null check (length(btrim(name)) between 1 and 200),
  can_share_ai boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.org_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  org_id bigint not null references public.organizations(id) on delete cascade,
  role text not null default 'member' check (role in ('member', 'admin')),
  added_at timestamptz not null default now()
);
create index if not exists org_members_org on public.org_members(org_id);
-- Заблокированные пользователи: не могут войти и не могут вызывать функции базы (см. check_request ниже).
create table if not exists public.banned_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  banned_at timestamptz not null default now(),
  banned_by uuid
);
alter table public.organizations enable row level security;
alter table public.org_members enable row level security;
alter table public.banned_users enable row level security;
revoke all on public.organizations, public.org_members, public.banned_users from anon, authenticated;

-- Организация, в которой пользователь — админ (или null).
create or replace function public._org_admin_of(p_user uuid) returns bigint
language sql stable security definer set search_path = public as $$
  select org_id from org_members where user_id = p_user and role = 'admin'
$$;

-- Кто открыл админку: super — главный администратор, org — админ организации, null — никто.
create or replace function public.admin_role() returns text
language sql stable security definer set search_path = public as $$
  select case when is_admin() then 'super' when _org_admin_of(auth.uid()) is not null then 'org' end
$$;

-- Может ли текущий админ блокировать / удалять пользователя p_user. Себя и главных администраторов — нельзя;
-- админ организации управляет только обычными участниками своей организации.
create or replace function public._can_manage(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and p_user is not null and p_user <> auth.uid()
    and not exists (select from admins where user_id = p_user)
    and (is_admin() or exists (
      select from org_members me join org_members them on them.org_id = me.org_id
      where me.user_id = auth.uid() and me.role = 'admin' and them.user_id = p_user and them.role = 'member'))
$$;

-- Для правил Storage: имя папки файла (id учителя) → можно ли текущему админу управлять этим учителем.
create or replace function public._can_manage_folder(p_folder text) returns boolean
language sql stable security definer set search_path = public as $$
  select p_folder ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' and _can_manage(p_folder::uuid)
$$;

-- Проверка перед действием админа над пользователем; ошибка, если нельзя.
create or replace function public._admin_check(p_user uuid) returns text
language plpgsql stable security definer set search_path = public, auth as $$
declare r text := admin_role();
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if r is null then raise exception 'forbidden'; end if;
  if p_user is null or not exists (select from auth.users where id = p_user) then raise exception 'not_found'; end if;
  -- Админ организации не видит чужих пользователей.
  if r = 'org' and not exists (select from org_members where user_id = p_user and org_id = _org_admin_of(auth.uid())) then
    raise exception 'not_found';
  end if;
  if p_user = auth.uid() then raise exception 'admin_self'; end if;
  if not _can_manage(p_user) then raise exception 'admin_protected'; end if;
  return r;
end $$;

-- Каждый запрос к базе через сайт (PostgREST) сначала проходит эту проверку:
-- заблокированный пользователь сразу получает ошибку account_banned, даже если ещё не вышел.
create or replace function public.check_request() returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is not null and exists (select from banned_users where user_id = auth.uid()) then
    raise exception 'account_banned';
  end if;
end $$;
do $do$ begin
  if exists (select from pg_roles where rolname = 'authenticator') then
    alter role authenticator set pgrst.db_pre_request = 'public.check_request';
    notify pgrst, 'reload config';
  end if;
exception when others then raise notice 'pgrst.db_pre_request not set: %', sqlerrm;
end $do$;

-- Все зарегистрированные пользователи с их активностью и общие цифры сайта.
-- Главный администратор видит всех, админ организации — только свою организацию.
create or replace function public.admin_users() returns jsonb
language plpgsql stable security definer set search_path = public, auth as $$
declare
  r text := admin_role();
  my_org bigint := _org_admin_of(auth.uid());
  share boolean;
  ids uuid[];
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if r is null then raise exception 'forbidden'; end if;
  share := r = 'super' or coalesce((select can_share_ai from organizations where id = my_org), false);
  select coalesce(array_agg(u.id), '{}') into ids from auth.users u
  where r = 'super' or exists (select from org_members m where m.user_id = u.id and m.org_id = my_org);
  return jsonb_build_object(
    'role', r,
    'canShareAi', share,
    'orgs', coalesce((
      select jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name, 'canShareAi', o.can_share_ai, 'createdAt', o.created_at,
        'members', (select count(*) from org_members m where m.org_id = o.id),
        'admins', (select count(*) from org_members m where m.org_id = o.id and m.role = 'admin')) order by o.name)
      from organizations o where r = 'super' or o.id = my_org), '[]'::jsonb),
    'totals', jsonb_build_object(
      'users', cardinality(ids),
      'newUsers7d', (select count(*) from auth.users where id = any(ids) and created_at > now() - interval '7 days'),
      'activeUsers7d', (select count(*) from auth.users where id = any(ids) and last_sign_in_at > now() - interval '7 days'),
      'banned', (select count(*) from banned_users where user_id = any(ids)),
      'exams', (select count(*) from exams where teacher_id = any(ids)),
      'publishedExams', (select count(*) from exams where teacher_id = any(ids) and code is not null),
      'participants', (select count(*) from participants p join exams e on e.id = p.exam_id where e.teacher_id = any(ids)),
      'materials', (select count(*) from materials where teacher_id = any(ids))),
    'users', coalesce((
      select jsonb_agg(_admin_user_json(u.id) order by u.created_at desc)
      from auth.users u where u.id = any(ids)), '[]'::jsonb));
end $$;

-- Одна строка пользователя в админке.
create or replace function public._admin_user_json(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path = public, auth as $$
begin
  return (select jsonb_build_object(
    'id', u.id, 'email', u.email, 'name', u.raw_user_meta_data->>'name',
    'createdAt', u.created_at, 'lastSignInAt', u.last_sign_in_at,
    'isAdmin', exists (select from admins a where a.user_id = u.id),
    'banned', exists (select from banned_users b where b.user_id = u.id),
    'orgId', m.org_id, 'orgName', o.name, 'orgRole', m.role,
    'canManage', _can_manage(u.id),
    'exams', (select count(*) from exams e where e.teacher_id = u.id),
    'participants', (select count(*) from participants p join exams e on e.id = p.exam_id where e.teacher_id = u.id),
    'materials', (select count(*) from materials mt where mt.teacher_id = u.id),
    'lastExamAt', (select max(e.created_at) from exams e where e.teacher_id = u.id),
    'ai', _ai_status(u.id) - 'keyHint')
  from auth.users u left join org_members m on m.user_id = u.id left join organizations o on o.id = m.org_id
  where u.id = p_user);
end $$;

-- ---------- Запросы инструментов ----------
-- Ученик может попросить инструмент, который учитель не включил. Учитель даёт его одному ученику,
-- всем, кто попросил, или всем ученикам экзамена (тогда инструмент добавляется в exams.tools).
create table if not exists public.tool_requests (
  id bigint generated always as identity primary key,
  exam_id bigint not null references public.exams(id) on delete cascade,
  participant_id bigint not null references public.participants(id) on delete cascade,
  tool text not null,
  status text not null default 'pending' check (status in ('pending', 'granted', 'denied')),
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  unique (participant_id, tool)
);
create index if not exists tool_requests_exam on public.tool_requests(exam_id);
alter table public.tool_requests enable row level security;

create or replace function public._valid_tool(p_tool text) returns boolean
language sql immutable as $$ select p_tool in ('calculator', 'gc', 'graph', 'code', 'periodic', 'sheet') $$;

-- Инструменты ученика: общие для экзамена и выданные лично ему.
create or replace function public._student_tools(e public.exams, p public.participants) returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct x order by x), '{}') from (
    select unnest(e.tools) x
    union select tool from tool_requests where participant_id = p.id and status = 'granted') s
$$;

create or replace function public._attempt_tools(p public.participants) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  e exams;
  tools text[];
begin
  select * into e from exams where id = p.exam_id;
  tools := _student_tools(e, p);
  return jsonb_build_object(
    'tools', to_jsonb(tools),
    'toolsSheet', case when 'sheet' = any(tools) then e.tools_sheet end,
    'requests', coalesce((select jsonb_agg(jsonb_build_object('tool', r.tool, 'status', r.status) order by r.id)
                          from tool_requests r where r.participant_id = p.id), '[]'::jsonb));
end $$;

revoke execute on function public._student_tools(public.exams, public.participants), public._attempt_tools(public.participants)
  from public, anon, authenticated;

-- Ученик: какие инструменты сейчас доступны и что с его запросами (страница спрашивает раз в несколько секунд).
create or replace function public.attempt_tools(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  return _attempt_tools(_attempt(p_token));
end $$;

-- Ученик просит инструмент. Повторно после отказа можно; уже доступный просить незачем.
create or replace function public.request_tool(p_token uuid, p_tool text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  p participants := _attempt(p_token);
  e exams;
begin
  perform _check_writable(p);
  if not coalesce(_valid_tool(p_tool), false) then raise exception 'invalid_tool'; end if;
  select * into e from exams where id = p.exam_id;
  if not (p_tool = any(_student_tools(e, p))) then
    insert into tool_requests (exam_id, participant_id, tool) values (p.exam_id, p.id, p_tool)
    on conflict (participant_id, tool) do update set status = 'pending', created_at = now(), decided_at = null
      where tool_requests.status = 'denied';
  end if;
  return _attempt_tools(p);
end $$;

-- Учитель: запросы по экзамену, сначала ожидающие.
create or replace function public.list_tool_requests(p_exam_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  return jsonb_build_object(
    'tools', to_jsonb(e.tools),
    'requests', coalesce((
      select jsonb_agg(jsonb_build_object('id', r.id, 'participantId', r.participant_id, 'name', pt.name,
        'tool', r.tool, 'status', r.status, 'createdAt', r.created_at)
        order by r.status <> 'pending', r.created_at)
      from tool_requests r join participants pt on pt.id = r.participant_id
      where r.exam_id = e.id), '[]'::jsonb));
end $$;

-- Решение учителя по инструменту p_tool.
--   p_scope = one       — только ученику p_participant_id (дать или отказать);
--   p_scope = requested — всем, кто сейчас ждёт этот инструмент (дать или отказать);
--   p_scope = everyone  — дать всем ученикам экзамена: инструмент включается для всего экзамена.
create or replace function public.decide_tool_requests(p_exam_id bigint, p_tool text, p_grant boolean, p_scope text,
  p_participant_id bigint default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  e exams := _own_exam(p_exam_id);
  st text := case when p_grant then 'granted' else 'denied' end;
begin
  if not coalesce(_valid_tool(p_tool), false) then raise exception 'invalid_tool'; end if;
  if p_scope = 'one' then
    update tool_requests set status = st, decided_at = now()
    where exam_id = e.id and participant_id = p_participant_id and tool = p_tool;
    if not found then raise exception 'not_found'; end if;
  elsif p_scope = 'requested' then
    update tool_requests set status = st, decided_at = now() where exam_id = e.id and tool = p_tool and status = 'pending';
  elsif p_scope = 'everyone' and p_grant then
    update exams set tools = (select array_agg(distinct x order by x) from unnest(tools || p_tool) x) where id = e.id;
    update tool_requests set status = 'granted', decided_at = now() where exam_id = e.id and tool = p_tool and status = 'pending';
  else
    raise exception 'invalid_request';
  end if;
  return list_tool_requests(e.id);
end $$;

-- ---------- Банк вопросов ----------
-- Вопросы учителя по темам: из них собирают новые экзамены (выбрать вручную или взять случайные).
create table if not exists public.bank_questions (
  id bigint generated always as identity primary key,
  teacher_id uuid not null references auth.users(id) on delete cascade,
  topic text,
  kind text not null,
  text text not null,
  options jsonb,
  correct_index int,
  points int not null default 1,
  reference text,
  rubric jsonb,
  code_lang text,
  starter text,
  tests jsonb,
  created_at timestamptz not null default now()
);
create index if not exists bank_questions_teacher on public.bank_questions(teacher_id, topic);
alter table public.bank_questions add column if not exists spec jsonb;
alter table public.bank_questions drop constraint if exists bank_questions_kind_check;
alter table public.bank_questions add constraint bank_questions_kind_check
  check (kind in ('choice', 'truefalse', 'order', 'text', 'code', 'formula', 'table'));
alter table public.bank_questions enable row level security;

create or replace function public._bank_json(b public.bank_questions) returns jsonb
language sql stable as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'id', b.id, 'topic', b.topic, 'kind', b.kind, 'text', b.text, 'options', b.options, 'correctIndex', b.correct_index,
    'points', b.points, 'reference', b.reference, 'rubric', b.rubric, 'lang', b.code_lang, 'starter', b.starter,
    'tests', b.tests, 'spec', b.spec, 'createdAt', b.created_at))
$$;
revoke execute on function public._bank_json(public.bank_questions) from public, anon, authenticated;

create or replace function public.list_bank() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((select jsonb_agg(_bank_json(b) order by lower(coalesce(b.topic, '')), b.id)
                   from bank_questions b where b.teacher_id = auth.uid()), '[]'::jsonb);
end $$;

-- Добавляет вопросы (в том же виде, что в save_exam) в банк под темой p_topic.
-- Вопрос с тем же текстом и видом уже в банке — он обновляется, а не дублируется. Возвращает число вопросов.
create or replace function public.add_to_bank(p_topic text, p_questions jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  q jsonb;
  k text;
  t text := nullif(left(trim(coalesce(p_topic, '')), 100), '');
  n int := 0;
  existing bigint;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if p_questions is null or jsonb_typeof(p_questions) <> 'array' or jsonb_array_length(p_questions) > 200 then
    raise exception 'invalid_questions';
  end if;
  for q in select value from jsonb_array_elements(p_questions) loop
    perform _check_question(q, null);
  end loop;
  for q in select value from jsonb_array_elements(p_questions) loop
    k := _check_question(q, null);
    select id into existing from bank_questions where teacher_id = auth.uid() and kind = k and text = trim(q->>'text') limit 1;
    if existing is not null then
      update bank_questions b set topic = t, options = f.options, correct_index = f.correct_index, points = f.points,
        reference = f.reference, rubric = f.rubric, code_lang = f.code_lang, starter = f.starter, tests = f.tests, spec = f.spec
      from _question_fields(q, k) f where b.id = existing;
    else
      insert into bank_questions (teacher_id, topic, kind, text, options, correct_index, points, reference, rubric, code_lang, starter, tests, spec)
      select auth.uid(), t, k, trim(q->>'text'), f.* from _question_fields(q, k) f;
    end if;
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function public.delete_bank_question(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  delete from bank_questions where id = p_id and teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
end $$;

-- ---------- Пробный период ИИ, доступ к общему ключу и свой ключ OpenRouter ----------
-- Общий ключ сайта (секрет OPENROUTER_API_KEY) для платных моделей:
--   • администраторы и учителя, которым администратор разрешил общий ключ (admin.html), — без ограничений;
--   • новый учитель — пробный период: 14 дней с регистрации и не больше $2 всего;
--   • после пробного периода платные модели — только со своим ключом OpenRouter (профиль).
-- Бесплатные модели стоят $0 и работают у всех. Свой ключ хранится только в базе и зашифрован функцией grade
-- (секрет AI_KEY_SECRET, в базе его нет); браузер ключ не получает, прочитать его может только grade (роль service_role).
create table if not exists public.ai_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  api_key text,
  key_hint text,
  shared_access boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.ai_accounts enable row level security;

-- Расход по общему ключу: одна строка на запрос к ИИ, стоимость в долларах из ответа OpenRouter.
create table if not exists public.ai_usage (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  action text not null default 'grade',
  model text,
  cost numeric(12,6) not null default 0 check (cost >= 0)
);
create index if not exists ai_usage_user_time on public.ai_usage (user_id, created_at);
alter table public.ai_usage enable row level security;
revoke all on public.ai_accounts, public.ai_usage from anon, authenticated;

-- Условия пробного периода.
create or replace function public._ai_trial_days() returns int language sql immutable as $$ select 14 $$;
create or replace function public._ai_trial_limit() returns numeric language sql immutable as $$ select 2.00::numeric $$;

-- Доступ к общему ключу для платных моделей:
-- admin — администратор, allowed — разрешил администратор, trial — пробный период, ended — пробный период закончился.
create or replace function public._ai_status(p_user uuid) returns jsonb
language sql stable security definer set search_path = public, auth as $$
  with s as (
    select coalesce(a.api_key is not null, false) as own_key, a.key_hint,
      exists (select from admins where user_id = p_user) as is_admin,
      coalesce(a.shared_access, false) as allowed,
      (select created_at from auth.users where id = p_user) + make_interval(days => _ai_trial_days()) as trial_ends,
      (select coalesce(sum(cost), 0) from ai_usage where user_id = p_user) as spent
    from (select 1) one left join ai_accounts a on a.user_id = p_user)
  select jsonb_build_object(
    'ownKey', own_key, 'keyHint', key_hint,
    'access', case when is_admin then 'admin' when allowed then 'allowed'
      when trial_ends > now() and spent < _ai_trial_limit() then 'trial' else 'ended' end,
    'trialEndsAt', trial_ends, 'trialLimit', _ai_trial_limit(), 'spent', round(spent, 4))
  from s
$$;

revoke execute on function public._ai_status(uuid) from public, anon, authenticated;

-- Учитель: доступ к общему ключу, расход и есть ли свой ключ (сам ключ не отдаём).
create or replace function public.ai_status() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return _ai_status(auth.uid());
end $$;

-- Учитель удаляет свой ключ.
create or replace function public.remove_ai_key() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  update ai_accounts set api_key = null, key_hint = null, updated_at = now() where user_id = auth.uid();
  return _ai_status(auth.uid());
end $$;

-- Администратор разрешает или запрещает учителю общий ключ (без пробного периода и лимита).
create or replace function public.admin_set_shared_ai(p_user uuid, p_allowed boolean) returns jsonb
language plpgsql security definer set search_path = public, auth as $$
begin
  -- Главный администратор — любому; админ организации — своим, если главный админ разрешил это организации.
  if _admin_check(p_user) = 'org'
     and not coalesce((select can_share_ai from organizations where id = _org_admin_of(auth.uid())), false) then
    raise exception 'forbidden';
  end if;
  insert into ai_accounts (user_id, shared_access) values (p_user, coalesce(p_allowed, false))
  on conflict (user_id) do update set shared_access = excluded.shared_access, updated_at = now();
  return _ai_status(p_user) - 'keyHint';
end $$;

-- Только для функции grade (service_role): ключ учителя и доступ к общему ключу.
create or replace function public.ai_account(p_user uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select _ai_status(p_user) || jsonb_build_object('apiKey', (select api_key from ai_accounts where user_id = p_user))
$$;

-- Только для функции grade: сохранить ключ учителя. Функция сначала проверяет его в OpenRouter и шифрует
-- (в p_key приходит уже зашифрованный ключ, в p_hint — 4 последних символа настоящего ключа).
drop function if exists public.ai_save_key(uuid, text);
create or replace function public.ai_save_key(p_user uuid, p_key text, p_hint text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k text := nullif(btrim(p_key), '');
begin
  if k is null or length(k) > 2000 then raise exception 'ai_bad_own_key'; end if;
  insert into ai_accounts (user_id, api_key, key_hint, updated_at) values (p_user, k, left(p_hint, 4), now())
  on conflict (user_id) do update set api_key = excluded.api_key, key_hint = excluded.key_hint, updated_at = now();
  return _ai_status(p_user);
end $$;

-- Только для функции grade: записать стоимость запроса по общему ключу.
create or replace function public.ai_add_usage(p_user uuid, p_action text, p_model text, p_cost numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  insert into ai_usage (user_id, action, model, cost) values (p_user, left(coalesce(p_action, 'grade'), 40), left(p_model, 200), greatest(coalesce(p_cost, 0), 0));
  return _ai_status(p_user);
end $$;

revoke execute on function public.ai_account(uuid), public.ai_save_key(uuid, text, text), public.ai_add_usage(uuid, text, text, numeric)
  from public, anon, authenticated;
do $do$ begin
  if exists (select from pg_roles where rolname = 'service_role') then
    grant execute on function public.ai_account(uuid), public.ai_save_key(uuid, text, text), public.ai_add_usage(uuid, text, text, numeric) to service_role;
  end if;
end $do$;

-- ---------- Админка: блокировка, удаление аккаунтов, организации ----------
revoke execute on function public._admin_user_json(uuid), public._admin_check(uuid), public._org_admin_of(uuid)
  from public, anon, authenticated;

-- Заблокировать / разблокировать пользователя. Заблокированный не может войти (auth.users.banned_until),
-- его открытые входы закрываются, а запросы к базе отклоняются (check_request).
create or replace function public.admin_ban_user(p_user uuid, p_banned boolean) returns jsonb
language plpgsql security definer set search_path = public, auth as $$
begin
  perform _admin_check(p_user);
  if coalesce(p_banned, false) then
    insert into banned_users (user_id, banned_by) values (p_user, auth.uid()) on conflict (user_id) do nothing;
  else
    delete from banned_users where user_id = p_user;
  end if;
  -- Supabase Auth: запрет входа и выход со всех устройств. В тестах этих таблиц нет — пропускаем.
  begin
    if exists (select from information_schema.columns where table_schema = 'auth' and table_name = 'users' and column_name = 'banned_until') then
      execute 'update auth.users set banned_until = $2 where id = $1'
        using p_user, case when coalesce(p_banned, false) then now() + interval '100 years' end;
    end if;
    if coalesce(p_banned, false) and exists (select from information_schema.tables where table_schema = 'auth' and table_name = 'sessions') then
      execute 'delete from auth.sessions where user_id = $1' using p_user;
    end if;
  exception when insufficient_privilege then null;
  end;
  return _admin_user_json(p_user);
end $$;

-- Файлы библиотеки пользователя — браузер админа удаляет их из Storage перед удалением аккаунта.
create or replace function public.admin_user_files(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform _admin_check(p_user);
  return coalesce((select jsonb_agg(file_path) from materials where teacher_id = p_user and file_path is not null), '[]'::jsonb);
end $$;

-- Удалить аккаунт навсегда: вместе с экзаменами, работами учеников, оценками, материалами и банком вопросов.
create or replace function public.admin_delete_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  perform _admin_check(p_user);
  delete from auth.users where id = p_user;
end $$;

-- Главный администратор: создать (p_id = null) или изменить организацию.
create or replace function public.admin_save_org(p_id bigint, p_name text, p_can_share_ai boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o organizations;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if not is_admin() then raise exception 'forbidden'; end if;
  if length(btrim(coalesce(p_name, ''))) = 0 then raise exception 'org_name_required'; end if;
  if p_id is null then
    insert into organizations (name, can_share_ai) values (left(btrim(p_name), 200), coalesce(p_can_share_ai, false)) returning * into o;
  else
    update organizations set name = left(btrim(p_name), 200), can_share_ai = coalesce(p_can_share_ai, false)
    where id = p_id returning * into o;
    if not found then raise exception 'not_found'; end if;
  end if;
  return jsonb_build_object('id', o.id, 'name', o.name, 'canShareAi', o.can_share_ai);
end $$;

-- Главный администратор: удалить организацию. Пользователи остаются, просто без организации.
create or replace function public.admin_delete_org(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if not is_admin() then raise exception 'forbidden'; end if;
  delete from organizations where id = p_id;
  if not found then raise exception 'not_found'; end if;
end $$;

-- Главный администратор: поместить пользователя в организацию (p_org = null — убрать) и выбрать роль:
-- member — участник, admin — админ организации.
create or replace function public.admin_set_org(p_user uuid, p_org bigint, p_role text default 'member') returns jsonb
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if not is_admin() then raise exception 'forbidden'; end if;
  if not exists (select from auth.users where id = p_user) then raise exception 'not_found'; end if;
  if p_role is null or p_role not in ('member', 'admin') then raise exception 'invalid_role'; end if;
  if p_org is null then
    delete from org_members where user_id = p_user;
  else
    if not exists (select from organizations where id = p_org) then raise exception 'not_found'; end if;
    insert into org_members (user_id, org_id, role) values (p_user, p_org, p_role)
    on conflict (user_id) do update set org_id = excluded.org_id, role = excluded.role,
      added_at = case when org_members.org_id = excluded.org_id then org_members.added_at else now() end;
  end if;
  return _admin_user_json(p_user);
end $$;

-- Файлы библиотеки: админ может открыть и удалить файлы тех, кем управляет (нужно при удалении аккаунта).
do $do$
begin
  if exists (select from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    drop policy if exists "library: admin read" on storage.objects;
    drop policy if exists "library: admin delete" on storage.objects;
    create policy "library: admin read" on storage.objects for select to authenticated
      using (bucket_id = 'library' and public._can_manage_folder((storage.foldername(name))[1]));
    create policy "library: admin delete" on storage.objects for delete to authenticated
      using (bucket_id = 'library' and public._can_manage_folder((storage.foldername(name))[1]));
  end if;
end $do$;

-- ---------- Классная работа по программированию ----------
-- Учитель даёт набор задач на Python или Java с тестами (ввод → ожидаемый вывод).
-- Ученик входит по коду и имени (без аккаунта), сам выбирает задачи, пишет код и запускает его
-- в браузере. ИИ не участвует: задача решена, когда программа прошла все тесты учителя.
-- Ученик получает входные данные всех тестов (чтобы запустить программу), а ожидаемый вывод —
-- только у тестов-примеров (visible); вывод программы сравнивается с ожиданием здесь, на сервере.

create table if not exists public.classworks (
  id bigint generated always as identity primary key,
  teacher_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  class_name text,
  code text not null unique,
  is_open boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists classworks_teacher on public.classworks(teacher_id, created_at);

-- tests: [{ "input": "...", "output": "...", "visible": true }] — visible: ученик видит тест как пример.
create table if not exists public.classwork_tasks (
  id bigint generated always as identity primary key,
  classwork_id bigint not null references public.classworks(id) on delete cascade,
  position int not null,
  title text not null,
  text text not null default '',
  lang text not null check (lang in ('python', 'java')),
  starter text,
  reference text,           -- решение учителя; ученику не уходит
  tests jsonb not null default '[]'
);
create index if not exists classwork_tasks_cw on public.classwork_tasks(classwork_id, position);
-- Вид задачи: 'code' — программа проверяется тестами; 'game' — игра на Python с классами (ООП),
-- как на OOP Game Jam: ученик пишет игру на движке из public/game-engine.py, запускает её
-- в браузере и публикует. game — настройки игры: { "require": ["classes","enc","parent","poly","static"],
-- "gallery": true } — какие ООП-проверки нужны, чтобы задача считалась решённой, и видят ли ученики игры друг друга.
alter table public.classwork_tasks add column if not exists kind text not null default 'code';
alter table public.classwork_tasks add column if not exists game jsonb;
alter table public.classwork_tasks drop constraint if exists classwork_tasks_kind_check;
alter table public.classwork_tasks add constraint classwork_tasks_kind_check check (kind in ('code', 'game'));

create table if not exists public.classwork_students (
  id bigint generated always as identity primary key,
  classwork_id bigint not null references public.classworks(id) on delete cascade,
  name text not null,
  token uuid not null unique default gen_random_uuid(),
  joined_at timestamptz not null default now(),
  last_seen timestamptz not null default now()
);
create index if not exists classwork_students_cw on public.classwork_students(classwork_id);

-- Код ученика по задаче и результат последней проверки тестами.
-- solved_at — когда задача впервые прошла все тесты (дальше не сбрасывается).
create table if not exists public.classwork_solutions (
  student_id bigint not null references public.classwork_students(id) on delete cascade,
  task_id bigint not null references public.classwork_tasks(id) on delete cascade,
  code text not null default '',
  passed int,
  total int,
  checks int not null default 0,
  checked_at timestamptz,
  solved_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (student_id, task_id)
);
-- Для игр: badges — пройденные ООП-проверки при публикации, best_score — лучший счёт из report_score(),
-- thumb — картинка игры (JPEG data URL), published_at — когда ученик опубликовал игру,
-- points и note — баллы и комментарий учителя (как оценка жюри).
alter table public.classwork_solutions add column if not exists badges jsonb;
alter table public.classwork_solutions add column if not exists best_score numeric;
alter table public.classwork_solutions add column if not exists thumb text;
alter table public.classwork_solutions add column if not exists published_at timestamptz;
alter table public.classwork_solutions add column if not exists points int;
alter table public.classwork_solutions add column if not exists note text;

-- Хакатон: классная работа mode = 'hackathon'. Ученикам — только условия задач: без кода-заготовки,
-- без примеров (все тесты скрытые). Учитель нажимает «Начать» — задачи открываются у всех сразу,
-- идёт таймер (duration_min, null — без ограничения, пока учитель не завершит). За задачу — баллы
-- (points) пропорционально пройденным тестам лучшей попытки; таблица лидеров по сумме баллов,
-- при равенстве выше тот, кто раньше набрал свой результат.
alter table public.classworks add column if not exists mode text not null default 'lesson';
alter table public.classworks drop constraint if exists classworks_mode_check;
alter table public.classworks add constraint classworks_mode_check check (mode in ('lesson', 'hackathon', 'problem'));
alter table public.classworks add column if not exists duration_min int;
alter table public.classworks add column if not exists started_at timestamptz;
alter table public.classworks add column if not exists ends_at timestamptz;
-- Пауза хакатона: paused_at — когда учитель нажал «Пауза» (null — не на паузе). Пока пауза, у учеников
-- задачи закрыты экраном «Пауза» и решения не принимаются; при «Продолжить» ends_at сдвигается на длину паузы, а paused_sec
-- копит общее время пауз (чтобы смена длительности считала время окончания правильно).
alter table public.classworks add column if not exists paused_at timestamptz;
alter table public.classworks add column if not exists paused_sec int not null default 0;
alter table public.classworks add column if not exists show_board boolean not null default true;
alter table public.classwork_tasks add column if not exists points int not null default 100;
-- Лучшая попытка: сколько тестов пройдено и когда этот результат впервые достигнут.
alter table public.classwork_solutions add column if not exists best_passed int;
alter table public.classwork_solutions add column if not exists best_at timestamptz;

-- Описание для учеников: что должно получиться в итоге (продукт хакатона, цель урока).
alter table public.classworks add column if not exists brief text;
-- Контроль учеников (как строгий режим экзамена): watch — записывать уходы со страницы и вставки;
-- max_leaves — после стольких уходов работа блокируется до разблокировки учителем (null — не блокировать);
-- paste_limit — вставки от стольких символов запрещены (null — разрешены, только записываются).
-- Вставки с комментариями ## (так часто выглядит код от ИИ) при контроле запрещены всегда.
alter table public.classworks add column if not exists watch boolean not null default false;
alter table public.classworks add column if not exists max_leaves int;
alter table public.classworks add column if not exists paste_limit int;
alter table public.classwork_students add column if not exists locked_at timestamptz;
-- Подсказки к задаче: [{ "title", "text", "cost" }]. Ученик открывает подсказку сам; в хакатоне её цена
-- (баллы) вычитается из максимума за задачу. hints_used — номера открытых подсказок (с 0).
alter table public.classwork_tasks add column if not exists hints jsonb not null default '[]'::jsonb;
alter table public.classwork_solutions add column if not exists hints_used int[] not null default '{}';

-- Сколько баллов стоят открытые подсказки задачи.
create or replace function public._cw_hint_cost(p_hints jsonb, p_used int[]) returns int
language sql immutable set search_path = public as $$
  select coalesce(sum(coalesce((h->>'cost')::int, 0)), 0)::int
  from jsonb_array_elements(coalesce(p_hints, '[]'::jsonb)) with ordinality as a(h, n)
  where (n - 1)::int = any(coalesce(p_used, '{}'))
$$;
-- Баллы за задачу в хакатоне: (баллы задачи − цена открытых подсказок) × доля тестов лучшей попытки.
create or replace function public._cw_task_score(p_points int, p_hints jsonb, p_used int[], p_best int, p_total int) returns int
language sql immutable set search_path = public as $$
  select case when coalesce(p_total, 0) > 0 and p_best is not null
    then round(greatest(0, p_points - _cw_hint_cost(p_hints, p_used)) * least(p_best, p_total)::numeric / p_total)::int
    else 0 end
$$;

-- События ученика: leave | return | paste | lock | unlock.
create table if not exists public.classwork_events (
  id bigint generated always as identity primary key,
  student_id bigint not null references public.classwork_students(id) on delete cascade,
  type text not null,
  detail jsonb not null default '{}',
  at timestamptz not null default now()
);
create index if not exists classwork_events_student on public.classwork_events(student_id, id);
alter table public.classwork_events enable row level security;

alter table public.classworks enable row level security;
alter table public.classwork_tasks enable row level security;
alter table public.classwork_students enable row level security;
alter table public.classwork_solutions enable row level security;

-- Сравнение вывода как в CodeRunner.matches: без пробелов в конце строк и пустых строк в конце.
create or replace function public._cw_norm(s text) returns text
language sql immutable as $$
  select regexp_replace(regexp_replace(replace(replace(coalesce(s, ''), E'\r\n', E'\n'), E'\r', E'\n'),
    '[ \t\f\v ]+(?=\n|$)', '', 'g'), '\s+$', '')
$$;

-- Новый код из 6 символов, не совпадающий ни с экзаменом, ни с другой классной работой.
create or replace function public._new_code() returns text
language plpgsql volatile security definer set search_path = public as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  c text;
begin
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '') into c from generate_series(1, 6);
    exit when not exists (select 1 from exams where code = c) and not exists (select 1 from classworks where code = c);
  end loop;
  return c;
end $$;

create or replace function public._own_classwork(p_id bigint) returns public.classworks
language plpgsql stable security definer set search_path = public as $$
declare c public.classworks;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select * into c from classworks where id = p_id and teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
  return c;
end $$;

create or replace function public._cw_student(p_token uuid) returns public.classwork_students
language plpgsql security definer set search_path = public as $$
declare s public.classwork_students;
begin
  update classwork_students set last_seen = now() where token = p_token returning * into s;
  if not found then raise exception 'unauthorized'; end if;
  return s;
end $$;

create or replace function public._classwork_json(c public.classworks) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'className', c.class_name, 'code', c.code,
    'isOpen', c.is_open, 'createdAt', c.created_at, 'mode', c.mode,
    'durationMin', c.duration_min, 'startedAt', c.started_at, 'endsAt', c.ends_at, 'pausedAt', c.paused_at, 'showBoard', c.show_board,
    'now', now(), 'brief', c.brief, 'watch', c.watch, 'maxLeaves', c.max_leaves, 'pasteLimit', c.paste_limit,
    'taskCount', (select count(*) from classwork_tasks t where t.classwork_id = c.id),
    'studentCount', (select count(*) from classwork_students s where s.classwork_id = c.id))
$$;

create or replace function public._cw_tasks_json(p_id bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'text', t.text, 'lang', t.lang, 'kind', t.kind,
    'game', t.game, 'starter', t.starter, 'reference', t.reference, 'tests', t.tests, 'points', t.points, 'hints', t.hints)
    order by t.position, t.id), '[]'::jsonb)
  from classwork_tasks t where t.classwork_id = p_id
$$;

revoke execute on function public._new_code(), public._own_classwork(bigint), public._cw_student(uuid),
  public._classwork_json(public.classworks), public._cw_tasks_json(bigint)
  from public, anon, authenticated;

-- Учитель

create or replace function public.list_classworks() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((select jsonb_agg(_classwork_json(c) order by c.created_at desc)
                   from classworks c where c.teacher_id = auth.uid()), '[]'::jsonb);
end $$;

drop function if exists public.create_classwork(text, text);
-- p_mode: 'lesson' — обычная классная работа, 'hackathon' — хакатон (только условия, таймер, таблица лидеров),
-- 'problem' — «Решение проблемы»: 21 проблема из _problem_set() добавляется сразу, контроль учеников включён.
create or replace function public.create_classwork(p_title text, p_class_name text default null, p_mode text default 'lesson')
returns jsonb
language plpgsql security definer set search_path = public as $$
declare c classworks;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if coalesce(trim(p_title), '') = '' then raise exception 'title_required'; end if;
  if coalesce(p_mode, 'lesson') not in ('lesson', 'hackathon', 'problem') then raise exception 'invalid_mode'; end if;
  insert into classworks (teacher_id, title, class_name, code, mode, duration_min, watch, max_leaves, paste_limit)
  values (auth.uid(), left(trim(p_title), 200), nullif(left(trim(coalesce(p_class_name, '')), 50), ''), _new_code(),
          coalesce(p_mode, 'lesson'), case when p_mode = 'hackathon' then 90 end,
          p_mode = 'problem', case when p_mode = 'problem' then 3 end, case when p_mode = 'problem' then 300 end)
  returning * into c;
  if c.mode = 'problem' then perform _problem_fill(c.id); end if;
  return _classwork_json(c);
end $$;

create or replace function public.get_classwork(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  return _classwork_json(c) || jsonb_build_object('tasks', _cw_tasks_json(c.id));
end $$;

-- Сохраняет название, класс и задачи. Задача с id обновляется (код и результаты учеников по ней
-- остаются), без id — добавляется, пропавшие из списка — удаляются. Можно менять и во время урока.
drop function if exists public.save_classwork(bigint, text, text, jsonb);
-- p_brief — описание для учеников (null — не менять).
create or replace function public.save_classwork(p_id bigint, p_title text, p_class_name text, p_tasks jsonb,
  p_brief text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c classworks := _own_classwork(p_id);
  q jsonb;
  i int := 0;
  keep bigint[] := '{}';
  tid bigint;
  v_tests jsonb;
  v_kind text;
  v_game jsonb;
  v_points int;
  v_hints jsonb;
  hack boolean := c.mode = 'hackathon';
begin
  if coalesce(trim(p_title), '') = '' then raise exception 'title_required'; end if;
  if p_tasks is null or jsonb_typeof(p_tasks) <> 'array' then raise exception 'invalid_tasks'; end if;
  if jsonb_array_length(p_tasks) > 100 then raise exception 'too_many_tasks'; end if;
  for q in select value from jsonb_array_elements(p_tasks) loop
    if coalesce(trim(q->>'title'), '') = '' then raise exception 'task_needs_title'; end if;
    v_kind := coalesce(nullif(q->>'kind', ''), 'code');
    if v_kind not in ('code', 'game') then raise exception 'invalid_tasks'; end if;
    -- В хакатоне только задачи с тестами, без заготовки кода и без тестов-примеров.
    -- (Игры в хакатоне — проект с интерфейсом: проверяются тестами, как задачи с кодом.)
    if hack then q := q || '{"starter": null}'::jsonb; end if;
    v_points := coalesce(case when jsonb_typeof(q->'points') = 'number' then (q->>'points')::numeric end, 100);
    if v_points < 1 or v_points > 1000 then raise exception 'invalid_task_points'; end if;
    v_game := null;
    if v_kind = 'game' then
      -- Игра — всегда Python. Тесты (код проверки вызывает классы игры) необязательны, в хакатоне нужны.
      q := q || '{"lang": "python"}'::jsonb;
      v_game := jsonb_build_object(
        'require', coalesce((select jsonb_agg(distinct r) from jsonb_array_elements_text(
            case when jsonb_typeof(q->'game'->'require') = 'array' then q->'game'->'require' else '[]'::jsonb end) r
          where r in ('classes', 'enc', 'parent', 'poly', 'static')), '[]'::jsonb),
        'gallery', coalesce((q->'game'->>'gallery')::boolean, true));
    end if;
    if coalesce(q->>'lang', '') not in ('python', 'java') then raise exception 'invalid_code_lang'; end if;
    -- code — «код проверки» (Python): дописывается после кода ученика и вызывает его классы (задачи ООП).
    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('input', left(coalesce(x->>'input', ''), 20000),
             'output', left(coalesce(x->>'output', ''), 20000), 'visible', not hack and coalesce((x->>'visible')::boolean, false),
             'code', case when q->>'lang' = 'python' then nullif(left(coalesce(x->>'code', ''), 20000), '') end))), '[]'::jsonb)
      into v_tests
      from jsonb_array_elements(case when jsonb_typeof(q->'tests') = 'array' then q->'tests' else '[]'::jsonb end) x
      where jsonb_typeof(x) = 'object' and (trim(coalesce(x->>'input', '')) <> '' or trim(coalesce(x->>'output', '')) <> ''
        or trim(coalesce(x->>'code', '')) <> '');
    if jsonb_array_length(v_tests) = 0 and (v_kind = 'code' or hack) then raise exception 'task_needs_tests'; end if;
    if jsonb_array_length(v_tests) > 50 then raise exception 'too_many_tests'; end if;
    -- Подсказки: до 10, у каждой текст и цена 0..баллы задачи (сумма цен не больше баллов).
    select coalesce(jsonb_agg(jsonb_build_object('title', left(coalesce(nullif(trim(h->>'title'), ''), 'Hint'), 200),
             'text', left(h->>'text', 20000),
             'cost', greatest(0, least(v_points, coalesce(case when jsonb_typeof(h->'cost') = 'number' then round((h->>'cost')::numeric) end, 0)))::int)
             order by n), '[]'::jsonb)
      into v_hints
      from jsonb_array_elements(case when jsonb_typeof(q->'hints') = 'array' then q->'hints' else '[]'::jsonb end) with ordinality as a(h, n)
      where jsonb_typeof(h) = 'object' and trim(coalesce(h->>'text', '')) <> '';
    if jsonb_array_length(v_hints) > 10 then raise exception 'too_many_hints'; end if;
    if _cw_hint_cost(v_hints, array(select generate_series(0, 9))) > v_points then raise exception 'hints_cost_too_high'; end if;
    i := i + 1;
    tid := null;
    if q ? 'id' and jsonb_typeof(q->'id') = 'number' then
      update classwork_tasks set position = i, title = left(trim(q->>'title'), 200), text = left(coalesce(q->>'text', ''), 20000),
        lang = q->>'lang', starter = left(q->>'starter', 20000), reference = left(q->>'reference', 50000), tests = v_tests,
        kind = v_kind, game = v_game, points = v_points, hints = v_hints
      where id = (q->>'id')::bigint and classwork_id = c.id returning id into tid;
    end if;
    if tid is null then
      insert into classwork_tasks (classwork_id, position, title, text, lang, starter, reference, tests, kind, game, points, hints)
      values (c.id, i, left(trim(q->>'title'), 200), left(coalesce(q->>'text', ''), 20000), q->>'lang',
              left(q->>'starter', 20000), left(q->>'reference', 50000), v_tests, v_kind, v_game, v_points, v_hints)
      returning id into tid;
    end if;
    keep := keep || tid;
  end loop;
  delete from classwork_tasks where classwork_id = c.id and not (id = any(keep));
  update classworks set title = left(trim(p_title), 200), class_name = nullif(left(trim(coalesce(p_class_name, '')), 50), ''),
    brief = case when p_brief is null then brief else nullif(left(trim(p_brief), 20000), '') end
  where id = c.id returning * into c;
  return _classwork_json(c) || jsonb_build_object('tasks', _cw_tasks_json(c.id));
end $$;

-- Открыть или закрыть классную работу. Закрытую ученик видит, но не может ни сохранять, ни проверять.
create or replace function public.set_classwork_open(p_id bigint, p_open boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  update classworks set is_open = coalesce(p_open, false) where id = c.id returning * into c;
  return _classwork_json(c);
end $$;

create or replace function public.delete_classwork(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  delete from classworks where id = c.id;
end $$;

-- Копия с теми же задачами и тестами, без учеников. Открыта сразу, с новым кодом.
create or replace function public.copy_classwork(p_id bigint, p_title text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c classworks := _own_classwork(p_id);
  n classworks;
begin
  insert into classworks (teacher_id, title, class_name, code, mode, duration_min, show_board, brief, watch, max_leaves, paste_limit)
  values (auth.uid(), left(coalesce(nullif(trim(p_title), ''), c.title), 200), c.class_name, _new_code(),
          c.mode, c.duration_min, c.show_board, c.brief, c.watch, c.max_leaves, c.paste_limit)
  returning * into n;
  insert into classwork_tasks (classwork_id, position, title, text, lang, starter, reference, tests, kind, game, points, hints)
  select n.id, position, title, text, lang, starter, reference, tests, kind, game, points, hints from classwork_tasks where classwork_id = c.id;
  if c.mode = 'problem' then
    update classworks set lesson_lang = c.lesson_lang, bonus_points = c.bonus_points where id = n.id returning * into n;
  end if;
  return _classwork_json(n);
end $$;

-- Задачи с кодом из экзаменов и банка учителя — чтобы не набирать их заново.
create or replace function public.list_code_tasks() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((select jsonb_agg(x order by x->>'source', x->>'from', (x->>'n')::int) from (
    select jsonb_build_object('source', 'exam', 'from', e.title, 'n', q.position, 'text', q.text, 'lang', coalesce(q.code_lang, 'python'),
      'starter', q.starter, 'reference', q.reference, 'tests', coalesce(q.tests, '[]'::jsonb)) as x
    from questions q join exams e on e.id = q.exam_id
    where e.teacher_id = auth.uid() and q.kind = 'code'
    union all
    select jsonb_build_object('source', 'bank', 'from', coalesce(b.topic, ''), 'n', b.id, 'text', b.text, 'lang', coalesce(b.code_lang, 'python'),
      'starter', b.starter, 'tests', coalesce(b.tests, '[]'::jsonb))
    from bank_questions b where b.teacher_id = auth.uid() and b.kind = 'code') s), '[]'::jsonb);
end $$;

-- Прогресс: ученики и их результаты по каждой задаче (без кода).
create or replace function public.classwork_progress(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  return jsonb_build_object(
    'classwork', _classwork_json(c),
    'tasks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'lang', t.lang,
               'kind', t.kind, 'game', t.game, 'testCount', jsonb_array_length(t.tests), 'points', t.points,
               'hints', (select coalesce(jsonb_agg(jsonb_build_object('title', h->>'title', 'cost', (h->>'cost')::int)), '[]'::jsonb)
                         from jsonb_array_elements(t.hints) h)) order by t.position, t.id)
             from classwork_tasks t where t.classwork_id = c.id), '[]'::jsonb),
    'students', coalesce((select jsonb_agg(jsonb_build_object(
        'id', s.id, 'name', s.name, 'joinedAt', s.joined_at, 'lastSeen', s.last_seen,
        'online', now() - s.last_seen <= online_window(),
        'locked', s.locked_at is not null,
        'leaves', (select count(*) from classwork_events ev where ev.student_id = s.id and ev.type = 'leave'),
        'pastesBlocked', (select count(*) from classwork_events ev where ev.student_id = s.id and ev.type = 'paste'
                          and (ev.detail->>'blocked')::boolean),
        'pastesHash', (select count(*) from classwork_events ev where ev.student_id = s.id and ev.type = 'paste'
                       and (ev.detail->>'hash')::boolean),
        'pastesLarge', (select count(*) from classwork_events ev where ev.student_id = s.id and ev.type = 'paste'
                        and (ev.detail->>'length')::int >= large_paste_chars()),
        'hashInCode', exists (select 1 from classwork_solutions r where r.student_id = s.id and r.code ~ '(^|\n)[ \t]*##+[ \t]'),
        'solutions', coalesce((select jsonb_object_agg(r.task_id::text, jsonb_strip_nulls(jsonb_build_object(
            'passed', r.passed, 'total', r.total, 'checks', r.checks, 'checkedAt', r.checked_at,
            'solvedAt', r.solved_at, 'updatedAt', r.updated_at, 'hasCode', r.code <> '',
            'badges', r.badges, 'bestScore', r.best_score, 'publishedAt', r.published_at, 'points', r.points,
            'bestPassed', r.best_passed, 'bestAt', r.best_at,
            'hintsUsed', case when cardinality(r.hints_used) > 0 then to_jsonb(r.hints_used) end)))
          from classwork_solutions r where r.student_id = s.id), '{}'::jsonb))
        order by s.joined_at)
      from classwork_students s where s.classwork_id = c.id), '[]'::jsonb))
    || case when c.mode = 'hackathon' then jsonb_build_object('board', _hack_board(c.id)) else '{}'::jsonb end;
end $$;

-- Код ученика по задаче (для учителя).
create or replace function public.classwork_solution(p_student_id bigint, p_task_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  s classwork_students;
  r classwork_solutions;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select st.* into s from classwork_students st join classworks c on c.id = st.classwork_id
  where st.id = p_student_id and c.teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
  select * into r from classwork_solutions where student_id = s.id and task_id = p_task_id;
  return jsonb_build_object('name', s.name, 'code', coalesce(r.code, ''), 'passed', r.passed, 'total', r.total,
    'checks', coalesce(r.checks, 0), 'solvedAt', r.solved_at, 'updatedAt', r.updated_at,
    'badges', r.badges, 'bestScore', r.best_score, 'thumb', r.thumb, 'publishedAt', r.published_at,
    'points', r.points, 'note', r.note);
end $$;

create or replace function public.delete_classwork_student(p_student_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  delete from classwork_students st using classworks c
  where st.id = p_student_id and c.id = st.classwork_id and c.teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
end $$;

-- Ученик

create or replace function public.classwork_by_code(p_code text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c classworks;
begin
  select * into c from classworks where code = upper(trim(p_code));
  if not found then raise exception 'classwork_not_found'; end if;
  return jsonb_build_object('title', c.title, 'code', c.code, 'isOpen', c.is_open, 'mode', c.mode, 'lang', c.lesson_lang);
end $$;

create or replace function public.join_classwork(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  c classworks;
  s classwork_students;
begin
  select * into c from classworks where code = upper(trim(p_code));
  if not found then raise exception 'classwork_not_found'; end if;
  if not c.is_open then raise exception 'classwork_closed'; end if;
  if c.mode = 'hackathon' and c.ends_at is not null and c.ends_at <= coalesce(c.paused_at, now()) then raise exception 'hackathon_over'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'name_required'; end if;
  insert into classwork_students (classwork_id, name) values (c.id, left(trim(p_name), 100)) returning * into s;
  return s.token;
end $$;

-- Задачи для ученика: входные данные всех тестов, ожидаемый вывод — только у примеров.
create or replace function public.classwork_attempt(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  c classworks;
  hack boolean;
begin
  select * into c from classworks where id = s.classwork_id;
  hack := c.mode = 'hackathon';
  return jsonb_build_object(
    'title', c.title, 'isOpen', c.is_open, 'name', s.name, 'mode', c.mode,
    'brief', case when hack and c.started_at is null then null else c.brief end,
    'watch', c.watch, 'maxLeaves', c.max_leaves, 'pasteLimit', c.paste_limit, 'locked', s.locked_at is not null,
    'durationMin', c.duration_min, 'startedAt', c.started_at, 'endsAt', c.ends_at, 'pausedAt', c.paused_at, 'showBoard', c.show_board, 'now', now(),
    -- До старта хакатона задачи не показываем никому.
    'tasks', case when hack and c.started_at is null then '[]'::jsonb else
      coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'text', t.text, 'lang', t.lang,
        'kind', t.kind, 'game', t.game, 'starter', case when hack then null else t.starter end, 'points', t.points,
        -- Подсказки: название и цена; текст — только у открытых.
        'hints', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', h->>'title', 'cost', (h->>'cost')::int,
                    'text', case when (n - 1)::int = any(coalesce(u.used, '{}')) then h->>'text' end)) order by n), '[]'::jsonb)
                  from jsonb_array_elements(t.hints) with ordinality as a(h, n)
                  left join lateral (select r.hints_used as used from classwork_solutions r where r.student_id = s.id and r.task_id = t.id) u on true),
        'tests', coalesce((select jsonb_agg(case when (x->>'visible')::boolean and not hack
                    then jsonb_strip_nulls(jsonb_build_object('input', x->'input', 'output', x->'output', 'visible', true, 'code', x->'code'))
                    else jsonb_strip_nulls(jsonb_build_object('input', x->'input', 'visible', false, 'code', x->'code')) end order by n)
                  from jsonb_array_elements(t.tests) with ordinality as a(x, n)), '[]'::jsonb))
        order by t.position, t.id)
      from classwork_tasks t where t.classwork_id = c.id), '[]'::jsonb) end,
    'solutions', coalesce((select jsonb_object_agg(r.task_id::text, jsonb_strip_nulls(jsonb_build_object(
        'code', r.code, 'passed', r.passed, 'total', r.total, 'solvedAt', r.solved_at,
        'badges', r.badges, 'bestScore', r.best_score, 'publishedAt', r.published_at, 'points', r.points, 'note', r.note,
        'bestPassed', r.best_passed, 'hintsUsed', case when cardinality(r.hints_used) > 0 then to_jsonb(r.hints_used) end)))
      from classwork_solutions r where r.student_id = s.id), '{}'::jsonb));
end $$;

-- Короткое состояние хакатона для частой проверки у ученика (каждые 5 секунд): старт, пауза, конец.
-- Если что-то поменялось, страница загружает задачи заново через classwork_attempt.
create or replace function public.classwork_state(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  c classworks;
begin
  select * into c from classworks where id = s.classwork_id;
  return jsonb_build_object('isOpen', c.is_open, 'locked', s.locked_at is not null, 'startedAt', c.started_at,
    'endsAt', c.ends_at, 'pausedAt', c.paused_at, 'now', now());
end $$;

create or replace function public._cw_task_for(s public.classwork_students, p_task_id bigint) returns public.classwork_tasks
language plpgsql stable security definer set search_path = public as $$
declare
  t classwork_tasks;
  c classworks;
begin
  select * into c from classworks where id = s.classwork_id;
  if not c.is_open then raise exception 'classwork_closed'; end if;
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  if c.mode = 'problem' then
    select * into t from classwork_tasks where id = p_task_id and classwork_id = s.classwork_id;
    if not found then raise exception 'not_found'; end if;
    -- Этап 2: только своя проблема. Этап 3 (своя решена): любая проблема своей игры — помочь команде.
    if s.problem_task_id is null then raise exception 'problem_stage1'; end if;
    if t.id <> s.problem_task_id and (
         t.game->>'game' is distinct from (select x.game->>'game' from classwork_tasks x where x.id = s.problem_task_id)
         or not exists (select 1 from classwork_solutions r where r.student_id = s.id and r.task_id = s.problem_task_id and r.solved_at is not null))
    then raise exception 'problem_not_yours'; end if;
    return t;
  end if;
  if c.mode = 'hackathon' then
    if c.started_at is null then raise exception 'hackathon_not_started'; end if;
    -- 30 секунд запаса: программа ученика могла ещё выполняться, когда время вышло.
    if c.ends_at is not null and coalesce(c.paused_at, now()) > c.ends_at + interval '30 seconds' then raise exception 'hackathon_over'; end if;
    -- Пауза: те же 30 секунд запаса на уже запущенную проверку.
    if c.paused_at is not null and now() > c.paused_at + interval '30 seconds' then raise exception 'hackathon_paused'; end if;
  end if;
  select * into t from classwork_tasks where id = p_task_id and classwork_id = s.classwork_id;
  if not found then raise exception 'not_found'; end if;
  return t;
end $$;
revoke execute on function public._cw_task_for(public.classwork_students, bigint) from public, anon, authenticated;

-- Сохраняет код (без проверки) — учитель видит, что ученик работает.
create or replace function public.classwork_save(p_token uuid, p_task_id bigint, p_code text) returns void
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  t classwork_tasks := _cw_task_for(s, p_task_id);
begin
  insert into classwork_solutions (student_id, task_id, code, updated_at)
  values (s.id, t.id, left(coalesce(p_code, ''), 50000), now())
  on conflict (student_id, task_id) do update set code = excluded.code, updated_at = excluded.updated_at;
end $$;

-- Проверка тестами. Браузер ученика запускает программу на входных данных всех тестов и присылает
-- что она вывела: p_results = [{ "output": "...", "error": "...", "timeout": false }] по порядку тестов;
-- p_compile_error — текст ошибки компиляции (тогда тесты не пройдены).
-- Возвращает число пройденных тестов и по каждому тесту: прошёл ли он, а для примеров — ещё ожидание.
create or replace function public.classwork_check(p_token uuid, p_task_id bigint, p_code text, p_results jsonb,
  p_compile_error text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  t classwork_tasks := _cw_task_for(s, p_task_id);
  res jsonb := case when jsonb_typeof(p_results) = 'array' then p_results else '[]'::jsonb end;
  compiled boolean := coalesce(trim(p_compile_error), '') = '';
  details jsonb;
  n_total int := jsonb_array_length(t.tests);
  n_passed int;
  best int;
  used int[];
begin
  if t.kind <> 'code' and jsonb_array_length(t.tests) = 0 then raise exception 'invalid_task_kind'; end if;
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'ok', ok, 'visible', visible,
      'expected', case when visible then x->>'output' end)) order by n), '[]'::jsonb),
    count(*) filter (where ok)
  into details, n_passed
  from (
    select a.x, a.n, coalesce((a.x->>'visible')::boolean, false) as visible,
      compiled and r is not null and not coalesce((r->>'timeout')::boolean, false)
        and coalesce(trim(r->>'error'), '') = '' and _cw_norm(r->>'output') = _cw_norm(a.x->>'output') as ok
    from jsonb_array_elements(t.tests) with ordinality as a(x, n)
    left join lateral (select res->(a.n::int - 1) as r) rr on true
  ) z;
  insert into classwork_solutions (student_id, task_id, code, passed, total, checks, checked_at, solved_at, updated_at,
                                   best_passed, best_at)
  values (s.id, t.id, left(coalesce(p_code, ''), 50000), n_passed, n_total, 1, now(),
          case when n_passed = n_total then now() end, now(), n_passed, case when n_passed > 0 then now() end)
  on conflict (student_id, task_id) do update set
    code = excluded.code, passed = excluded.passed, total = excluded.total,
    checks = classwork_solutions.checks + 1, checked_at = excluded.checked_at, updated_at = excluded.updated_at,
    solved_at = coalesce(classwork_solutions.solved_at, excluded.solved_at),
    best_at = case when excluded.best_passed > coalesce(classwork_solutions.best_passed, 0) then excluded.checked_at
                   else classwork_solutions.best_at end,
    best_passed = greatest(classwork_solutions.best_passed, excluded.best_passed)
  returning best_passed, hints_used into best, used;
  return jsonb_build_object('passed', n_passed, 'total', n_total, 'tests', details,
    'solved', n_passed = n_total, 'bestPassed', best,
    'score', _cw_task_score(t.points, t.hints, used, best, n_total),
    'maxScore', greatest(0, t.points - _cw_hint_cost(t.hints, used)));
end $$;


-- Открыть подсказку (номер с 0). Повторное открытие ничего не стоит. Возвращает её текст,
-- номера открытых подсказок и сколько баллов теперь можно получить за задачу.
create or replace function public.classwork_hint(p_token uuid, p_task_id bigint, p_index int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  t classwork_tasks := _cw_task_for(s, p_task_id);
  used int[];
begin
  if p_index is null or p_index < 0 or p_index >= jsonb_array_length(t.hints) then raise exception 'not_found'; end if;
  insert into classwork_solutions (student_id, task_id, code, hints_used) values (s.id, t.id, '', array[p_index])
  on conflict (student_id, task_id) do update set hints_used =
    case when p_index = any(classwork_solutions.hints_used) then classwork_solutions.hints_used
         else classwork_solutions.hints_used || p_index end
  returning hints_used into used;
  insert into classwork_events (student_id, type, detail)
  values (s.id, 'hint', jsonb_build_object('taskId', t.id, 'index', p_index, 'cost', (t.hints->p_index->>'cost')::int));
  return jsonb_build_object('text', t.hints->p_index->>'text', 'used', to_jsonb(used),
    'maxScore', greatest(0, t.points - _cw_hint_cost(t.hints, used)));
end $$;

-- ---------------------------------------------------------------------------------------------
-- Игры (ООП) в классной работе — задачи kind = 'game'.
-- Ученик пишет игру на Python (движок public/game-engine.py), запускает её у себя в браузере и
-- публикует: код, пройденные ООП-проверки (их считает браузер по тексту кода, учитель на своей
-- странице пересчитывает их по сохранённому коду), лучший счёт и картинку. Задача решена, когда
-- игра опубликована и пройдены все проверки, которые выбрал учитель. Учитель ставит баллы.

-- Задача-игра ученика (без проверки, открыта ли классная работа — для просмотра галереи).
create or replace function public._cw_game_task(s public.classwork_students, p_task_id bigint) returns public.classwork_tasks
language plpgsql stable security definer set search_path = public as $$
declare t classwork_tasks;
begin
  select * into t from classwork_tasks where id = p_task_id and classwork_id = s.classwork_id and kind = 'game';
  if not found then raise exception 'not_found'; end if;
  return t;
end $$;
revoke execute on function public._cw_game_task(public.classwork_students, bigint) from public, anon, authenticated;

create or replace function public.classwork_game_publish(p_token uuid, p_task_id bigint, p_code text, p_badges jsonb,
  p_score numeric default null, p_thumb text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  t classwork_tasks := _cw_task_for(s, p_task_id);
  v_badges jsonb;
  v_thumb text := case when p_thumb like 'data:image/jpeg;base64,%' and length(p_thumb) <= 60000 then p_thumb end;
  v_score numeric := case when p_score is not null and p_score between -1e9 and 1e9 then round(p_score, 2) end;
  v_solved boolean;
  r classwork_solutions;
begin
  if t.kind <> 'game' then raise exception 'invalid_task_kind'; end if;
  if coalesce(trim(p_code), '') = '' then raise exception 'game_empty'; end if;
  select coalesce(jsonb_agg(distinct b), '[]'::jsonb) into v_badges
  from jsonb_array_elements_text(case when jsonb_typeof(p_badges) = 'array' then p_badges else '[]'::jsonb end) b
  where b in ('classes', 'enc', 'parent', 'poly', 'static');
  v_solved := coalesce(t.game->'require', '[]'::jsonb) <@ v_badges;
  insert into classwork_solutions (student_id, task_id, code, badges, best_score, thumb, published_at, checks, checked_at, solved_at, updated_at)
  values (s.id, t.id, left(p_code, 50000), v_badges, v_score, v_thumb, now(), 1, now(), case when v_solved then now() end, now())
  on conflict (student_id, task_id) do update set
    code = excluded.code, badges = excluded.badges,
    best_score = case when excluded.best_score is null then classwork_solutions.best_score
                      else greatest(classwork_solutions.best_score, excluded.best_score) end,
    thumb = coalesce(excluded.thumb, classwork_solutions.thumb),
    published_at = excluded.published_at, checks = classwork_solutions.checks + 1, checked_at = excluded.checked_at,
    solved_at = coalesce(classwork_solutions.solved_at, excluded.solved_at), updated_at = excluded.updated_at
  returning * into r;
  return jsonb_build_object('solved', v_solved, 'solvedAt', r.solved_at, 'publishedAt', r.published_at,
    'badges', r.badges, 'bestScore', r.best_score, 'missing',
    coalesce((select jsonb_agg(x) from jsonb_array_elements_text(coalesce(t.game->'require', '[]'::jsonb)) x
              where not v_badges ? x), '[]'::jsonb));
end $$;

-- Игра вызвала report_score(): запоминаем лучший счёт.
create or replace function public.classwork_game_score(p_token uuid, p_task_id bigint, p_score numeric) returns numeric
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  t classwork_tasks := _cw_task_for(s, p_task_id);
  v numeric;
begin
  if t.kind <> 'game' then raise exception 'invalid_task_kind'; end if;
  if p_score is null or not (p_score between -1e9 and 1e9) then raise exception 'invalid_score'; end if;
  insert into classwork_solutions (student_id, task_id, best_score) values (s.id, t.id, round(p_score, 2))
  on conflict (student_id, task_id) do update set
    best_score = greatest(classwork_solutions.best_score, excluded.best_score)
  returning best_score into v;
  return v;
end $$;

-- Галерея: опубликованные игры класса по задаче (если учитель её не выключил). Можно смотреть и после закрытия.
create or replace function public.classwork_gallery(p_token uuid, p_task_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  t classwork_tasks := _cw_game_task(s, p_task_id);
begin
  if not coalesce((t.game->>'gallery')::boolean, true) then raise exception 'gallery_off'; end if;
  return coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('name', st.name, 'mine', st.id = s.id,
      'code', r.code, 'thumb', r.thumb, 'bestScore', r.best_score, 'badges', r.badges, 'publishedAt', r.published_at,
      'points', r.points)) order by r.points desc nulls last, r.best_score desc nulls last, r.published_at)
    from classwork_solutions r join classwork_students st on st.id = r.student_id
    where r.task_id = t.id and r.published_at is not null), '[]'::jsonb);
end $$;

-- Учитель: все опубликованные игры по задаче, с кодом и картинками.
create or replace function public.classwork_games(p_id bigint, p_task_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if not exists (select 1 from classwork_tasks where id = p_task_id and classwork_id = c.id and kind = 'game') then
    raise exception 'not_found';
  end if;
  return coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('studentId', st.id, 'name', st.name,
      'code', r.code, 'thumb', r.thumb, 'bestScore', r.best_score, 'badges', r.badges, 'publishedAt', r.published_at,
      'solvedAt', r.solved_at, 'points', r.points, 'note', r.note)) order by r.points desc nulls last, r.best_score desc nulls last, r.published_at)
    from classwork_solutions r join classwork_students st on st.id = r.student_id
    where r.task_id = p_task_id and r.published_at is not null), '[]'::jsonb);
end $$;

-- Баллы (0–100) и комментарий учителя к игре ученика; null — убрать баллы.
create or replace function public.classwork_set_points(p_student_id bigint, p_task_id bigint, p_points int, p_note text default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students;
  r classwork_solutions;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select st.* into s from classwork_students st join classworks c on c.id = st.classwork_id
  where st.id = p_student_id and c.teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
  if not exists (select 1 from classwork_tasks where id = p_task_id and classwork_id = s.classwork_id and kind = 'game') then
    raise exception 'not_found';
  end if;
  if p_points is not null and (p_points < 0 or p_points > 100) then raise exception 'invalid_points'; end if;
  insert into classwork_solutions (student_id, task_id, points, note)
  values (s.id, p_task_id, p_points, nullif(left(trim(coalesce(p_note, '')), 2000), ''))
  on conflict (student_id, task_id) do update set points = excluded.points, note = excluded.note
  returning * into r;
  return jsonb_build_object('points', r.points, 'note', r.note);
end $$;


-- ---------------------------------------------------------------------------------------------
-- Хакатон (классная работа mode = 'hackathon'): старт, таймер и таблица лидеров.

-- Таблица лидеров: по каждому ученику баллы за задачи (баллы задачи × доля тестов лучшей попытки),
-- сумма, сколько задач решено полностью. Выше — больше баллов; при равенстве — кто раньше набрал
-- свой результат (время последнего улучшения), потом меньше проверок.
create or replace function public._hack_board(p_id bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  with per as (
    select st.id as sid, st.name, t.id as tid, r.best_passed, r.best_at, coalesce(r.checks, 0) as checks,
      jsonb_array_length(t.tests) as n,
      _cw_task_score(t.points, t.hints, r.hints_used, r.best_passed, jsonb_array_length(t.tests)) as score,
      coalesce(cardinality(r.hints_used), 0) as hints
    from classwork_students st
    cross join classwork_tasks t
    left join classwork_solutions r on r.student_id = st.id and r.task_id = t.id
    where st.classwork_id = p_id and t.classwork_id = p_id and jsonb_array_length(t.tests) > 0
  ), tot as (
    select sid, name, sum(score)::int as score,
      count(*) filter (where n > 0 and best_passed >= n)::int as solved,
      max(best_at) filter (where score > 0) as last_at, sum(checks)::int as checks,
      jsonb_object_agg(tid::text, jsonb_build_object('score', score, 'passed', coalesce(best_passed, 0), 'total', n, 'hints', hints)) as tasks
    from per group by sid, name
  )
  select coalesce(jsonb_agg(jsonb_build_object('studentId', sid, 'name', name, 'rank', rk, 'score', score,
      'solved', solved, 'lastAt', last_at, 'checks', checks, 'tasks', tasks) order by rk, name), '[]'::jsonb)
  from (select tot.*, rank() over (order by score desc, last_at asc nulls last) as rk from tot) z
$$;
revoke execute on function public._hack_board(bigint) from public, anon, authenticated;

-- Настройки хакатона: длительность в минутах (null — без таймера, до кнопки «Завершить») и видна ли
-- ученикам таблица лидеров. Если хакатон уже идёт, новое время окончания считается от старта.
create or replace function public.set_hackathon(p_id bigint, p_duration_min int, p_show_board boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if c.mode <> 'hackathon' then raise exception 'not_hackathon'; end if;
  if p_duration_min is not null and (p_duration_min < 1 or p_duration_min > 1440) then raise exception 'invalid_duration'; end if;
  update classworks set duration_min = p_duration_min, show_board = coalesce(p_show_board, true),
    ends_at = case when started_at is not null and (ends_at is null or ends_at > coalesce(paused_at, now()))
                   then case when p_duration_min is null then null
                             -- Прошлые паузы прибавляем; текущая прибавится при «Продолжить».
                             else started_at + make_interval(mins => p_duration_min, secs => paused_sec) end
                   else ends_at end
  where id = c.id returning * into c;
  return _classwork_json(c);
end $$;

-- Управление хакатоном: 'start' — открыть задачи всем и запустить таймер; 'finish' — завершить сейчас;
-- 'extend' — добавить p_minutes минут (и продолжить уже завершённый); 'restart' — начать заново:
-- результаты и код учеников стираются, ученики остаются, хакатон ждёт нового старта;
-- 'pause' — остановить таймер и скрыть задачи; 'resume' — продолжить, время окончания сдвигается на длину паузы.
create or replace function public.hackathon_control(p_id bigint, p_action text, p_minutes int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if c.mode <> 'hackathon' then raise exception 'not_hackathon'; end if;
  if p_action = 'start' then
    if c.started_at is not null then raise exception 'hackathon_started'; end if;
    if not exists (select 1 from classwork_tasks where classwork_id = c.id) then raise exception 'no_tasks'; end if;
    update classworks set started_at = now(), is_open = true, paused_at = null, paused_sec = 0,
      ends_at = case when duration_min is null then null else now() + make_interval(mins => duration_min) end
    where id = c.id returning * into c;
  elsif p_action = 'finish' then
    if c.started_at is null then raise exception 'hackathon_not_started'; end if;
    update classworks set ends_at = least(coalesce(ends_at, now()), coalesce(paused_at, now())), paused_at = null
    where id = c.id returning * into c;
  elsif p_action = 'extend' then
    if c.started_at is null then raise exception 'hackathon_not_started'; end if;
    if p_minutes is null or p_minutes < 1 or p_minutes > 600 then raise exception 'invalid_duration'; end if;
    if c.ends_at is null then raise exception 'no_time_limit'; end if;
    update classworks set ends_at = greatest(ends_at, coalesce(paused_at, now())) + make_interval(mins => p_minutes) where id = c.id returning * into c;
  elsif p_action = 'pause' then
    if c.started_at is null then raise exception 'hackathon_not_started'; end if;
    if c.ends_at is not null and c.ends_at <= now() then raise exception 'hackathon_over'; end if;
    if c.paused_at is null then
      update classworks set paused_at = now() where id = c.id returning * into c;
    end if;
  elsif p_action = 'resume' then
    if c.paused_at is not null then
      update classworks set ends_at = ends_at + (now() - paused_at),
        paused_sec = paused_sec + greatest(0, extract(epoch from now() - paused_at)::int), paused_at = null
      where id = c.id returning * into c;
    end if;
  elsif p_action = 'restart' then
    delete from classwork_solutions r using classwork_students st where st.id = r.student_id and st.classwork_id = c.id;
    delete from classwork_events ev using classwork_students st where st.id = ev.student_id and st.classwork_id = c.id;
    update classwork_students set locked_at = null where classwork_id = c.id;
    update classworks set started_at = null, ends_at = null, paused_at = null, paused_sec = 0 where id = c.id returning * into c;
  else
    raise exception 'invalid_action';
  end if;
  return _classwork_json(c);
end $$;

-- Таблица лидеров для ученика (без кода), если учитель её не скрыл. Видна и после окончания.
create or replace function public.hackathon_board(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  c classworks;
begin
  select * into c from classworks where id = s.classwork_id;
  if c.mode <> 'hackathon' then raise exception 'not_hackathon'; end if;
  if not c.show_board then raise exception 'board_off'; end if;
  return coalesce((select jsonb_agg(x - 'studentId' - 'checks' || jsonb_build_object('mine', (x->>'studentId')::bigint = s.id) order by n)
    from jsonb_array_elements(_hack_board(c.id)) with ordinality as a(x, n)), '[]'::jsonb);
end $$;


-- ---------------------------------------------------------------------------------------------
-- Контроль учеников в классной работе и хакатоне (как строгий режим экзамена).

-- Настройки контроля. p_max_leaves: 1–100 или null (не блокировать); p_paste_limit: 20–100000 или null.
create or replace function public.set_classwork_watch(p_id bigint, p_watch boolean, p_max_leaves int, p_paste_limit int)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if p_max_leaves is not null and (p_max_leaves < 1 or p_max_leaves > 100) then raise exception 'invalid_request'; end if;
  if p_paste_limit is not null and (p_paste_limit < 20 or p_paste_limit > 100000) then raise exception 'invalid_request'; end if;
  update classworks set watch = coalesce(p_watch, false), max_leaves = p_max_leaves, paste_limit = p_paste_limit
  where id = c.id returning * into c;
  return _classwork_json(c);
end $$;

-- Уходы со страницы с последней разблокировки.
create or replace function public._cw_leaves_since_unlock(p_student bigint) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from classwork_events
  where student_id = p_student and type = 'leave'
    and id > coalesce((select max(id) from classwork_events where student_id = p_student and type = 'unlock'), 0)
$$;
revoke execute on function public._cw_leaves_since_unlock(bigint) from public, anon, authenticated;

-- Событие от ученика. p_type: leave {reason} | return {awayMs} | paste {length, blocked, hash, taskId, text}.
-- Пишется, только когда учитель включил контроль и работа идёт (хакатон начался и не закончился).
-- Возвращает, заблокирована ли работа.
create or replace function public.classwork_event(p_token uuid, p_type text, p_detail jsonb default '{}') returns boolean
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  c classworks;
  d jsonb := coalesce(p_detail, '{}'::jsonb);
  last_focus text;
begin
  select * into c from classworks where id = s.classwork_id;
  if not c.watch or not c.is_open or s.locked_at is not null
     or (c.mode = 'hackathon' and (c.started_at is null or c.paused_at is not null or (c.ends_at is not null and c.ends_at <= now()))) then
    return s.locked_at is not null;
  end if;
  select type into last_focus from classwork_events
  where student_id = s.id and type in ('leave', 'return') order by id desc limit 1;
  if p_type = 'leave' then
    if last_focus = 'leave' then return false; end if;
    insert into classwork_events (student_id, type, detail)
    values (s.id, 'leave', jsonb_build_object('reason', left(coalesce(d->>'reason', 'hidden'), 20)));
    if c.max_leaves is not null and _cw_leaves_since_unlock(s.id) >= c.max_leaves then
      update classwork_students set locked_at = now() where id = s.id;
      insert into classwork_events (student_id, type, detail) values (s.id, 'lock', jsonb_build_object('leaves', c.max_leaves));
      return true;
    end if;
  elsif p_type = 'return' then
    if last_focus is distinct from 'leave' then return false; end if;
    insert into classwork_events (student_id, type, detail) values (s.id, 'return', jsonb_build_object(
      'awayMs', greatest(0, least(coalesce((d->>'awayMs')::numeric, 0), 86400000))::bigint));
  elsif p_type = 'paste' then
    insert into classwork_events (student_id, type, detail) values (s.id, 'paste', jsonb_build_object(
      'length', greatest(0, least(coalesce((d->>'length')::numeric, length(coalesce(d->>'text', ''))), 10000000))::int,
      'blocked', coalesce(d->'blocked' = 'true'::jsonb, false),
      'hash', coalesce(d->'hash' = 'true'::jsonb, false),
      'taskId', case when jsonb_typeof(d->'taskId') = 'number' then (d->>'taskId')::bigint end,
      'snippet', left(coalesce(d->>'text', ''), 500)));
  else
    raise exception 'invalid_event';
  end if;
  return false;
end $$;

-- Учитель: события ученика (новые сверху).
create or replace function public.classwork_student_events(p_student_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s classwork_students;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select st.* into s from classwork_students st join classworks c on c.id = st.classwork_id
  where st.id = p_student_id and c.teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('type', type, 'detail', detail, 'at', at) order by id desc)
    from (select * from classwork_events where student_id = s.id order by id desc limit 300) ev), '[]'::jsonb);
end $$;

-- Учитель разблокирует ученика (уходы считаются заново).
create or replace function public.classwork_unlock_student(p_student_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare s classwork_students;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select st.* into s from classwork_students st join classworks c on c.id = st.classwork_id
  where st.id = p_student_id and c.teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
  if s.locked_at is null then return; end if;
  update classwork_students set locked_at = null where id = s.id;
  insert into classwork_events (student_id, type) values (s.id, 'unlock');
end $$;

-- ---------------------------------------------------------------------------------------------
-- «Решение проблемы» (classworks.mode = 'problem'). 3 игры × 7 проблем (tools/problem/content.py →
-- _problem_set() ниже). Проблема — «сломанный» метод класса игры; ученик чинит его блоками (Blockly).
-- Этап 1: песочница Treasure Hunter и опросник-рефлексия (classwork_students.sandbox, reflection).
-- Этап 2: после опросника ученику выпадает проблема (problem_task_id) — поровну по проблемам и играм;
--         с одноклассником можно обменяться проблемами, если он согласен (problem_swaps).
-- Этап 3: своя проблема решена → комната своей игры: чат, решения в блоках, лайки (problem_messages,
--         problem_likes); можно чинить и другие проблемы своей игры. Игра собрана, когда все 7 проблем
--         решены участниками комнаты; первая собранная игра даёт каждому участнику bonus_points.
alter table public.classworks add column if not exists bonus_points int not null default 30;
-- Язык урока для учеников (null — как выбрал сам ученик).
alter table public.classworks add column if not exists lesson_lang text;
alter table public.classwork_students add column if not exists problem_task_id bigint references public.classwork_tasks(id) on delete set null;
alter table public.classwork_students add column if not exists sandbox jsonb;
alter table public.classwork_students add column if not exists reflection jsonb;
alter table public.classwork_students add column if not exists reflected_at timestamptz;
alter table public.classwork_solutions add column if not exists blocks jsonb;
-- Этап 3: метод, написанный вручную на Python (из файла игры с пустыми методами), и его проверка.
alter table public.classwork_solutions add column if not exists py_code text;
alter table public.classwork_solutions add column if not exists py_passed int;
alter table public.classwork_solutions add column if not exists py_total int;
alter table public.classwork_solutions add column if not exists py_checks int not null default 0;
alter table public.classwork_solutions add column if not exists py_solved_at timestamptz;
alter table public.classwork_students add column if not exists py_file text;
-- Черновик метода на Python (то, что ученик сейчас пишет на своём месте) — для общего экрана команды.
alter table public.classwork_solutions add column if not exists py_draft text;
alter table public.classwork_solutions add column if not exists py_draft_at timestamptz;

create table if not exists public.problem_messages (
  id bigint generated always as identity primary key,
  classwork_id bigint not null references public.classworks(id) on delete cascade,
  room text not null,
  student_id bigint not null references public.classwork_students(id) on delete cascade,
  text text not null default '',
  task_id bigint references public.classwork_tasks(id) on delete set null,
  blocks jsonb,
  code text,
  created_at timestamptz not null default now()
);
create index if not exists problem_messages_room on public.problem_messages(classwork_id, room, id);
create table if not exists public.problem_likes (
  message_id bigint not null references public.problem_messages(id) on delete cascade,
  student_id bigint not null references public.classwork_students(id) on delete cascade,
  primary key (message_id, student_id)
);
create table if not exists public.problem_swaps (
  id bigint generated always as identity primary key,
  classwork_id bigint not null references public.classworks(id) on delete cascade,
  from_id bigint not null references public.classwork_students(id) on delete cascade,
  to_id bigint not null references public.classwork_students(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined', 'cancelled')),
  created_at timestamptz not null default now(),
  answered_at timestamptz
);
create index if not exists problem_swaps_cw on public.problem_swaps(classwork_id, status);
alter table public.problem_messages enable row level security;
alter table public.problem_likes enable row level security;
alter table public.problem_swaps enable row level security;

-- 21 задача-проблема в классную работу (при создании и при «Обновить проблемы»).
create or replace function public._problem_fill(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into classwork_tasks (classwork_id, position, title, text, lang, kind, reference, tests, game, points)
  select p_id, (x->>'n')::int + 10 * (array_position(array['td', 'rc', 'fm'], x->>'game') - 1), x->>'title', '', 'python', 'code',
    x->>'reference', x->'tests', jsonb_build_object('key', x->>'key', 'game', x->>'game', 'deps', x->>'deps'), 100
  from jsonb_array_elements(_problem_set()) x;
end $$;
revoke execute on function public._problem_fill(bigint) from public, anon, authenticated;

create or replace function public._pm_room(p_task bigint) returns text
language sql stable security definer set search_path = public as $$
  select game->>'game' from classwork_tasks where id = p_task
$$;
revoke execute on function public._pm_room(bigint) from public, anon, authenticated;

-- Решена ли своя проблема (этап 3).
create or replace function public._pm_solved(s public.classwork_students) returns boolean
language sql stable security definer set search_path = public as $$
  select s.problem_task_id is not null and exists (select 1 from classwork_solutions r
    where r.student_id = s.id and r.task_id = s.problem_task_id and r.solved_at is not null)
$$;
revoke execute on function public._pm_solved(public.classwork_students) from public, anon, authenticated;

-- Таблица игр: сколько проблем решили участники комнаты и когда игра собрана целиком.
create or replace function public._pm_board(p_id bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  with tasks as (
    select t.id, t.game->>'game' as room from classwork_tasks t where t.classwork_id = p_id
  ), firsts as (
    select tk.room, tk.id, min(r.solved_at) as at, min(r.py_solved_at) as py_at
    from tasks tk
    join classwork_solutions r on r.task_id = tk.id and (r.solved_at is not null or r.py_solved_at is not null)
    join classwork_students st on st.id = r.student_id and _pm_room(st.problem_task_id) = tk.room
    group by tk.room, tk.id
  ), rooms as (
    -- Игра собрана, когда все проблемы комнаты написаны вручную на Python и прошли тесты.
    select tk.room, count(*) as total, count(f.at) as blocks, count(f.py_at) as solved,
      case when count(f.py_at) = count(*) then max(f.py_at) end as finished_at
    from tasks tk left join firsts f on f.id = tk.id group by tk.room
  )
  select coalesce(jsonb_agg(jsonb_build_object('room', room, 'total', total, 'solved', solved, 'blocks', blocks, 'finishedAt', finished_at,
      'members', (select count(*) from classwork_students st where st.classwork_id = p_id and _pm_room(st.problem_task_id) = rooms.room),
      'place', case when finished_at is not null then (select count(*) from rooms r2 where r2.finished_at is not null and r2.finished_at <= rooms.finished_at) end)
    order by array_position(array['td', 'rc', 'fm'], room)), '[]'::jsonb)
  from rooms
$$;
revoke execute on function public._pm_board(bigint) from public, anon, authenticated;

-- Решения, из которых собирается игра комнаты: по каждой решённой проблеме — код того, кому она выпала
-- (если он решил), иначе первого решившего из комнаты.
create or replace function public._pm_fixes(p_id bigint, p_room text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(key, jsonb_build_object('code', code, 'by', name)), '{}'::jsonb) from (
    select distinct on (t.id) t.game->>'key' as key, r.code, st.name
    from classwork_tasks t
    join classwork_solutions r on r.task_id = t.id and r.solved_at is not null
    join classwork_students st on st.id = r.student_id and _pm_room(st.problem_task_id) = p_room
    where t.classwork_id = p_id and t.game->>'game' = p_room
    order by t.id, (st.problem_task_id = t.id) desc, r.solved_at
  ) z
$$;
revoke execute on function public._pm_fixes(bigint, text) from public, anon, authenticated;

-- То же для Python: метод, написанный вручную и прошедший тесты.
create or replace function public._pm_pyfixes(p_id bigint, p_room text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(key, jsonb_build_object('code', code, 'by', name)), '{}'::jsonb) from (
    select distinct on (t.id) t.game->>'key' as key, r.py_code as code, st.name
    from classwork_tasks t
    join classwork_solutions r on r.task_id = t.id and r.py_solved_at is not null
    join classwork_students st on st.id = r.student_id and _pm_room(st.problem_task_id) = p_room
    where t.classwork_id = p_id and t.game->>'game' = p_room
    order by t.id, (st.problem_task_id = t.id) desc, r.py_solved_at
  ) z
$$;
revoke execute on function public._pm_pyfixes(bigint, text) from public, anon, authenticated;

-- Общий экран команды: что сейчас написано на месте каждого метода (черновик того, кому выпала
-- проблема; если его нет — самый свежий черновик участника комнаты).
create or replace function public._pm_pydrafts(p_id bigint, p_room text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(key, jsonb_build_object('code', code, 'by', name, 'id', sid, 'at', at)), '{}'::jsonb) from (
    select distinct on (t.id) t.game->>'key' as key, r.py_draft as code, st.name, st.id as sid, r.py_draft_at as at
    from classwork_tasks t
    join classwork_solutions r on r.task_id = t.id and r.py_draft is not null
    join classwork_students st on st.id = r.student_id and _pm_room(st.problem_task_id) = p_room
    where t.classwork_id = p_id and t.game->>'game' = p_room
    order by t.id, (st.problem_task_id = t.id) desc, r.py_draft_at desc
  ) z
$$;
revoke execute on function public._pm_pydrafts(bigint, text) from public, anon, authenticated;

create or replace function public._pm_student(p_token uuid) returns public.classwork_students
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _cw_student(p_token);
  c classworks;
begin
  select * into c from classworks where id = s.classwork_id;
  if c.mode <> 'problem' then raise exception 'invalid_request'; end if;
  return s;
end $$;
revoke execute on function public._pm_student(uuid) from public, anon, authenticated;

-- Ученик: всё для страницы problem.html.
create or replace function public.problem_attempt(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  c classworks;
  my_room text;
  solved boolean;
begin
  select * into c from classworks where id = s.classwork_id;
  my_room := _pm_room(s.problem_task_id);
  solved := _pm_solved(s);
  return jsonb_build_object(
    'title', c.title, 'isOpen', c.is_open, 'name', s.name, 'me', s.id, 'brief', c.brief, 'bonus', c.bonus_points,
    'watch', c.watch, 'maxLeaves', c.max_leaves, 'pasteLimit', c.paste_limit, 'locked', s.locked_at is not null, 'now', now(),
    'stage', case when s.problem_task_id is null then 1 when not solved then 2 else 3 end,
    'sandbox', s.sandbox, 'reflected', s.reflected_at is not null,
    'taskId', s.problem_task_id, 'room', my_room,
    -- Задачи своей игры: тесты только у тех, что можно решать сейчас (своя; на этапе 3 — все своей игры).
    'tasks', case when my_room is null then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object(
        'id', t.id, 'key', t.game->>'key', 'deps', case when t.id = s.problem_task_id or solved then t.game->>'deps' end,
        'tests', case when t.id = s.problem_task_id or solved then
          (select jsonb_agg(jsonb_build_object('code', x->>'code', 'output', x->>'output') order by n)
           from jsonb_array_elements(t.tests) with ordinality a(x, n)) end) order by t.position)
      from classwork_tasks t where t.classwork_id = c.id and t.game->>'game' = my_room), '[]'::jsonb) end,
    'solutions', coalesce((select jsonb_object_agg(r.task_id::text, jsonb_strip_nulls(jsonb_build_object(
        'code', r.code, 'blocks', r.blocks, 'passed', r.passed, 'total', r.total, 'solvedAt', r.solved_at, 'checks', r.checks,
        'pyCode', r.py_code, 'pyPassed', r.py_passed, 'pyTotal', r.py_total, 'pySolvedAt', r.py_solved_at, 'pyChecks', r.py_checks,
        'pyDraft', r.py_draft)))
      from classwork_solutions r where r.student_id = s.id), '{}'::jsonb),
    'pyFile', s.py_file,
    -- Обмен проблемами (этап 2): одноклассники с выпавшей и ещё не решённой проблемой.
    'classmates', case when s.problem_task_id is not null and not solved then coalesce((select jsonb_agg(jsonb_build_object(
        'id', st.id, 'name', st.name, 'key', _t.game->>'key') order by st.name)
      from classwork_students st join classwork_tasks _t on _t.id = st.problem_task_id
      where st.classwork_id = c.id and st.id <> s.id and not _pm_solved(st)), '[]'::jsonb) else '[]'::jsonb end,
    'swaps', coalesce((select jsonb_agg(jsonb_build_object('id', w.id, 'incoming', w.to_id = s.id,
        'name', (select name from classwork_students where id = case when w.to_id = s.id then w.from_id else w.to_id end),
        'key', (select t.game->>'key' from classwork_students x join classwork_tasks t on t.id = x.problem_task_id
                where x.id = case when w.to_id = s.id then w.from_id else w.to_id end)) order by w.id)
      from problem_swaps w where w.status = 'pending' and (w.from_id = s.id or w.to_id = s.id)), '[]'::jsonb));
end $$;

-- Этап 1: какие опыты в песочнице ученик отметил (список номеров).
create or replace function public.problem_sandbox(p_token uuid, p_done jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare s classwork_students := _pm_student(p_token);
begin
  if jsonb_typeof(p_done) <> 'array' or jsonb_array_length(p_done) > 20 then raise exception 'invalid_request'; end if;
  update classwork_students set sandbox = p_done where id = s.id;
end $$;

-- Этап 1 → 2: опросник-рефлексия. Сохраняет ответы и выдаёт проблему (если ещё нет): та, что выпадала
-- реже всех, при равенстве — из игры, где меньше учеников, дальше случайно.
create or replace function public.problem_reflect(p_token uuid, p_answers jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  c classworks;
  pick bigint;
begin
  select * into c from classworks where id = s.classwork_id;
  if not c.is_open then raise exception 'classwork_closed'; end if;
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  if jsonb_typeof(p_answers) <> 'object' or length(p_answers::text) > 8000 then raise exception 'invalid_request'; end if;
  update classwork_students set reflection = p_answers, reflected_at = coalesce(reflected_at, now()) where id = s.id;
  if s.problem_task_id is null then
    perform pg_advisory_xact_lock(c.id);
    select t.id into pick from classwork_tasks t
    where t.classwork_id = c.id
    order by (select count(*) from classwork_students x where x.problem_task_id = t.id),
             (select count(*) from classwork_students x join classwork_tasks y on y.id = x.problem_task_id
              where x.classwork_id = c.id and y.game->>'game' = t.game->>'game'),
             random()
    limit 1;
    if pick is null then raise exception 'no_questions'; end if;
    update classwork_students set problem_task_id = pick where id = s.id;
  end if;
  return problem_attempt(p_token);
end $$;

-- Сохранить блоки и код (без проверки). Проверка — общая classwork_check.
create or replace function public.problem_save(p_token uuid, p_task_id bigint, p_code text, p_blocks jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  t classwork_tasks := _cw_task_for(s, p_task_id);
begin
  if length(coalesce(p_blocks::text, '')) > 200000 then raise exception 'invalid_request'; end if;
  insert into classwork_solutions (student_id, task_id, code, blocks, updated_at)
  values (s.id, t.id, left(coalesce(p_code, ''), 50000), p_blocks, now())
  on conflict (student_id, task_id) do update set code = excluded.code, blocks = excluded.blocks, updated_at = excluded.updated_at;
end $$;

-- Обмен проблемами: предложить (p_to — id одноклассника), ответить, отменить.
create or replace function public.problem_swap_request(p_token uuid, p_to bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  o classwork_students;
begin
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  select * into o from classwork_students where id = p_to and classwork_id = s.classwork_id and id <> s.id;
  if not found then raise exception 'not_found'; end if;
  if s.problem_task_id is null or o.problem_task_id is null or _pm_solved(s) or _pm_solved(o) then raise exception 'swap_not_allowed'; end if;
  if exists (select 1 from problem_swaps where status = 'pending' and from_id = s.id) then raise exception 'swap_pending'; end if;
  insert into problem_swaps (classwork_id, from_id, to_id) values (s.classwork_id, s.id, o.id);
  return problem_attempt(p_token);
end $$;

create or replace function public.problem_swap_answer(p_token uuid, p_swap bigint, p_accept boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  w problem_swaps;
  a classwork_students;
begin
  select * into w from problem_swaps where id = p_swap and status = 'pending' and (to_id = s.id or from_id = s.id) for update;
  if not found then raise exception 'not_found'; end if;
  if w.from_id = s.id then
    update problem_swaps set status = 'cancelled', answered_at = now() where id = w.id;
    return problem_attempt(p_token);
  end if;
  if not coalesce(p_accept, false) then
    update problem_swaps set status = 'declined', answered_at = now() where id = w.id;
    return problem_attempt(p_token);
  end if;
  select * into a from classwork_students where id = w.from_id;
  if _pm_solved(s) or _pm_solved(a) or s.problem_task_id is null or a.problem_task_id is null then
    update problem_swaps set status = 'cancelled', answered_at = now() where id = w.id;
    raise exception 'swap_not_allowed';
  end if;
  update classwork_students set problem_task_id = a.problem_task_id where id = s.id;
  update classwork_students set problem_task_id = s.problem_task_id where id = a.id;
  update problem_swaps set status = 'accepted', answered_at = now() where id = w.id;
  update problem_swaps set status = 'cancelled', answered_at = now()
  where status = 'pending' and id <> w.id and (from_id in (s.id, a.id) or to_id in (s.id, a.id));
  return problem_attempt(p_token);
end $$;

-- Этап 3: комната своей игры. p_after — id последнего полученного сообщения (новые после него).
create or replace function public.problem_room(p_token uuid, p_after bigint default 0) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  my_room text := _pm_room(s.problem_task_id);
begin
  if not _pm_solved(s) then raise exception 'problem_not_solved'; end if;
  return jsonb_build_object('room', my_room, 'now', now(),
    'members', (select coalesce(jsonb_agg(jsonb_build_object('id', st.id, 'name', st.name, 'key', t.game->>'key',
        'solved', _pm_solved(st)) order by t.position, st.name), '[]'::jsonb)
      from classwork_students st join classwork_tasks t on t.id = st.problem_task_id
      where st.classwork_id = s.classwork_id and t.game->>'game' = my_room),
    'fixes', _pm_fixes(s.classwork_id, my_room),
    'pyFixes', _pm_pyfixes(s.classwork_id, my_room),
    'pyDrafts', _pm_pydrafts(s.classwork_id, my_room),
    'board', _pm_board(s.classwork_id),
    'messages', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', m.id, 'name', st.name, 'mine', m.student_id = s.id,
        'text', m.text, 'key', t.game->>'key', 'blocks', m.blocks, 'at', m.created_at,
        'likes', (select count(*) from problem_likes l where l.message_id = m.id),
        'liked', exists (select 1 from problem_likes l where l.message_id = m.id and l.student_id = s.id))) order by m.id), '[]'::jsonb)
      from (select * from problem_messages where classwork_id = s.classwork_id and problem_messages.room = my_room
            and id > coalesce(p_after, 0) order by id desc limit 200) m
      join classwork_students st on st.id = m.student_id
      left join classwork_tasks t on t.id = m.task_id),
    -- Лайки меняются и у старых сообщений: отдельно счётчики последних 200.
    'likes', (select coalesce(jsonb_object_agg(m.id::text, jsonb_build_array(
        (select count(*) from problem_likes l where l.message_id = m.id),
        exists (select 1 from problem_likes l where l.message_id = m.id and l.student_id = s.id))), '{}'::jsonb)
      from (select id from problem_messages where classwork_id = s.classwork_id and problem_messages.room = my_room order by id desc limit 200) m));
end $$;

-- Этап 3: файл игры, в котором ученик пишет методы на Python (черновик).
create or replace function public.problem_py_save(p_token uuid, p_file text) returns void
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  c classworks;
begin
  select * into c from classworks where id = s.classwork_id;
  if not c.is_open then raise exception 'classwork_closed'; end if;
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  if not _pm_solved(s) then raise exception 'problem_not_solved'; end if;
  update classwork_students set py_file = left(coalesce(p_file, ''), 100000) where id = s.id;
end $$;

-- Этап 3: черновик своего метода на Python (сохраняется, пока ученик печатает; виден команде).
create or replace function public.problem_py_draft(p_token uuid, p_task_id bigint, p_code text) returns void
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  c classworks;
  t classwork_tasks;
begin
  select * into c from classworks where id = s.classwork_id;
  if not c.is_open then raise exception 'classwork_closed'; end if;
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  if not _pm_solved(s) then raise exception 'problem_not_solved'; end if;
  select * into t from classwork_tasks where id = p_task_id and classwork_id = s.classwork_id
    and game->>'game' = _pm_room(s.problem_task_id);
  if not found then raise exception 'problem_not_yours'; end if;
  insert into classwork_solutions (student_id, task_id, code, py_draft, py_draft_at)
  values (s.id, t.id, '', left(coalesce(p_code, ''), 20000), now())
  on conflict (student_id, task_id) do update set py_draft = excluded.py_draft, py_draft_at = excluded.py_draft_at;
end $$;

-- Этап 3: проверка метода, написанного на Python. p_code — метод, который браузер нашёл в файле
-- (класс и имя проблемы), p_results — вывод тестов. Сравнение — как в classwork_check.
create or replace function public.problem_py_check(p_token uuid, p_task_id bigint, p_code text, p_results jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  t classwork_tasks;
  c classworks;
  res jsonb := case when jsonb_typeof(p_results) = 'array' then p_results else '[]'::jsonb end;
  details jsonb;
  n_total int;
  n_passed int;
begin
  select * into c from classworks where id = s.classwork_id;
  if not c.is_open then raise exception 'classwork_closed'; end if;
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  if not _pm_solved(s) then raise exception 'problem_not_solved'; end if;
  select * into t from classwork_tasks where id = p_task_id and classwork_id = s.classwork_id
    and game->>'game' = _pm_room(s.problem_task_id);
  if not found then raise exception 'problem_not_yours'; end if;
  n_total := jsonb_array_length(t.tests);
  select coalesce(jsonb_agg(jsonb_build_object('ok', ok) order by n), '[]'::jsonb), count(*) filter (where ok)
  into details, n_passed
  from (
    select a.n, r is not null and not coalesce((r->>'timeout')::boolean, false)
        and coalesce(trim(r->>'error'), '') = '' and _cw_norm(r->>'output') = _cw_norm(a.x->>'output') as ok
    from jsonb_array_elements(t.tests) with ordinality as a(x, n)
    left join lateral (select res->(a.n::int - 1) as r) rr on true
  ) z;
  insert into classwork_solutions (student_id, task_id, code, py_code, py_passed, py_total, py_checks, py_solved_at)
  values (s.id, t.id, '', left(coalesce(p_code, ''), 20000), n_passed, n_total, 1, case when n_passed = n_total then now() end)
  on conflict (student_id, task_id) do update set
    -- В собранную игру идёт последний код, прошедший все тесты: неудачная проверка его не портит.
    py_code = case when excluded.py_solved_at is not null or classwork_solutions.py_solved_at is null
                   then excluded.py_code else classwork_solutions.py_code end,
    py_passed = excluded.py_passed, py_total = excluded.py_total,
    py_checks = classwork_solutions.py_checks + 1,
    py_solved_at = coalesce(classwork_solutions.py_solved_at, excluded.py_solved_at);
  return jsonb_build_object('passed', n_passed, 'total', n_total, 'tests', details, 'solved', n_passed = n_total);
end $$;

-- Сообщение в комнату. p_task — поделиться своим решением этой проблемы (блоки и код прикладываются).
create or replace function public.problem_post(p_token uuid, p_text text, p_task bigint default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  my_room text := _pm_room(s.problem_task_id);
  sol classwork_solutions;
  mid bigint;
begin
  if s.locked_at is not null then raise exception 'attempt_locked'; end if;
  if not _pm_solved(s) then raise exception 'problem_not_solved'; end if;
  if coalesce(trim(p_text), '') = '' and p_task is null then raise exception 'invalid_request'; end if;
  if exists (select 1 from problem_messages where student_id = s.id and created_at > now() - interval '2 seconds') then
    raise exception 'too_fast';
  end if;
  if p_task is not null then
    select r.* into sol from classwork_solutions r join classwork_tasks t on t.id = r.task_id
    where r.student_id = s.id and r.task_id = p_task and t.game->>'game' = my_room;
    if not found then raise exception 'not_found'; end if;
  end if;
  insert into problem_messages (classwork_id, room, student_id, text, task_id, blocks, code)
  values (s.classwork_id, my_room, s.id, left(coalesce(trim(p_text), ''), 500), p_task, sol.blocks, sol.code)
  returning id into mid;
  return mid;
end $$;

-- Лайк / снять лайк. Своё сообщение лайкнуть нельзя.
create or replace function public.problem_like(p_token uuid, p_message bigint) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  s classwork_students := _pm_student(p_token);
  m problem_messages;
begin
  if not _pm_solved(s) then raise exception 'problem_not_solved'; end if;
  select * into m from problem_messages where id = p_message and classwork_id = s.classwork_id and room = _pm_room(s.problem_task_id);
  if not found then raise exception 'not_found'; end if;
  if m.student_id = s.id then raise exception 'invalid_request'; end if;
  if exists (select 1 from problem_likes where message_id = m.id and student_id = s.id) then
    delete from problem_likes where message_id = m.id and student_id = s.id;
    return false;
  end if;
  insert into problem_likes (message_id, student_id) values (m.id, s.id);
  return true;
end $$;

-- Учитель: всё о классной работе «Решение проблемы».
create or replace function public.problem_overview(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if c.mode <> 'problem' then raise exception 'invalid_request'; end if;
  return _classwork_json(c) || jsonb_build_object('bonus', c.bonus_points, 'lang', c.lesson_lang,
    'tasks', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'key', t.game->>'key', 'reference', t.reference,
        'tests', jsonb_array_length(t.tests)) order by t.position), '[]'::jsonb) from classwork_tasks t where t.classwork_id = c.id),
    'board', _pm_board(c.id),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', st.id, 'name', st.name, 'joinedAt', st.joined_at, 'lastSeen', st.last_seen,
        'taskId', st.problem_task_id, 'room', _pm_room(st.problem_task_id), 'sandbox', st.sandbox,
        'reflection', st.reflection, 'reflectedAt', st.reflected_at, 'locked', st.locked_at is not null,
        'leaves', (select count(*) from classwork_events e where e.student_id = st.id and e.type = 'leave'),
        'pastes', (select count(*) from classwork_events e where e.student_id = st.id and e.type = 'paste'),
        'likes', (select count(*) from problem_likes l join problem_messages m on m.id = l.message_id where m.student_id = st.id),
        'messages', (select count(*) from problem_messages m where m.student_id = st.id),
        'solutions', (select coalesce(jsonb_object_agg(r.task_id::text, jsonb_strip_nulls(jsonb_build_object(
            'passed', r.passed, 'total', r.total, 'checks', r.checks, 'solvedAt', r.solved_at,
            'pyPassed', r.py_passed, 'pyTotal', r.py_total, 'pyChecks', nullif(r.py_checks, 0), 'pySolvedAt', r.py_solved_at))), '{}'::jsonb)
          from classwork_solutions r where r.student_id = st.id)) order by st.joined_at), '[]'::jsonb)
      from classwork_students st where st.classwork_id = c.id));
end $$;

-- Учитель: блоки и код ученика по проблеме.
create or replace function public.problem_solution(p_student_id bigint, p_task_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r classwork_solutions;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select x.* into r from classwork_solutions x join classwork_students st on st.id = x.student_id
    join classworks c on c.id = st.classwork_id
  where x.student_id = p_student_id and x.task_id = p_task_id and c.teacher_id = auth.uid();
  if not found then return null; end if;
  return jsonb_build_object('code', r.code, 'blocks', r.blocks, 'passed', r.passed, 'total', r.total, 'solvedAt', r.solved_at,
    'pyCode', r.py_code, 'pyPassed', r.py_passed, 'pyTotal', r.py_total, 'pySolvedAt', r.py_solved_at);
end $$;

-- Учитель: сообщения комнаты (последние 300) и удаление сообщения.
create or replace function public.problem_teacher_room(p_id bigint, p_room text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  return jsonb_build_object('fixes', _pm_fixes(c.id, p_room), 'pyFixes', _pm_pyfixes(c.id, p_room), 'pyDrafts', _pm_pydrafts(c.id, p_room),
    'messages', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', m.id, 'name', st.name, 'text', m.text,
        'key', t.game->>'key', 'blocks', m.blocks, 'at', m.created_at,
        'likes', (select count(*) from problem_likes l where l.message_id = m.id))) order by m.id), '[]'::jsonb)
      from (select * from problem_messages where classwork_id = c.id and room = p_room order by id desc limit 300) m
      join classwork_students st on st.id = m.student_id left join classwork_tasks t on t.id = m.task_id));
end $$;

create or replace function public.problem_delete_message(p_message bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  delete from problem_messages m using classworks c
  where m.id = p_message and c.id = m.classwork_id and c.teacher_id = auth.uid();
  if not found then raise exception 'not_found'; end if;
end $$;

-- Учитель: описание для учеников (что должно получиться).
create or replace function public.problem_set_brief(p_id bigint, p_brief text) returns void
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  update classworks set brief = nullif(left(trim(coalesce(p_brief, '')), 5000), '') where id = c.id;
end $$;

-- Учитель: язык урока для учеников ('ru', 'kk', 'en', 'tr'; пусто — каждый выбирает сам).
create or replace function public.problem_set_lang(p_id bigint, p_lang text) returns void
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if nullif(p_lang, '') is not null and p_lang not in ('ru', 'kk', 'en', 'tr') then raise exception 'invalid_request'; end if;
  update classworks set lesson_lang = nullif(p_lang, '') where id = c.id;
end $$;

-- Учитель: экстра-баллы первой собранной игре; выдать проблему ученику вручную (p_task null — вернуть на этап 1).
create or replace function public.problem_set_bonus(p_id bigint, p_bonus int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c classworks := _own_classwork(p_id);
begin
  if p_bonus is null or p_bonus < 0 or p_bonus > 1000 then raise exception 'invalid_request'; end if;
  update classworks set bonus_points = p_bonus where id = c.id;
  return problem_overview(p_id);
end $$;

create or replace function public.problem_assign(p_student_id bigint, p_task_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare st classwork_students;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select x.* into st from classwork_students x join classworks c on c.id = x.classwork_id
  where x.id = p_student_id and c.teacher_id = auth.uid() and c.mode = 'problem';
  if not found then raise exception 'not_found'; end if;
  if p_task_id is not null and not exists (select 1 from classwork_tasks where id = p_task_id and classwork_id = st.classwork_id) then
    raise exception 'not_found';
  end if;
  update classwork_students set problem_task_id = p_task_id where id = st.id;
  update problem_swaps set status = 'cancelled', answered_at = now()
  where status = 'pending' and (from_id = st.id or to_id = st.id);
end $$;

-- ---------- Профиль учителя и «Сообщество»: учителя делятся экзаменами ----------
-- Профиль: имя, о себе, школа, предмет и фото. Фото — маленькая картинка data:image/… (браузер сам
-- уменьшает её до 256 px), чтобы не заводить отдельное хранилище.
create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  bio text,
  school text,
  subject text,
  avatar text,
  updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;


create table if not exists public.exam_likes (
  exam_id bigint not null references public.exams(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (exam_id, user_id)
);
alter table public.exam_likes enable row level security;

-- Карточка учителя для чужих глаз: без почты.
create or replace function public._teacher_card(p_user uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'id', u.id,
    'name', coalesce(nullif(trim(p.display_name), ''), nullif(trim(u.raw_user_meta_data->>'name'), ''), split_part(u.email, '@', 1)),
    'avatar', p.avatar, 'school', p.school, 'subject', p.subject))
  from auth.users u left join profiles p on p.user_id = u.id where u.id = p_user
$$;

create or replace function public.my_profile() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return _teacher_card(auth.uid()) || jsonb_strip_nulls(jsonb_build_object(
    'bio', (select bio from profiles where user_id = auth.uid()),
    'shared', (select count(*) from exams where teacher_id = auth.uid() and shared_at is not null),
    'likes', (select count(*) from exam_likes l join exams e on e.id = l.exam_id where e.teacher_id = auth.uid()),
    'copies', (select count(*) from exams c join exams e on e.id = c.copied_from
               where e.teacher_id = auth.uid() and c.teacher_id <> auth.uid())));
end $$;

create or replace function public.save_profile(p_name text, p_bio text, p_school text, p_subject text, p_avatar text)
returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if length(coalesce(p_name, '')) > 80 or length(coalesce(p_bio, '')) > 600
     or length(coalesce(p_school, '')) > 120 or length(coalesce(p_subject, '')) > 80 then
    raise exception 'profile_too_long';
  end if;
  if coalesce(p_avatar, '') <> '' and (p_avatar !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$' or length(p_avatar) > 150000) then
    raise exception 'bad_avatar';
  end if;
  insert into profiles (user_id, display_name, bio, school, subject, avatar, updated_at)
  values (auth.uid(), nullif(trim(p_name), ''), nullif(trim(p_bio), ''), nullif(trim(p_school), ''),
          nullif(trim(p_subject), ''), nullif(p_avatar, ''), now())
  on conflict (user_id) do update set display_name = excluded.display_name, bio = excluded.bio,
    school = excluded.school, subject = excluded.subject, avatar = excluded.avatar, updated_at = now();
  return my_profile();
end $$;

-- Опубликовать свой экзамен в «Сообществе» (или снять). Пустой экзамен публиковать нельзя.
create or replace function public.set_exam_shared(p_exam_id bigint, p_shared boolean, p_note text default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if length(coalesce(p_note, '')) > 300 then raise exception 'profile_too_long'; end if;
  if p_shared and not exists (select 1 from questions where exam_id = e.id) then raise exception 'no_questions'; end if;
  update exams set shared_at = case when p_shared then coalesce(shared_at, now()) end,
    share_note = case when p_shared then nullif(trim(p_note), '') end
  where id = e.id;
  return jsonb_build_object('id', e.id, 'shared', p_shared);
end $$;

-- Карточка экзамена в ленте.
create or replace function public._shared_card(e public.exams) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'id', e.id, 'title', e.title, 'type', e.type, 'note', e.share_note, 'sharedAt', e.shared_at,
    'questionCount', (select count(*) from questions q where q.exam_id = e.id),
    'points', (select coalesce(sum(points), 0) from questions q where q.exam_id = e.id),
    'kinds', (select jsonb_agg(distinct q.kind) from questions q where q.exam_id = e.id),
    'author', _teacher_card(e.teacher_id),
    'mine', e.teacher_id = auth.uid(),
    'likes', (select count(*) from exam_likes l where l.exam_id = e.id),
    'liked', exists (select 1 from exam_likes l where l.exam_id = e.id and l.user_id = auth.uid()),
    'copies', (select count(*) from exams c where c.copied_from = e.id and c.teacher_id <> e.teacher_id)))
$$;

-- Лента «Сообщества»: поиск по названию, описанию, автору, школе и предмету; сортировка new | popular;
-- p_author — только экзамены одного учителя (его страница).
create or replace function public.community_exams(p_query text default null, p_sort text default 'new',
  p_author uuid default null, p_limit int default 60) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare q text := nullif(trim(coalesce(p_query, '')), '');
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  return coalesce((
    select jsonb_agg(_shared_card(x.e) order by x.ord)
    from (
      select e, row_number() over (order by
          case when p_sort = 'popular' then (select count(*) from exam_likes l where l.exam_id = e.id)
            + 2 * (select count(*) from exams c where c.copied_from = e.id and c.teacher_id <> e.teacher_id) end desc nulls last,
          e.shared_at desc) as ord
      from exams e
      left join profiles p on p.user_id = e.teacher_id
      left join auth.users u on u.id = e.teacher_id
      where e.shared_at is not null
        and (p_author is null or e.teacher_id = p_author)
        and (q is null or concat_ws(' ', e.title, e.share_note, p.display_name, p.school, p.subject, u.raw_user_meta_data->>'name') ilike '%' || q || '%')
      order by 2
      limit least(greatest(coalesce(p_limit, 60), 1), 200)
    ) x), '[]'::jsonb);
end $$;

-- Страница учителя: карточка, «о себе» и счётчики.
create or replace function public.teacher_public_profile(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if not exists (select 1 from auth.users where id = p_user) then raise exception 'not_found'; end if;
  return _teacher_card(p_user) || jsonb_strip_nulls(jsonb_build_object(
    'bio', (select bio from profiles where user_id = p_user),
    'shared', (select count(*) from exams where teacher_id = p_user and shared_at is not null),
    'likes', (select count(*) from exam_likes l join exams e on e.id = l.exam_id where e.teacher_id = p_user),
    'copies', (select count(*) from exams c join exams e on e.id = c.copied_from where e.teacher_id = p_user and c.teacher_id <> p_user)));
end $$;

-- Просмотр опубликованного экзамена: вопросы и варианты без правильных ответов (ответы — после копирования).
create or replace function public.shared_exam_preview(p_exam_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select * into e from exams where id = p_exam_id and (shared_at is not null or teacher_id = auth.uid());
  if not found then raise exception 'not_shared'; end if;
  return _shared_card(e) || jsonb_build_object('questions', coalesce((
    select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'kind', q.kind, 'text', q.text, 'points', q.points, 'lang', q.code_lang,
      'options', case when q.kind in ('choice', 'order') then q.options end)) order by q.position)
    from questions q where q.exam_id = e.id), '[]'::jsonb));
end $$;

create or replace function public.toggle_exam_like(p_exam_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare liked boolean;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if not exists (select 1 from exams where id = p_exam_id and shared_at is not null) then raise exception 'not_shared'; end if;
  delete from exam_likes where exam_id = p_exam_id and user_id = auth.uid();
  liked := not found;
  if liked then insert into exam_likes (exam_id, user_id) values (p_exam_id, auth.uid()); end if;
  return jsonb_build_object('liked', liked, 'likes', (select count(*) from exam_likes where exam_id = p_exam_id));
end $$;

-- Копия чужого опубликованного экзамена — новый черновик учителя. Материалы библиотеки автора,
-- класс и настройки строгого режима не копируются: это личное у каждого учителя.
create or replace function public.copy_shared_exam(p_exam_id bigint, p_title text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  e exams;
  c exams;
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  select * into e from exams where id = p_exam_id and (shared_at is not null or teacher_id = auth.uid());
  if not found then raise exception 'not_shared'; end if;
  insert into exams (teacher_id, title, type, shuffle, tools, tools_sheet, pick_count, copied_from)
  values (auth.uid(), left(coalesce(nullif(trim(p_title), ''), e.title), 200), e.type, e.shuffle, e.tools, e.tools_sheet, e.pick_count, e.id)
  returning * into c;
  insert into questions (exam_id, position, kind, text, options, correct_index, points, reference, rubric, code_lang, starter, tests, spec)
  select c.id, position, kind, text, options, correct_index, points, reference, rubric, code_lang, starter, tests, spec
  from questions where exam_id = e.id order by position;
  return _exam_json(c);
end $$;

revoke execute on function public._teacher_card(uuid), public._shared_card(public.exams) from public, anon, authenticated;

-- ---------- Примерная оценка ученику сразу после сдачи ----------
-- Сколько работ одного экзамена ИИ проверяет сразу (дальше — только автопроверка, остальное оценит учитель).
create or replace function public._estimate_limit() returns int language sql immutable as $$ select 200 $$;

-- Что видит ученик после сдачи: примерный балл из максимума его варианта и сколько вопросов ещё ждут оценки.
-- null — работа не сдана или учитель выключил показ.
create or replace function public._attempt_estimate(p public.participants) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when p.submitted_at is not null and e.instant_score <> 'off' then jsonb_build_object(
    'mode', e.instant_score,
    'status', p.estimate_status,
    'score', coalesce(sum(_q_score(q, a.value, g.score)), 0),
    'max', coalesce(sum(q.points), 0),
    'pending', count(q.id) filter (where q.kind in ('text', 'code') and g.score is null),
    'pendingPoints', coalesce(sum(q.points) filter (where q.kind in ('text', 'code') and g.score is null), 0)) end
  from exams e
  left join lateral _p_questions(p) q on true
  left join answers a on a.question_id = q.id and a.participant_id = p.id
  left join grades g on g.question_id = q.id and g.participant_id = p.id
  where e.id = p.exam_id
  group by e.instant_score
$$;

-- Ученик после сдачи (страница экзамена опрашивает, пока ИИ проверяет).
create or replace function public.attempt_estimate(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  return _attempt_estimate(_attempt(p_token));
end $$;

-- Учитель выбирает, что показывать ученику сразу после сдачи. Можно менять и во время экзамена.
create or replace function public.set_exam_instant(p_exam_id bigint, p_mode text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e exams := _own_exam(p_exam_id);
begin
  if p_mode is null or p_mode not in ('off', 'auto', 'ai') then raise exception 'invalid_request'; end if;
  update exams set instant_score = p_mode where id = e.id returning * into e;
  return _exam_json(e);
end $$;

-- Только для функции grade (service_role): одна оценка ИИ на сданную работу. Отмечает работу и отдаёт
-- вопросы, которые нужно оценить (открытые и код без оценки; формулы и таблицы, где автопроверка дала не всё).
-- null — оценивать не нужно (не сдана, режим не ai, уже оценивали). После лимита на экзамен — skipped.
create or replace function public.estimate_claim(p_token uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  p participants;
  e exams;
begin
  select * into p from participants where token = p_token for update;
  if not found then raise exception 'unauthorized'; end if;
  select * into e from exams where id = p.exam_id;
  if p.submitted_at is null or e.instant_score <> 'ai' or p.estimate_at is not null then return null; end if;
  if (select count(*) from participants where exam_id = e.id and estimate_at is not null) >= _estimate_limit() then
    update participants set estimate_at = now(), estimate_status = 'skipped' where id = p.id;
    return null;
  end if;
  update participants set estimate_at = now(), estimate_status = 'pending' where id = p.id;
  return jsonb_build_object('participantId', p.id, 'examId', e.id, 'teacherId', e.teacher_id, 'title', e.title,
    'questions', coalesce((
      select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
        'id', q.id, 'kind', q.kind, 'text', q.text, 'points', q.points, 'reference', q.reference, 'rubric', q.rubric,
        'lang', q.code_lang, 'spec', q.spec, 'value', a.value,
        'auto', case when q.kind in ('formula', 'table') then _auto_score(q, a.value) end)) order by q.position)
      from _p_questions(p) q
      left join answers a on a.question_id = q.id and a.participant_id = p.id
      left join grades g on g.question_id = q.id and g.participant_id = p.id
      where g.score is null and (q.kind in ('text', 'code')
        or (q.kind in ('formula', 'table') and coalesce(a.value, '') <> '' and _auto_score(q, a.value) < q.points))), '[]'::jsonb));
end $$;

-- Только для функции grade: сохраняет оценки ИИ сразу после сдачи (source 'ai', учитель их видит и может исправить).
-- Оценку, которая уже есть (учителя, тестов или ИИ), не трогает. p_status: done | failed.
create or replace function public.estimate_save(p_participant_id bigint, p_grades jsonb, p_status text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p participants;
begin
  select * into p from participants where id = p_participant_id;
  if not found then raise exception 'not_found'; end if;
  if p_status is null or p_status not in ('done', 'failed') then raise exception 'invalid_request'; end if;
  if jsonb_typeof(p_grades) = 'array' then
    insert into grades (participant_id, question_id, score, comment, source, criteria, updated_at)
    select p.id, q.id,
           trim_scale(greatest(0, least(q.points, coalesce(_criteria_sum(c.v), round((g->>'score')::numeric * 2) / 2)))),
           nullif(left(trim(coalesce(g->>'comment', '')), 5000), ''),
           'ai', c.v, now()
    from jsonb_array_elements(p_grades) g
    join _p_questions(p) q on q.id = (g->>'questionId')::bigint and q.kind in ('text', 'code', 'formula', 'table')
    cross join lateral (select _clean_criteria(q, g->'criteria') as v) c
    where jsonb_typeof(g->'score') = 'number'
    on conflict (participant_id, question_id) do nothing;
  end if;
  update participants set estimate_status = p_status where id = p.id returning * into p;
  return _attempt_estimate(p);
end $$;

revoke execute on function public._attempt_estimate(public.participants), public.estimate_claim(uuid),
  public.estimate_save(bigint, jsonb, text) from public, anon, authenticated;
do $do$ begin
  if exists (select from pg_roles where rolname = 'service_role') then
    grant execute on function public.estimate_claim(uuid), public.estimate_save(bigint, jsonb, text),
      public.attempt_estimate(uuid) to service_role;
  end if;
end $do$;

-- @problem-set:begin (создано tools/problem/build.py — не править вручную)
create or replace function public._problem_set() returns jsonb
language sql immutable set search_path = public as $pset$
  select $psetj$[{"key": "td1", "game": "td", "n": 1, "title": "Ровно хватает золота", "deps": "", "tests": [{"code": "p = Player(gold=50)\nprint(p.can_afford(30))", "output": "True", "visible": true}, {"code": "p = Player(gold=30)\nprint(p.can_afford(30))", "output": "True", "visible": true}, {"code": "p = Player(gold=20)\nprint(p.can_afford(30))", "output": "False", "visible": true}], "reference": "{\"py\": \"def can_afford(self, cost):\\n    return self.gold >= cost\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.gold\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"cost\"}}}}}}}}}}}]}}}"}, {"key": "td2", "game": "td", "n": 2, "title": "Здоровье в минус", "deps": "", "tests": [{"code": "e = Enemy(0, 0, hp=30)\ne.take_damage(10)\nprint(e.hp)", "output": "20", "visible": true}, {"code": "e = Enemy(0, 0, hp=30)\ne.take_damage(40)\nprint(e.hp)", "output": "0", "visible": true}, {"code": "e = Enemy(0, 0, hp=30)\ne.take_damage(10)\ne.take_damage(5)\nprint(e.hp)", "output": "15", "visible": true}, {"code": "e = Enemy(0, 0, hp=30)\ne.take_damage(25)\ne.take_damage(25)\nprint(e.hp)", "output": "0", "visible": true}], "reference": "{\"py\": \"def take_damage(self, amount):\\n    self.hp = self.hp - amount\\n    if self.hp < 0:\\n        self.hp = 0\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.hp\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.hp\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"amount\"}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"LT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.hp\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.hp\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}}}}}}}}}}]}}}"}, {"key": "td3", "game": "td", "n": 3, "title": "Награда за врага", "deps": "", "tests": [{"code": "p = Player(gold=100)\np.earn(Enemy(0, 0, reward=5))\nprint(p.gold, p.kills)", "output": "105 1", "visible": true}, {"code": "p = Player(gold=100)\np.earn(Enemy(0, 0, reward=25))\nprint(p.gold, p.kills)", "output": "125 1", "visible": true}, {"code": "p = Player(gold=100)\np.earn(Enemy(0, 0, reward=5))\np.earn(Enemy(0, 0, reward=25))\nprint(p.gold, p.kills)", "output": "130 2", "visible": true}], "reference": "{\"py\": \"def earn(self, enemy):\\n    self.gold = self.gold + enemy.reward\\n    self.kills = self.kills + 1\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.gold\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"ADD\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.gold\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemy.reward\"}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.kills\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}}}}}}}]}}}"}, {"key": "td4", "game": "td", "n": 4, "title": "Радиус башни", "deps": "", "tests": [{"code": "t = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(50, 0)))", "output": "True", "visible": true}, {"code": "t = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(90, 0)))", "output": "True", "visible": true}, {"code": "t = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(0, 200)))", "output": "False", "visible": true}, {"code": "t = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(60, 80)))", "output": "False", "visible": true}, {"code": "t = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(-60, -60)))", "output": "True", "visible": true}], "reference": "{\"py\": \"def in_range(self, enemy):\\n    return (enemy.x - self.x) ** 2 + (enemy.y - self.y) ** 2 <= self.radius ** 2\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"LTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"ADD\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"POWER\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemy.x\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.x\"}}}}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 2}}}}}}, \"B\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"POWER\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemy.y\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.y\"}}}}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 2}}}}}}}}}, \"B\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"POWER\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.radius\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 2}}}}}}}}}}}}}}]}}}"}, {"key": "td5", "game": "td", "n": 5, "title": "Покупка в долг", "deps": "Player.can_afford = lambda self, cost: not (self.gold < cost)\n", "tests": [{"code": "p = Player(gold=100)\nprint(p.buy(Tower(0, 0, cost=30)), p.gold)", "output": "True 70", "visible": true}, {"code": "p = Player(gold=20)\nprint(p.buy(Tower(0, 0, cost=30)), p.gold)", "output": "False 20", "visible": true}, {"code": "p = Player(gold=30)\nprint(p.buy(Tower(0, 0, cost=30)), p.gold)", "output": "True 0", "visible": true}, {"code": "p = Player(gold=50)\na = p.buy(Tower(0, 0, cost=30))\nb = p.buy(Tower(0, 0, cost=30))\nprint(a, b, p.gold)", "output": "True False 20", "visible": true}], "reference": "{\"py\": \"def buy(self, tower):\\n    if self.can_afford(tower.cost):\\n        self.gold = self.gold - tower.cost\\n        return True\\n    return False\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"pm_call1\", \"fields\": {\"M\": \"can_afford\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self\"}}}, \"ARG0\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"tower.cost\"}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.gold\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.gold\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"tower.cost\"}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_boolean\", \"fields\": {\"BOOL\": \"TRUE\"}}}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_boolean\", \"fields\": {\"BOOL\": \"FALSE\"}}}}}}}}}}]}}}"}, {"key": "td6", "game": "td", "n": 6, "title": "Выбор цели", "deps": "Tower.in_range = lambda self, e: (e.x - self.x) ** 2 + (e.y - self.y) ** 2 <= self.radius * self.radius\n", "tests": [{"code": "t = Tower(300, 100)\nr = t.choose_target([])\nprint(r.x if r else None)", "output": "None", "visible": true}, {"code": "t = Tower(300, 100)\nr = t.choose_target([Enemy(0, 100)])\nprint(r.x if r else None)", "output": "None", "visible": true}, {"code": "t = Tower(300, 100)\nr = t.choose_target([Enemy(250, 100), Enemy(320, 100)])\nprint(r.x if r else None)", "output": "320", "visible": true}, {"code": "t = Tower(300, 100)\nr = t.choose_target([Enemy(600, 100), Enemy(250, 100), Enemy(380, 100)])\nprint(r.x if r else None)", "output": "380", "visible": true}], "reference": "{\"py\": \"def choose_target(self, enemies):\\n    best = None\\n    for e in enemies:\\n        if self.in_range(e) and (best is None or e.x > best.x):\\n            best = e\\n    return best\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"variables_set\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_null\"}}}, \"next\": {\"block\": {\"type\": \"controls_forEach\", \"fields\": {\"VAR\": {\"id\": \"v_e\"}}, \"inputs\": {\"LIST\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemies\"}}}, \"DO\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_operation\", \"fields\": {\"OP\": \"AND\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_call1\", \"fields\": {\"M\": \"in_range\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self\"}}}, \"ARG0\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_e\"}}}}}}}, \"B\": {\"block\": {\"type\": \"logic_operation\", \"fields\": {\"OP\": \"OR\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"EQ\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}}}, \"B\": {\"block\": {\"type\": \"logic_null\"}}}}}, \"B\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_attr\", \"fields\": {\"A\": \"x\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_e\"}}}}}}}, \"B\": {\"block\": {\"type\": \"pm_attr\", \"fields\": {\"A\": \"x\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}}}}}}}}}}}}}}}, \"DO0\": {\"block\": {\"type\": \"variables_set\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_e\"}}}}}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}}}}}}}}}}}}]}, \"variables\": [{\"name\": \"best\", \"id\": \"v_best\"}, {\"name\": \"e\", \"id\": \"v_e\"}]}}"}, {"key": "td7", "game": "td", "n": 7, "title": "Ледяная башня", "deps": "def _td_take(self, amount):\n    self.hp = max(0, self.hp - amount)\nEnemy.take_damage = _td_take\n", "tests": [{"code": "e = Enemy(0, 0, hp=30, speed=40)\nIceTower(0, 0).hit(e)\nprint(e.hp, e.speed)", "output": "24 20.0", "visible": true}, {"code": "e = Enemy(0, 0, hp=30, speed=40)\nt = IceTower(0, 0)\nt.hit(e)\nt.hit(e)\nt.hit(e)\nprint(e.hp, e.speed)", "output": "12 10.0", "visible": true}, {"code": "e = Enemy(0, 0, hp=30, speed=8)\nIceTower(0, 0).hit(e)\nprint(e.hp, e.speed)", "output": "24 8", "visible": true}, {"code": "e = Enemy(0, 0, hp=30, speed=40)\nTower(0, 0).hit(e)\nprint(e.hp, e.speed)", "output": "20 40", "visible": true}], "reference": "{\"py\": \"def hit(self, enemy):\\n    enemy.take_damage(self.damage)\\n    if enemy.speed > 10:\\n        enemy.speed = enemy.speed / 2\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_do1\", \"fields\": {\"M\": \"take_damage\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemy\"}}}, \"ARG0\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.damage\"}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemy.speed\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 10}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"enemy.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"DIVIDE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"enemy.speed\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 2}}}}}}}}}}}}}}}}]}}}"}, {"key": "rc1", "game": "rc", "n": 1, "title": "Едет без бензина", "deps": "", "tests": [{"code": "c = Car(\"a\", fuel=50)\nprint(c.has_fuel())", "output": "True", "visible": true}, {"code": "c = Car(\"a\", fuel=0)\nprint(c.has_fuel())", "output": "False", "visible": true}, {"code": "c = Car(\"a\", fuel=0.5)\nprint(c.has_fuel())", "output": "True", "visible": true}], "reference": "{\"py\": \"def has_fuel(self):\\n    return self.fuel > 0\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.fuel\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}}}}}}}}]}}}"}, {"key": "rc2", "game": "rc", "n": 2, "title": "Быстрее максимума", "deps": "", "tests": [{"code": "c = Car(\"a\", power=20, max_speed=200)\nc.accelerate()\nprint(c.speed)", "output": "20", "visible": true}, {"code": "c = Car(\"a\", power=20, max_speed=200)\nfor i in range(10):\n    c.accelerate()\nprint(c.speed)", "output": "200", "visible": true}, {"code": "c = Car(\"a\", power=20, max_speed=200)\nfor i in range(15):\n    c.accelerate()\nprint(c.speed)", "output": "200", "visible": true}, {"code": "c = Car(\"a\", power=20, max_speed=200)\nc.speed = 190\nc.accelerate()\nprint(c.speed)", "output": "200", "visible": true}], "reference": "{\"py\": \"def accelerate(self):\\n    self.speed = self.speed + self.power\\n    if self.speed > self.max_speed:\\n        self.speed = self.max_speed\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"ADD\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.speed\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.power\"}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.speed\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.max_speed\"}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.max_speed\"}}}}}}}}}}}}}]}}}"}, {"key": "rc3", "game": "rc", "n": 3, "title": "Тормоз назад", "deps": "", "tests": [{"code": "c = Car(\"a\")\nc.speed = 100\nc.brake()\nprint(c.speed)", "output": "70", "visible": true}, {"code": "c = Car(\"a\")\nc.speed = 20\nc.brake()\nprint(c.speed)", "output": "0", "visible": true}, {"code": "c = Car(\"a\")\nc.brake()\nprint(c.speed)", "output": "0", "visible": true}], "reference": "{\"py\": \"def brake(self):\\n    self.speed = self.speed - 30\\n    if self.speed < 0:\\n        self.speed = 0\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.speed\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 30}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"LT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.speed\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}}}}}}}}}}]}}}"}, {"key": "rc4", "game": "rc", "n": 4, "title": "Круги не считаются", "deps": "", "tests": [{"code": "c = Car(\"a\")\nc.speed = 100\nc.move(Track(1000), 1)\nprint(c.distance, c.lap)", "output": "100 0", "visible": true}, {"code": "c = Car(\"a\")\nc.distance = 950\nc.speed = 100\nc.move(Track(1000), 1)\nprint(c.distance, c.lap)", "output": "50 1", "visible": true}, {"code": "c = Car(\"a\")\nc.distance = 900\nc.speed = 100\nc.move(Track(1000), 1)\nprint(c.distance, c.lap)", "output": "0 1", "visible": true}, {"code": "c = Car(\"a\")\nc.speed = 100\nc.move(Track(1000), 0.5)\nprint(c.distance, c.lap)", "output": "50.0 0", "visible": true}], "reference": "{\"py\": \"def move(self, track, dt):\\n    self.distance = self.distance + self.speed * dt\\n    if self.distance >= track.length:\\n        self.distance = self.distance - track.length\\n        self.lap = self.lap + 1\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.distance\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"ADD\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.distance\"}}}, \"B\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MULTIPLY\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.speed\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"dt\"}}}}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.distance\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"track.length\"}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.distance\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.distance\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"track.length\"}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.lap\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}}}}}}}}}}}}]}}}"}, {"key": "rc5", "game": "rc", "n": 5, "title": "Лишний круг", "deps": "", "tests": [{"code": "c = Car(\"a\")\nc.lap = 3\nprint(c.finished(Track(1000, 3)))", "output": "True", "visible": true}, {"code": "c = Car(\"a\")\nc.lap = 2\nprint(c.finished(Track(1000, 3)))", "output": "False", "visible": true}, {"code": "c = Car(\"a\")\nc.lap = 1\nprint(c.finished(Track(500, 1)))", "output": "True", "visible": true}], "reference": "{\"py\": \"def finished(self, track):\\n    return self.lap >= track.laps\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.lap\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"track.laps\"}}}}}}}}}}}]}}}"}, {"key": "rc6", "game": "rc", "n": 6, "title": "Кто лидирует?", "deps": "", "tests": [{"code": "a = Car(\"a\")\na.distance = 100\nb = Car(\"b\")\nb.distance = 300\nr = Race(Track(1000), [a, b]).leader()\nprint(r.name if r else None)", "output": "b", "visible": true}, {"code": "a = Car(\"a\")\na.lap = 1\nb = Car(\"b\")\nb.distance = 900\nr = Race(Track(1000), [b, a]).leader()\nprint(r.name if r else None)", "output": "a", "visible": true}, {"code": "r = Race(Track(1000), []).leader()\nprint(r.name if r else None)", "output": "None", "visible": true}, {"code": "a = Car(\"a\")\nb = Car(\"b\")\nb.lap = 2\nc = Car(\"c\")\nc.lap = 1\nc.distance = 999\nr = Race(Track(1000), [a, b, c]).leader()\nprint(r.name if r else None)", "output": "b", "visible": true}], "reference": "{\"py\": \"def leader(self):\\n    best = None\\n    for car in self.cars:\\n        if best is None or car.progress(self.track) > best.progress(self.track):\\n            best = car\\n    return best\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"variables_set\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_null\"}}}, \"next\": {\"block\": {\"type\": \"controls_forEach\", \"fields\": {\"VAR\": {\"id\": \"v_car\"}}, \"inputs\": {\"LIST\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.cars\"}}}, \"DO\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_operation\", \"fields\": {\"OP\": \"OR\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"EQ\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}}}, \"B\": {\"block\": {\"type\": \"logic_null\"}}}}}, \"B\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_call1\", \"fields\": {\"M\": \"progress\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_car\"}}}}, \"ARG0\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.track\"}}}}}}, \"B\": {\"block\": {\"type\": \"pm_call1\", \"fields\": {\"M\": \"progress\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}}}, \"ARG0\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.track\"}}}}}}}}}}}}, \"DO0\": {\"block\": {\"type\": \"variables_set\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_car\"}}}}}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_best\"}}}}}}}}}}}}}]}, \"variables\": [{\"name\": \"best\", \"id\": \"v_best\"}, {\"name\": \"car\", \"id\": \"v_car\"}]}}"}, {"key": "rc7", "game": "rc", "n": 7, "title": "Турбо не работает", "deps": "", "tests": [{"code": "c = TurboCar(\"t\")\nc.accelerate()\nprint(c.speed, c.turbo)", "output": "50 2", "visible": true}, {"code": "c = TurboCar(\"t\")\nfor i in range(4):\n    c.accelerate()\nprint(c.speed, c.turbo)", "output": "175 0", "visible": true}, {"code": "c = TurboCar(\"t\")\nfor i in range(12):\n    c.accelerate()\nprint(c.speed, c.turbo)", "output": "240 0", "visible": true}, {"code": "c = TurboCar(\"t\")\nc.turbo = 0\nc.accelerate()\nprint(c.speed, c.turbo)", "output": "25 0", "visible": true}], "reference": "{\"py\": \"def accelerate(self):\\n    if self.turbo > 0:\\n        self.speed = self.speed + self.power * 2\\n        self.turbo = self.turbo - 1\\n    else:\\n        self.speed = self.speed + self.power\\n    if self.speed > self.max_speed:\\n        self.speed = self.max_speed\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"controls_if\", \"extraState\": {\"hasElse\": true}, \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.turbo\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MULTIPLY\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.power\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 2}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.turbo\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.turbo\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}}}}}}}}, \"ELSE\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.power\"}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.speed\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.max_speed\"}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.speed\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.max_speed\"}}}}}}}}}}}}}]}}}"}, {"key": "fm1", "game": "fm", "n": 1, "title": "Урожай на день позже", "deps": "", "tests": [{"code": "p = Plant(grow_time=3)\np.age = 3\nprint(p.is_ready())", "output": "True", "visible": true}, {"code": "p = Plant(grow_time=3)\np.age = 2\nprint(p.is_ready())", "output": "False", "visible": true}, {"code": "p = Plant(grow_time=3)\np.age = 5\nprint(p.is_ready())", "output": "True", "visible": true}], "reference": "{\"py\": \"def is_ready(self):\\n    return self.age >= self.grow_time\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.age\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.grow_time\"}}}}}}}}}}}]}}}"}, {"key": "fm2", "game": "fm", "n": 2, "title": "Перелив воды", "deps": "", "tests": [{"code": "p = Plant()\np.water_it(30)\nprint(p.water)", "output": "30", "visible": true}, {"code": "p = Plant()\np.water = 90\np.water_it(30)\nprint(p.water)", "output": "100", "visible": true}, {"code": "p = Plant()\np.water_it(40)\np.water_it(40)\np.water_it(40)\nprint(p.water)", "output": "100", "visible": true}], "reference": "{\"py\": \"def water_it(self, amount):\\n    self.water = self.water + amount\\n    if self.water > 100:\\n        self.water = 100\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.water\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"ADD\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.water\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"amount\"}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GT\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.water\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 100}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.water\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 100}}}}}}}}}}}}}]}}}"}, {"key": "fm3", "game": "fm", "n": 3, "title": "Растёт без воды", "deps": "", "tests": [{"code": "p = Plant()\np.water = 30\np.grow()\nprint(p.age, p.water)", "output": "1 20", "visible": true}, {"code": "p = Plant()\np.grow()\nprint(p.age, p.water)", "output": "0 0", "visible": true}, {"code": "p = Plant()\np.water = 25\np.grow()\np.grow()\np.grow()\nprint(p.age, p.water)", "output": "2 5", "visible": true}], "reference": "{\"py\": \"def grow(self):\\n    if self.water >= 10:\\n        self.age = self.age + 1\\n        self.water = self.water - 10\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.water\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 10}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.age\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}, \"next\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.water\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.water\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 10}}}}}}}}}}}}}}}}]}}}"}, {"key": "fm4", "game": "fm", "n": 4, "title": "Продаём зелёное", "deps": "Plant.is_ready = lambda self: not (self.age < self.grow_time)\n", "tests": [{"code": "f = Farm(30)\np = Plant()\np.age = 3\nf.plants.append(p)\nprint(f.sell(p), f.coins, len(f.plants))", "output": "True 40 0", "visible": true}, {"code": "f = Farm(30)\np = Plant()\nf.plants.append(p)\nprint(f.sell(p), f.coins, len(f.plants))", "output": "False 30 1", "visible": true}, {"code": "f = Farm(30)\nt = Tree()\nt.fruits = 2\nf.plants.append(t)\nprint(f.sell(t), f.coins, len(f.plants))", "output": "True 42 0", "visible": true}], "reference": "{\"py\": \"def sell(self, plant):\\n    if plant.is_ready():\\n        self.coins = self.coins + plant.value()\\n        self.plants.remove(plant)\\n        return True\\n    return False\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"pm_call0\", \"fields\": {\"M\": \"is_ready\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"plant\"}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.coins\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"pm_call0\", \"fields\": {\"M\": \"value\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"plant\"}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_do1\", \"fields\": {\"M\": \"remove\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.plants\"}}}, \"ARG0\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"plant\"}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_boolean\", \"fields\": {\"BOOL\": \"TRUE\"}}}}}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"logic_boolean\", \"fields\": {\"BOOL\": \"FALSE\"}}}}}}}}}}]}}}"}, {"key": "fm5", "game": "fm", "n": 5, "title": "Растёт только одна грядка", "deps": "def _fm_grow(self):\n    if self.water >= 10:\n        self.age = self.age + 1\n        self.water = self.water - 10\nPlant.grow = _fm_grow\n", "tests": [{"code": "f = Farm()\nf.next_day()\nprint(f.day)", "output": "2", "visible": true}, {"code": "f = Farm()\nfor i in range(2):\n    p = Plant()\n    p.water = 30\n    f.plants.append(p)\nf.next_day()\nprint(f.day, [p.age for p in f.plants])", "output": "2 [1, 1]", "visible": true}, {"code": "f = Farm()\nfor w in [50, 0, 15]:\n    p = Plant()\n    p.water = w\n    f.plants.append(p)\nf.next_day()\nf.next_day()\nprint(f.day, [p.age for p in f.plants])", "output": "3 [2, 0, 1]", "visible": true}], "reference": "{\"py\": \"def next_day(self):\\n    self.day = self.day + 1\\n    for p in self.plants:\\n        p.grow()\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.day\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}, \"next\": {\"block\": {\"type\": \"controls_forEach\", \"fields\": {\"VAR\": {\"id\": \"v_p\"}}, \"inputs\": {\"LIST\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.plants\"}}}, \"DO\": {\"block\": {\"type\": \"pm_do0\", \"fields\": {\"M\": \"grow\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_p\"}}}}}}}}}}}}}}]}, \"variables\": [{\"name\": \"p\", \"id\": \"v_p\"}]}}"}, {"key": "fm6", "game": "fm", "n": 6, "title": "Неверный счётчик Ready", "deps": "Plant.is_ready = lambda self: not (self.age < self.grow_time)\n", "tests": [{"code": "f = Farm()\nprint(f.ready_count())", "output": "0", "visible": true}, {"code": "f = Farm()\nfor a in [0, 3, 1]:\n    p = Plant()\n    p.age = a\n    f.plants.append(p)\nprint(f.ready_count())", "output": "1", "visible": true}, {"code": "f = Farm()\np = Plant()\np.age = 4\nt = Tree()\nt.fruits = 1\nf.plants = [p, t]\nprint(f.ready_count())", "output": "2", "visible": true}], "reference": "{\"py\": \"def ready_count(self):\\n    n = 0\\n    for p in self.plants:\\n        if p.is_ready():\\n            n = n + 1\\n    return n\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"variables_set\", \"fields\": {\"VAR\": {\"id\": \"v_n\"}}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 0}}}}, \"next\": {\"block\": {\"type\": \"controls_forEach\", \"fields\": {\"VAR\": {\"id\": \"v_p\"}}, \"inputs\": {\"LIST\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.plants\"}}}, \"DO\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"pm_call0\", \"fields\": {\"M\": \"is_ready\"}, \"inputs\": {\"OBJ\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_p\"}}}}}}}, \"DO0\": {\"block\": {\"type\": \"variables_set\", \"fields\": {\"VAR\": {\"id\": \"v_n\"}}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"ADD\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_n\"}}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}}}}}}}}}}, \"next\": {\"block\": {\"type\": \"pm_return\", \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"variables_get\", \"fields\": {\"VAR\": {\"id\": \"v_n\"}}}}}}}}}}}}}]}, \"variables\": [{\"name\": \"n\", \"id\": \"v_n\"}, {\"name\": \"p\", \"id\": \"v_p\"}]}}"}, {"key": "fm7", "game": "fm", "n": 7, "title": "Яблоня без яблок", "deps": "def _fm_grow(self):\n    if self.water >= 10:\n        self.age = self.age + 1\n        self.water = self.water - 10\nPlant.grow = _fm_grow\n", "tests": [{"code": "t = Tree()\nt.water = 50\nt.grow()\nprint(t.age, t.water, t.fruits)", "output": "1 30 0", "visible": true}, {"code": "t = Tree()\nt.water = 10\nt.grow()\nprint(t.age, t.water, t.fruits)", "output": "0 10 0", "visible": true}, {"code": "t = Tree()\nt.water = 100\nfor i in range(5):\n    t.grow()\nprint(t.age, t.water, t.fruits)", "output": "5 0 2", "visible": true}, {"code": "p = Plant()\np.water = 30\np.grow()\nprint(p.age, p.water)", "output": "1 20", "visible": true}], "reference": "{\"py\": \"def grow(self):\\n    if self.water >= 20:\\n        self.age = self.age + 1\\n        self.water = self.water - 20\\n        if self.age >= self.grow_time:\\n            self.fruits = self.fruits + 1\\n\", \"blocks\": {\"blocks\": {\"languageVersion\": 0, \"blocks\": [{\"type\": \"pm_method\", \"x\": 20, \"y\": 20, \"deletable\": false, \"inputs\": {\"BODY\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.water\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 20}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.age\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}, \"next\": {\"block\": {\"type\": \"pm_set\", \"fields\": {\"V\": \"self.water\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_arithmetic\", \"fields\": {\"OP\": \"MINUS\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.water\"}}}, \"B\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 20}}}}}}}, \"next\": {\"block\": {\"type\": \"controls_if\", \"inputs\": {\"IF0\": {\"block\": {\"type\": \"logic_compare\", \"fields\": {\"OP\": \"GTE\"}, \"inputs\": {\"A\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.age\"}}}, \"B\": {\"block\": {\"type\": \"pm_get\", \"fields\": {\"V\": \"self.grow_time\"}}}}}}, \"DO0\": {\"block\": {\"type\": \"pm_change\", \"fields\": {\"V\": \"self.fruits\"}, \"inputs\": {\"VALUE\": {\"block\": {\"type\": \"math_number\", \"fields\": {\"NUM\": 1}}}}}}}}}}}}}}}}}}]}}}"}]$psetj$::jsonb
$pset$;
revoke execute on function public._problem_set() from public, anon, authenticated;
-- @problem-set:end
