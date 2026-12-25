-- Тесты схемы: запускаются от лица anon (студент) и authenticated (учитель),
-- как это делает Supabase. Любая ошибка останавливает прогон.
\set ON_ERROR_STOP on

create or replace function pg_temp.expect_error(p_sql text, p_message text) returns void language plpgsql as $$
begin
  execute p_sql;
  raise exception 'ожидалась ошибка %, но её не было: %', p_message, p_sql;
exception when others then
  if sqlerrm <> p_message then raise exception 'ожидалась ошибка %, получено: %', p_message, sqlerrm; end if;
end $$;

create or replace function pg_temp.check(p_ok boolean, p_what text) returns void language plpgsql as $$
begin
  if not coalesce(p_ok, false) then raise exception 'проверка не прошла: %', p_what; end if;
end $$;

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'a@school.kz'),
  ('22222222-2222-2222-2222-222222222222', 'b@school.kz');

-- ---------- учитель A создаёт быстрый тест ----------
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';

select pg_temp.expect_error($$ select create_exam('', 'quiz') $$, 'title_required');
select pg_temp.expect_error($$ select create_exam('X', 'essay') $$, 'invalid_type');
select (create_exam('Алгебра', 'quiz')->>'id')::bigint as exam_id \gset

select pg_temp.expect_error(format('select publish_exam(%s)', :exam_id), 'no_questions');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Алгебра', '[{"text":"2+2","options":["3","4"]}]') $$, :exam_id), 'quiz_needs_correct');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Алгебра', '[{"text":"2+2","options":["3",""],"correctIndex":0}]') $$, :exam_id), 'quiz_needs_options');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Алгебра', '[{"text":"2+2","options":["3","4"],"correctIndex":2}]') $$, :exam_id), 'quiz_needs_correct');

select pg_temp.check(jsonb_array_length(save_exam(:exam_id, 'Алгебра 7 класс',
  '[{"text":"2+2","options":["3","4"],"correctIndex":1},{"text":"3*3","options":["9","6"],"correctIndex":0}]')->'questions') = 2,
  'сохранено 2 вопроса');

select publish_exam(:exam_id)->>'code' as code \gset
select pg_temp.check(:'code' ~ '^[A-HJ-NP-Z2-9]{6}$', 'код из 6 символов');
select pg_temp.expect_error(format($$ select save_exam(%s, 'X', '[]') $$, :exam_id), 'exam_locked');

-- прямой доступ к таблицам закрыт
select pg_temp.check((select count(*) from exams) = 0, 'учитель не читает таблицы напрямую');

-- ---------- учитель B не видит чужой экзамен ----------
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format('select exam_monitor(%s, 0)', :exam_id), 'not_found');
select pg_temp.check(list_exams() = '[]'::jsonb, 'у B нет экзаменов');

-- ---------- студент (anon) ----------
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select list_exams() $$, 'unauthorized');
select pg_temp.expect_error($$ select exam_by_code('NOPE00') $$, 'exam_not_found');
select pg_temp.check(exam_by_code(lower(:'code'))->>'title' = 'Алгебра 7 класс', 'код без учёта регистра');
select pg_temp.check((select count(*) from questions) = 0, 'студент не читает вопросы с ответами');

select join_exam(:'code', '  Ерлан  ') as token \gset
select pg_temp.check(not (get_attempt(:'token')->'questions'->0 ? 'correctIndex'), 'верные ответы скрыты от студента');
select (get_attempt(:'token')->'questions'->0->>'id') as q1, (get_attempt(:'token')->'questions'->1->>'id') as q2 \gset

select log_event(:'token', 'return', '{"awayMs":5}');            -- возвращение без ухода не пишется
select log_event(:'token', 'leave', '{"reason":"hidden"}');
select log_event(:'token', 'leave', '{"reason":"close"}');        -- повторный уход не пишется
select log_event(:'token', 'return', '{"awayMs":12000}');
select log_event(:'token', 'paste', jsonb_build_object('text', repeat('x', 500), 'questionId', :q2::bigint));
select log_event(:'token', 'paste', '{"text":"short"}');
select pg_temp.expect_error(format($$ select log_event(%L, 'hack', '{}') $$, :'token'), 'invalid_event');
select save_answers(:'token', jsonb_build_object(:'q1', '1'));
select submit_attempt(:'token', jsonb_build_object(:'q2', '1'));
select pg_temp.expect_error(format($$ select save_answers(%L, '{}') $$, :'token'), 'already_submitted');
select pg_temp.expect_error($$ select get_attempt('00000000-0000-0000-0000-000000000000') $$, 'unauthorized');

-- ---------- учитель A смотрит мониторинг ----------
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select exam_monitor(:exam_id, 0) as mon \gset
select pg_temp.check((:'mon'::jsonb)->'participants'->0->>'name' = 'Ерлан', 'имя обрезано');
select pg_temp.check((:'mon'::jsonb)->'participants'->0->>'status' = 'submitted', 'статус сдал');
select pg_temp.check(((:'mon'::jsonb)->'participants'->0->>'leaveCount')::int = 1, 'один уход');
select pg_temp.check(((:'mon'::jsonb)->'participants'->0->>'awayMs')::int = 12000, 'время вне вкладки');
select pg_temp.check(((:'mon'::jsonb)->'participants'->0->>'largePasteCount')::int = 1, 'одна большая вставка');
select pg_temp.check(((:'mon'::jsonb)->'participants'->0->>'answeredCount')::int = 2, 'два ответа');
select pg_temp.check((:'mon'::jsonb)->'participants'->0->'score' = '{"correct":1,"total":2}', 'баллы 1 из 2');
select pg_temp.check((select jsonb_agg(e->>'type') from jsonb_array_elements((:'mon'::jsonb)->'events') e)
  = '["join","leave","return","paste","paste","submit"]', 'лента событий');
select pg_temp.check(length((:'mon'::jsonb)->'events'->3->'detail'->>'snippet') = 500, 'текст вставки сохранён');
select pg_temp.check(jsonb_array_length(exam_monitor(:exam_id, ((:'mon'::jsonb)->'events'->5->>'id')::bigint)->'events') = 0,
  'опрос возвращает только новые события');

-- ---------- закрытый экзамен ----------
select close_exam(:exam_id);
set role anon;
select pg_temp.expect_error(format($$ select join_exam(%L, 'S') $$, :'code'), 'exam_not_open');

-- ---------- результаты теста: баллы вопросов ----------
select exam_results(:exam_id) as res \gset
select pg_temp.check((:'res'::jsonb)->>'maxScore' = '2', 'максимум 2 балла');
select pg_temp.check((:'res'::jsonb)->'participants'->0->>'total' = '1', 'итог теста 1');
select pg_temp.check((:'res'::jsonb)->'participants'->0->'answers'->:'q2'->>'score' = '0', 'неверный ответ 0 баллов');

-- ---------- текстовый экзамен: эталон, баллы, ручная оценка ----------
select (create_exam('Химия', 'text')->>'id')::bigint as chem_id \gset
select pg_temp.expect_error(format($$ select save_exam(%s, 'Химия', '[{"text":"Что такое моль?","points":0}]') $$, :chem_id), 'invalid_points');
select save_exam(:chem_id, 'Химия', '[{"text":"Что такое моль?","points":5,"reference":"Количество вещества, 6,02·10^23 частиц"},{"text":"Формула воды?"}]') as chem \gset
select pg_temp.check((:'chem'::jsonb)->'questions'->0->>'reference' like 'Количество%', 'эталон сохранён');
select pg_temp.check((:'chem'::jsonb)->'questions'->1->>'points' = '1', 'баллы по умолчанию 1');
select (:'chem'::jsonb)->'questions'->0->>'id' as cq1, (:'chem'::jsonb)->'questions'->1->>'id' as cq2 \gset
select publish_exam(:chem_id)->>'code' as chem_code \gset

reset request.jwt.claim.sub;
set role anon;
select join_exam(:'chem_code', 'Дана') as ctoken \gset
select pg_temp.check(not (get_attempt(:'ctoken')->'questions'->0 ? 'reference'), 'эталон скрыт от студента');
select submit_attempt(:'ctoken', jsonb_build_object(:'cq1', 'Это единица количества вещества', :'cq2', 'H2O'));
select pg_temp.expect_error(format('select set_grade(1, %s, 1)', :cq1), 'unauthorized');

set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (exam_results(:chem_id)->'participants'->0->>'id')::bigint as cp \gset
select pg_temp.check(exam_results(:chem_id)->'participants'->0->'total' = 'null', 'без оценок итога нет');
select pg_temp.expect_error(format('select set_grade(%s, %s, 6)', :cp, :cq1), 'invalid_score');
select pg_temp.expect_error(format('select set_grade(%s, %s, 1)', (exam_results(:exam_id)->'participants'->0->>'id'), :q1), 'not_gradable');
select set_grade(:cp, :cq1, 4, 'Нет числа Авогадро');
select set_grade(:cp, :cq2, 1);
select exam_results(:chem_id) as cres \gset
select pg_temp.check((:'cres'::jsonb)->'participants'->0->>'total' = '5', 'итог 5');
select pg_temp.check((:'cres'::jsonb)->'participants'->0->>'gradedCount' = '2', 'оценены оба ответа');
select pg_temp.check((:'cres'::jsonb)->'participants'->0->'answers'->:'cq1'->>'comment' = 'Нет числа Авогадро', 'комментарий');
select pg_temp.check((:'cres'::jsonb)->'participants'->0->'answers'->:'cq1'->>'source' = 'teacher', 'источник оценки');

-- оценки ИИ: не трогают оценки учителя, округляются до 0,5 и не выходят за максимум
select set_grade(:cp, :cq2, 0);
select pg_temp.check(save_ai_grades(:chem_id, jsonb_build_array(
  jsonb_build_object('participantId', :cp, 'questionId', :cq1::bigint, 'score', 9, 'comment', 'ИИ'),
  jsonb_build_object('participantId', :cp, 'questionId', :cq2::bigint, 'score', 1, 'comment', 'ИИ'))) = 0,
  'ИИ не перезаписывает учителя');
delete from grades;  -- от имени authenticated таблица недоступна
reset role;
delete from grades;
set role authenticated;
select pg_temp.check(save_ai_grades(:chem_id, jsonb_build_array(
  jsonb_build_object('participantId', :cp, 'questionId', :cq1::bigint, 'score', 9, 'comment', 'Хорошо'),
  jsonb_build_object('participantId', :cp, 'questionId', :cq2::bigint, 'score', 0.3))) = 2, 'ИИ поставил 2 оценки');
select exam_results(:chem_id) as ai \gset
select pg_temp.check((:'ai'::jsonb)->'participants'->0->'answers'->:'cq1'->>'score' = '5', 'балл ограничен максимумом');
select pg_temp.check((:'ai'::jsonb)->'participants'->0->'answers'->:'cq2'->>'score' = '0.5', 'балл округлён до 0,5');
select pg_temp.check((:'ai'::jsonb)->'participants'->0->'answers'->:'cq1'->>'source' = 'ai', 'источник ИИ');
select set_grade(:cp, :cq1, 3, 'Учитель исправил');
select pg_temp.check(exam_results(:chem_id)->'participants'->0->'answers'->:'cq1'->>'source' = 'teacher', 'учитель исправил оценку ИИ');
select pg_temp.expect_error(format($$ select save_ai_grades(%s, '[]') $$, :exam_id), 'not_gradable');

set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format($$ select save_ai_grades(%s, '[]') $$, :chem_id), 'not_found');
select pg_temp.expect_error(format('select set_grade(%s, %s, 1)', :cp, :cq1), 'not_found');
select pg_temp.expect_error(format('select exam_results(%s)', :chem_id), 'not_found');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';

-- ---------- примерная оценка ученику сразу после сдачи ----------
select (create_exam('Смешанный', 'mixed')->>'id')::bigint as est_id \gset
select pg_temp.check((get_exam(:est_id)->>'instantScore') = 'ai', 'по умолчанию примерная оценка с ИИ');
select save_exam(:est_id, 'Смешанный', '[{"kind":"choice","text":"2+2?","options":["3","4"],"correctIndex":1,"points":2},{"kind":"text","text":"Объясни","points":3,"reference":"Потому что"},{"kind":"text","text":"Ещё","points":1}]') as est \gset
select (:'est'::jsonb)->'questions'->0->>'id' as eq1, (:'est'::jsonb)->'questions'->1->>'id' as eq2, (:'est'::jsonb)->'questions'->2->>'id' as eq3 \gset
select pg_temp.expect_error(format($$ select set_exam_instant(%s, 'show') $$, :est_id), 'invalid_request');
select publish_exam(:est_id)->>'code' as est_code \gset
reset request.jwt.claim.sub;
set role anon;
select join_exam(:'est_code', 'Ерлан') as etoken \gset
select pg_temp.check(get_attempt(:'etoken')->'estimate' = 'null', 'до сдачи оценки нет');
select pg_temp.expect_error(format($$ select estimate_claim('%s') $$, :'etoken'), 'permission denied for function estimate_claim');
select pg_temp.expect_error(format($$ select estimate_save(1, '[]', 'done') $$), 'permission denied for function estimate_save');
select submit_attempt(:'etoken', jsonb_build_object(:'eq1', '1', :'eq2', 'Потому что так'));
select attempt_estimate(:'etoken') as e1 \gset
select pg_temp.check((:'e1'::jsonb)->>'score' = '2' and (:'e1'::jsonb)->>'max' = '6' and (:'e1'::jsonb)->>'pending' = '2'
  and (:'e1'::jsonb)->>'pendingPoints' = '4' and (:'e1'::jsonb)->'status' = 'null', 'сразу после сдачи — балл за тест');
select pg_temp.check(not ((:'e1'::jsonb) ? 'answers'), 'ученику не отдаём ответы');
reset role;
select estimate_claim(:'etoken') as claim \gset
select pg_temp.check(jsonb_array_length((:'claim'::jsonb)->'questions') = 2, 'ИИ получает 2 открытых вопроса');
select pg_temp.check(estimate_claim(:'etoken') is null, 'вторая оценка той же работы не нужна');
select pg_temp.check(attempt_estimate(:'etoken')->>'status' = 'pending', 'оценка идёт');
select estimate_save(((:'claim'::jsonb)->>'participantId')::bigint, jsonb_build_array(
  jsonb_build_object('questionId', :eq2::bigint, 'score', 2.2, 'comment', 'Почти'),
  jsonb_build_object('questionId', :eq3::bigint, 'score', 0, 'comment', 'Нет ответа.'),
  jsonb_build_object('questionId', :eq1::bigint, 'score', 2, 'comment', 'тест не трогаем')), 'done') as e2 \gset
select pg_temp.check((:'e2'::jsonb)->>'score' = '4' and (:'e2'::jsonb)->>'pending' = '0' and (:'e2'::jsonb)->>'status' = 'done', 'примерная оценка 4 из 6');
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(exam_results(:est_id)->'participants'->0->'answers'->:'eq2'->>'source' = 'ai', 'учитель видит оценку ИИ');
select set_grade((exam_results(:est_id)->'participants'->0->>'id')::bigint, :eq2, 3);
select pg_temp.check((set_exam_instant(:est_id, 'off')->>'instantScore') = 'off', 'учитель выключил показ');
set role anon;
select pg_temp.check(attempt_estimate(:'etoken') is null, 'выключено — оценки не видно');
set role authenticated;
select set_exam_instant(:est_id, 'auto');
set role anon;
select pg_temp.check(attempt_estimate(:'etoken')->>'score' = '5', 'после исправления учителя — 5');
select join_exam(:'est_code', 'Айгерим') as etoken2 \gset
select submit_attempt(:'etoken2', '{}');
reset role;
select pg_temp.check(estimate_claim(:'etoken2') is null, 'в режиме auto ИИ не вызывается');
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select copy_exam(:est_id, 'Копия') as est_copy \gset
select (:'est_copy'::jsonb)->>'instantScore' as copy_mode, (:'est_copy'::jsonb)->>'id' as est_copy \gset
select pg_temp.check(:'copy_mode' = 'auto', 'копия сохраняет настройку');
select delete_exam(:est_copy::bigint);
select delete_exam(:est_id);

-- ---------- текстовый экзамен и удаление ----------
set role authenticated;
select (create_exam('Эссе', 'text')->>'id')::bigint as essay_id \gset
select pg_temp.check(save_exam(:essay_id, 'Эссе', '[{"text":"Опишите…"}]')->'questions'->0->'options' is null, 'у текстового вопроса нет вариантов');
select delete_exam(:essay_id);
select pg_temp.check(jsonb_array_length(list_exams()) = 2, 'экзамен удалён');



-- ---------- класс, библиотека, профиль ----------
select pg_temp.check(update_exam_meta(:exam_id, ' 7А ', null)->>'className' = '7А', 'класс сохранён без пробелов');
select pg_temp.expect_error($$ select save_material(null, ' ', 'Химия', 'текст') $$, 'title_required');
select pg_temp.expect_error($$ select save_material(null, 'Моль', 'Химия', ' ') $$, 'material_empty');
select pg_temp.expect_error($$ select save_material(null, 'Моль', 'Химия', null, '22222222-2222-2222-2222-222222222222/a.pdf', 'a.pdf') $$, 'invalid_file');
select (save_material(null, 'Моль', 'Химия', 'Моль — 6,02·10^23 частиц.')->>'id')::bigint as mid \gset
select pg_temp.check(save_material(:mid, 'Моль (конспект)', 'Химия', 'Моль — 6,02·10^23 частиц.',
  '11111111-1111-1111-1111-111111111111/1-mol.pdf', 'моль.pdf')->>'fileName' = 'моль.pdf', 'файл привязан');
select pg_temp.check(update_exam_meta(:chem_id, '7А', array[:mid]::bigint[])->'materialIds' = jsonb_build_array(:mid), 'материал привязан к экзамену');
select pg_temp.check(exam_results(:chem_id)->'materials'->0->>'content' like 'Моль%', 'материал попадает в проверку ИИ');
select pg_temp.check(list_materials()->0->>'examCount' = '1', 'материал используется в одном экзамене');

select teacher_stats() as st \gset
select pg_temp.check(jsonb_array_length((:'st'::jsonb)->'exams') = 2, 'в профиле 2 экзамена');
select pg_temp.check((:'st'::jsonb)->>'students' = '2', 'двое учеников');
select pg_temp.check((:'st'::jsonb)->>'materials' = '1', 'один материал');
select pg_temp.check((:'st'::jsonb)->'classes'->0->>'className' = '7А', 'класс 7А');
select pg_temp.check((:'st'::jsonb)->'classes'->0->>'avgPercent' = '54.2', 'средний процент класса (50 и 58,3)');
select pg_temp.check(jsonb_array_length((:'st'::jsonb)->'classes'->0->'studentList') = 2, 'ученики класса');
select pg_temp.check((select e->>'avgPercent' from jsonb_array_elements((:'st'::jsonb)->'exams') e where (e->>'id')::bigint = :chem_id) = '58.3',
  'средний процент экзамена');
select pg_temp.check(list_classes() = '["7А"]'::jsonb, 'список классов');

-- чужой учитель не видит и не привязывает материалы A
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(list_materials() = '[]'::jsonb, 'у B нет материалов');
select (create_exam('Физика', 'text')->>'id')::bigint as phys_id \gset
select pg_temp.check(update_exam_meta(:phys_id, null, array[:mid]::bigint[])->'materialIds' = '[]'::jsonb, 'чужой материал не привязывается');
select pg_temp.expect_error(format('select delete_material(%s)', :mid), 'not_found');
select pg_temp.expect_error(format($$ select update_exam_meta(%s, '7А', null) $$, :chem_id), 'not_found');
select pg_temp.check(teacher_stats()->'classes'->0->>'className' = '', 'экзамен без класса');

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(delete_material(:mid)->>'filePath' like '11111111-%', 'удаление возвращает путь файла');
select pg_temp.check(get_exam(:chem_id)->'materialIds' = '[]'::jsonb, 'связь удалена вместе с материалом');

reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select teacher_stats() $$, 'unauthorized');
select pg_temp.expect_error($$ select list_materials() $$, 'unauthorized');

-- ---------- смешанный экзамен: «верно/неверно», «по порядку», открытый вопрос, перемешивание ----------
reset role;
reset request.jwt.claim.sub;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (create_exam('Смешанный', 'mixed', true)->>'id')::bigint as mix_id \gset
select pg_temp.check((get_exam(:mix_id)->>'shuffle')::boolean, 'перемешивание включено');
select pg_temp.expect_error(format($$ select save_exam(%s, 'С', '[{"kind":"essay","text":"x"}]') $$, :mix_id), 'invalid_kind');
select pg_temp.expect_error(format($$ select save_exam(%s, 'С', '[{"kind":"truefalse","text":"x","options":["a","b","c"],"correctIndex":0}]') $$, :mix_id), 'quiz_needs_options');
select pg_temp.expect_error(format($$ select save_exam(%s, 'С', '[{"kind":"order","text":"x","options":["a"]}]') $$, :mix_id), 'quiz_needs_options');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Т', '[{"kind":"text","text":"x"}]') $$, :exam_id), 'exam_locked');
select save_exam(:mix_id, 'Смешанный', '[
  {"kind":"choice","text":"Столица Казахстана","options":["Астана","Алматы","Шымкент"],"correctIndex":0,"points":1},
  {"kind":"truefalse","text":"Вода кипит при 100°C","options":["Верно","Неверно"],"correctIndex":0,"points":1},
  {"kind":"order","text":"По возрастанию","options":["1","5","10","50"],"points":2},
  {"kind":"text","text":"Что такое фотосинтез?","reference":"свет, хлорофилл","points":3}]'::jsonb) as mix \gset
select pg_temp.check((select string_agg(q->>'kind', ',') from jsonb_array_elements((:'mix'::jsonb)->'questions') q) = 'choice,truefalse,order,text', 'виды вопросов сохранены');
select pg_temp.check((:'mix'::jsonb)->'questions'->2->'options' = '["1","5","10","50"]', 'порядок вариантов сохранён');
select pg_temp.check(get_exam(:mix_id)->'tools' = '[]'::jsonb, 'инструментов по умолчанию нет');
select pg_temp.expect_error(format($$ select set_exam_tools(%s, array['calculator', 'phone']) $$, :mix_id), 'invalid_tool');
select pg_temp.check(set_exam_tools(:mix_id, array['periodic', 'calculator', 'sheet', 'calculator'], 'pV = nRT')->'tools'
  = '["calculator", "periodic", "sheet"]'::jsonb, 'инструменты сохранены без повторов');
select publish_exam(:mix_id)->>'code' as mix_code \gset
select (q->>'id')::bigint as q_choice from jsonb_array_elements((:'mix'::jsonb)->'questions') q where q->>'kind' = 'choice' \gset
select (q->>'id')::bigint as q_tf from jsonb_array_elements((:'mix'::jsonb)->'questions') q where q->>'kind' = 'truefalse' \gset
select (q->>'id')::bigint as q_order from jsonb_array_elements((:'mix'::jsonb)->'questions') q where q->>'kind' = 'order' \gset
select (q->>'id')::bigint as q_text from jsonb_array_elements((:'mix'::jsonb)->'questions') q where q->>'kind' = 'text' \gset

reset request.jwt.claim.sub;
set role anon;
select join_exam(:'mix_code', 'Айдана') as t1 \gset
select join_exam(:'mix_code', 'Бауыржан') as t2 \gset
select get_attempt(:'t1') as a1 \gset
select pg_temp.check(jsonb_array_length((:'a1'::jsonb)->'questions') = 4, 'ученик видит 4 вопроса');
select pg_temp.check((:'a1'::jsonb)->'exam'->'tools' = '["calculator", "periodic", "sheet"]'::jsonb
  and (:'a1'::jsonb)->'exam'->>'toolsSheet' = 'pV = nRT', 'ученик получает разрешённые инструменты и справочный лист');
select pg_temp.check(not exists (select 1 from jsonb_array_elements((:'a1'::jsonb)->'questions') q where q ? 'correctIndex' or q ? 'reference'), 'ответы скрыты');
select pg_temp.check((select (select string_agg(o->>'i', ',') from jsonb_array_elements(q->'options') o) <> '0,1,2,3'
  from jsonb_array_elements((:'a1'::jsonb)->'questions') q where q->>'kind' = 'order'), 'порядок перемешан');
select pg_temp.check((select string_agg(o->>'text', ',' order by (o->>'i')::int) from jsonb_array_elements((:'a1'::jsonb)->'questions') q,
  jsonb_array_elements(q->'options') o where q->>'kind' = 'order') = '1,5,10,50', 'варианты помечены номерами учителя');
select pg_temp.check(get_attempt(:'t1')->'questions' = (:'a1'::jsonb)->'questions', 'перемешивание не меняется при перезагрузке');
-- запросы инструментов
select pg_temp.expect_error(format($$ select request_tool(%L, 'phone') $$, :'t1'), 'invalid_tool');
select pg_temp.check(request_tool(:'t1', 'calculator')->'requests' = '[]'::jsonb, 'уже доступный инструмент не запрашивается');
select pg_temp.check(request_tool(:'t1', 'code')->'requests' = '[{"tool": "code", "status": "pending"}]'::jsonb, 'запрос отправлен');
select request_tool(:'t2', 'code');
reset role;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
set role authenticated;
select pg_temp.expect_error(format('select list_tool_requests(%s)', :mix_id), 'not_found');
reset role;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
set role authenticated;
select list_tool_requests(:mix_id) as tr \gset
select pg_temp.check(jsonb_array_length((:'tr'::jsonb)->'requests') = 2, 'учитель видит два запроса');
select (r->>'participantId')::bigint as tr_p1 from jsonb_array_elements((:'tr'::jsonb)->'requests') r where r->>'name' = 'Айдана' \gset
select decide_tool_requests(:mix_id, 'code', true, 'one', :tr_p1);
select pg_temp.check((select r->>'status' from jsonb_array_elements(decide_tool_requests(:mix_id, 'code', false, 'requested')->'requests') r
  where r->>'name' = 'Бауыржан') = 'denied', 'отказ всем, кто ждёт');
reset role;
reset request.jwt.claim.sub;
set role anon;
select pg_temp.check(attempt_tools(:'t1')->'tools' ? 'code', 'инструмент выдан одному ученику');
select pg_temp.check(get_attempt(:'t1')->'exam'->'tools' ? 'code', 'выданный инструмент виден при загрузке');
select pg_temp.check(not (attempt_tools(:'t2')->'tools' ? 'code'), 'другому ученику не выдан');
select pg_temp.check(request_tool(:'t2', 'code')->'requests'->0->>'status' = 'pending', 'после отказа можно попросить снова');
reset role;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
set role authenticated;
select pg_temp.check(decide_tool_requests(:mix_id, 'code', true, 'everyone')->'tools' ? 'code', 'инструмент включён для всего экзамена');
select set_exam_tools(:mix_id, array['calculator', 'periodic', 'sheet'], 'pV = nRT');
reset role;
reset request.jwt.claim.sub;
set role anon;
select pg_temp.check(attempt_tools(:'t2')->'requests'->0->>'status' = 'granted', 'ожидающий запрос выполнен');
select submit_attempt(:'t1', jsonb_build_object(:'q_choice', '0', :'q_tf', '0', :'q_order', '0,1,2,3', :'q_text', 'Свет и хлорофилл'));
select submit_attempt(:'t2', jsonb_build_object(:'q_choice', '1', :'q_tf', '1', :'q_order', '3,2,1,0'));

reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select exam_results(:mix_id) as mr \gset
select pg_temp.check((select p->>'total' from jsonb_array_elements((:'mr'::jsonb)->'participants') p where p->>'name' = 'Айдана') = '4', 'автопроверка: 1 + 1 + 2');
select pg_temp.check((select p->>'gradedCount' from jsonb_array_elements((:'mr'::jsonb)->'participants') p where p->>'name' = 'Айдана') = '3', 'открытый вопрос ещё не оценён');
select pg_temp.check((select p->>'total' from jsonb_array_elements((:'mr'::jsonb)->'participants') p where p->>'name' = 'Бауыржан') = '0', 'неверные ответы — 0');
select pg_temp.check((select (m->'score'->>'correct') || '/' || (m->'score'->>'total') from jsonb_array_elements(exam_monitor(:mix_id, 0)->'participants') m where m->>'name' = 'Айдана') = '3/3', 'мониторинг считает тестовые вопросы');
select (p->>'id')::bigint as pid1 from jsonb_array_elements((:'mr'::jsonb)->'participants') p where p->>'name' = 'Айдана' \gset
select pg_temp.expect_error(format('select set_grade(%s, %s, 1)', :pid1, :q_choice), 'not_gradable');
select set_grade(:pid1, :q_text, 2.5);
select pg_temp.check(save_ai_grades(:mix_id, jsonb_build_array(jsonb_build_object('participantId', :pid1, 'questionId', :q_choice, 'score', 1))) = 0, 'ИИ не оценивает тестовые вопросы');
select pg_temp.check((select p->>'total' from jsonb_array_elements(exam_results(:mix_id)->'participants') p where p->>'name' = 'Айдана') = '6.5', 'итог с оценкой учителя');
select pg_temp.check((select e->>'avgPercent' from jsonb_array_elements(teacher_stats()->'exams') e where (e->>'id')::bigint = :mix_id) = '92.9', 'средний процент смешанного экзамена');
select pg_temp.check(not (set_exam_shuffle(:mix_id, false)->>'shuffle')::boolean, 'перемешивание выключено');

-- администратор
reset role;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
set role authenticated;
select pg_temp.check(not is_admin(), 'A пока не администратор');
select pg_temp.expect_error($$ select admin_users() $$, 'forbidden');
reset role;
insert into public.admins (user_id) values ('11111111-1111-1111-1111-111111111111') on conflict do nothing;
set role authenticated;
select pg_temp.check(is_admin(), 'A стал администратором');
select admin_users() as au \gset
select pg_temp.check(((:'au'::jsonb)->'totals'->>'users')::int = 2, 'всего пользователей');
select pg_temp.check(((:'au'::jsonb)->'totals'->>'exams')::int = 4, 'всего экзаменов');
select pg_temp.check((select (u->>'isAdmin')::boolean from jsonb_array_elements((:'au'::jsonb)->'users') u
  where u->>'id' = '11111111-1111-1111-1111-111111111111'), 'отмечен администратор');
select pg_temp.check((select (u->>'exams')::int from jsonb_array_elements((:'au'::jsonb)->'users') u
  where u->>'id' = '22222222-2222-2222-2222-222222222222') = 1, 'экзамены пользователя B');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error($$ select admin_users() $$, 'forbidden');
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select admin_users() $$, 'unauthorized');
select pg_temp.check(not is_admin(), 'аноним не администратор');

-- ---------- вопросы с кодом ----------
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (create_exam('Программирование', 'text')->>'id')::bigint as code_id \gset
select pg_temp.expect_error(format($$ select save_exam(%s, 'П', '[{"kind":"code","text":"x"}]') $$, :code_id), 'invalid_code_lang');
select pg_temp.expect_error(format($$ select save_exam(%s, 'П', '[{"kind":"code","lang":"cobol","text":"x"}]') $$, :code_id), 'invalid_code_lang');
select pg_temp.expect_error(format($$ select save_exam(%s, 'П', '[{"kind":"code","lang":"python","text":"x","tests":[{"input":"1"}]}]') $$, :code_id), 'invalid_tests');
select pg_temp.expect_error(format($$ select save_exam(%s, 'П', '[{"kind":"code","lang":"python","text":"x","tests":"1"}]') $$, :code_id), 'invalid_tests');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Алгебра', '[{"kind":"code","lang":"python","text":"x"}]') $$, :exam_id), 'exam_locked');
select save_exam(:code_id, 'Программирование', '[
  {"kind":"code","lang":"python","text":"Сложите два числа","starter":"a, b = map(int, input().split())\n","tests":[{"input":"2 3","output":"5"},{"input":"10 -4","output":"6"}],"points":4},
  {"kind":"code","lang":"java","text":"Выведите Hello","tests":[],"points":2},
  {"kind":"text","text":"Что такое цикл?","points":1}]'::jsonb) as cx \gset
select pg_temp.check((:'cx'::jsonb)->'questions'->0->>'lang' = 'python', 'язык сохранён');
select pg_temp.check(jsonb_array_length((:'cx'::jsonb)->'questions'->0->'tests') = 2, 'тесты сохранены');
select pg_temp.check(not ((:'cx'::jsonb)->'questions'->1 ? 'tests'), 'пустой список тестов не хранится');
select (q->>'id')::bigint as q_py from jsonb_array_elements((:'cx'::jsonb)->'questions') q where q->>'lang' = 'python' \gset
select (q->>'id')::bigint as q_java from jsonb_array_elements((:'cx'::jsonb)->'questions') q where q->>'lang' = 'java' \gset
select publish_exam(:code_id)->>'code' as code_code \gset

reset request.jwt.claim.sub;
set role anon;
select join_exam(:'code_code', 'Ерлан') as tc \gset
select get_attempt(:'tc') as ac \gset
select pg_temp.check((select q->>'starter' from jsonb_array_elements((:'ac'::jsonb)->'questions') q where q->>'lang' = 'python') like 'a, b%', 'ученик видит заготовку');
select pg_temp.check(not exists (select 1 from jsonb_array_elements((:'ac'::jsonb)->'questions') q where q ? 'tests'), 'тесты скрыты от ученика');
select submit_attempt(:'tc', jsonb_build_object(:'q_py', 'a, b = map(int, input().split())' || chr(10) || 'print(a + b)', :'q_java', 'class Main {}'));

reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (p->>'id')::bigint as pid_c from jsonb_array_elements(exam_results(:code_id)->'participants') p \gset
select pg_temp.check(save_test_grades(:code_id, jsonb_build_array(
  jsonb_build_object('participantId', :pid_c, 'questionId', :q_py, 'score', 3.9, 'comment', 'Тесты: 2 из 2'))) = 1, 'баллы по тестам сохранены');
select pg_temp.check((exam_results(:code_id)->'participants'->0->'answers'->(:'q_py')->>'score') = '4', 'балл округлён и ограничен максимумом');
select pg_temp.check((exam_results(:code_id)->'participants'->0->'answers'->(:'q_py')->>'source') = 'tests', 'источник — тесты');
select pg_temp.check(save_ai_grades(:code_id, jsonb_build_array(
  jsonb_build_object('participantId', :pid_c, 'questionId', :q_py, 'score', 1),
  jsonb_build_object('participantId', :pid_c, 'questionId', :q_java, 'score', 1.5))) = 1, 'ИИ не перезаписывает тесты, но оценивает код без тестов');
select set_grade(:pid_c, :q_py, 2);
select pg_temp.check(save_test_grades(:code_id, jsonb_build_array(
  jsonb_build_object('participantId', :pid_c, 'questionId', :q_py, 'score', 4))) = 0, 'тесты не перезаписывают оценку учителя');
select pg_temp.check((exam_results(:code_id)->'participants'->0->>'total') = '3.5', 'итог: 2 + 1.5');
select pg_temp.expect_error(format($$ select save_test_grades(%s, '{}') $$, :code_id), 'invalid_grades');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format($$ select save_test_grades(%s, '[]') $$, :code_id), 'not_found');

-- ---------- копия экзамена ----------
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.expect_error(format($$ select copy_exam(%s, ' ') $$, :code_id), 'title_required');
select copy_exam(:code_id, 'Программирование (копия)') as cp \gset
select pg_temp.check((:'cp'::jsonb)->>'status' = 'draft' and (:'cp'::jsonb)->>'code' is null, 'копия — черновик без кода');
select get_exam(((:'cp'::jsonb)->>'id')::bigint) as cpe \gset
select get_exam(:code_id) as orig \gset
select pg_temp.check((select jsonb_agg(q - 'id') from jsonb_array_elements((:'cpe'::jsonb)->'questions') q)
  = (select jsonb_agg(q - 'id') from jsonb_array_elements((:'orig'::jsonb)->'questions') q), 'вопросы скопированы вместе с тестами');
select pg_temp.check(exam_results(((:'cp'::jsonb)->>'id')::bigint)->'participants' = '[]'::jsonb, 'ответы учеников не копируются');
select (save_material(null, 'Циклы', 'Информатика', 'for, while')->>'id')::bigint as mat2 \gset
select update_exam_meta(:chem_id, '9Б', array[:mat2]::bigint[]);
select (copy_exam(:chem_id, 'Химия 2')->>'id')::bigint as chem2 \gset
select pg_temp.check(get_exam(:chem2)->'materialIds' = jsonb_build_array(:mat2), 'материалы скопированы');
select pg_temp.check(get_exam(:chem2)->>'className' is not distinct from get_exam(:chem_id)->>'className', 'класс скопирован');
select (copy_exam(:mix_id, 'Смешанный 2')->>'id')::bigint as mix2 \gset
select pg_temp.check(get_exam(:mix2)->'tools' = '["calculator", "periodic", "sheet"]'::jsonb and get_exam(:mix2)->>'toolsSheet' = 'pV = nRT', 'инструменты скопированы');
select pg_temp.check(set_exam_tools(:mix2, array['code'], 'не видно')->'tools' = '["code"]'::jsonb, 'инструменты меняются');
select pg_temp.check(set_exam_tools(:mix2, array['gc', 'graph'])->'tools' = '["gc", "graph"]'::jsonb, 'графический калькулятор с кнопками (gc) разрешён');
select set_exam_tools(:mix2, array['code'], 'не видно');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format($$ select copy_exam(%s, 'Чужой') $$, :code_id), 'not_found');

-- ---------- отзыв ученику ----------
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(exam_results(:code_id)->'participants'->0->'feedback' = 'null'::jsonb, 'отзыва пока нет');
select pg_temp.check(save_feedback(:pid_c, '  Молодец, повтори циклы.  ', 'ai')->>'source' = 'ai', 'отзыв ИИ сохранён');
select pg_temp.check(exam_results(:code_id)->'participants'->0->'feedback'->>'text' = 'Молодец, повтори циклы.', 'текст отзыва без пробелов по краям');
select save_feedback(:pid_c, 'Исправлено учителем');
select pg_temp.check(exam_results(:code_id)->'participants'->0->'feedback'->>'source' = 'teacher', 'по умолчанию отзыв от учителя');
select pg_temp.expect_error(format($$ select save_feedback(%s, 'x', 'student') $$, :pid_c), 'invalid_request');
select save_feedback(:pid_c, ' ');
select pg_temp.check(exam_results(:code_id)->'participants'->0->'feedback' = 'null'::jsonb, 'пустой текст удаляет отзыв');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format($$ select save_feedback(%s, 'Чужой') $$, :pid_c), 'not_found');
reset request.jwt.claim.sub;
reset role;
set role anon;
select pg_temp.expect_error(format($$ select save_feedback(%s, 'Сам себе') $$, :pid_c), 'unauthorized');

-- ---------- удаление ученика ----------
reset role;
set role anon;
select join_exam(:'code_code', 'Лишний') as tx \gset
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (p->>'id')::bigint as pid_x from jsonb_array_elements(exam_results(:code_id)->'participants') p where p->>'name' = 'Лишний' \gset
select save_feedback(:pid_c, 'Отзыв Ерлану');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format('select delete_participant(%s)', :pid_x), 'not_found');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select delete_participant(:pid_x);
select pg_temp.check(jsonb_array_length(exam_results(:code_id)->'participants') = 1, 'остался один ученик');
select pg_temp.check(exam_results(:code_id)->'participants'->0->'feedback'->>'text' = 'Отзыв Ерлану', 'данные другого ученика не тронуты');
select pg_temp.check((exam_results(:code_id)->'participants'->0->>'total') = '3.5', 'оценки другого ученика не тронуты');
select pg_temp.expect_error(format('select delete_participant(%s)', :pid_x), 'not_found');
select delete_participant(:pid_c);
select pg_temp.check(exam_results(:code_id)->'participants' = '[]'::jsonb, 'ученик удалён');
reset role;
select pg_temp.check(not exists (select from answers where participant_id = :pid_c)
  and not exists (select from feedback where participant_id = :pid_c), 'ответы и отзыв удалены');

-- ---------- строгий режим: блокировка после N уходов ----------
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (create_exam('Строгий', 'quiz')->>'id')::bigint as strict_id \gset
select pg_temp.expect_error(format('select set_exam_strict(%s, true, 0)', :strict_id), 'invalid_request');
select pg_temp.check((set_exam_strict(:strict_id, true, 2)->>'maxLeaves') = '2', 'строгий режим включён');
select save_exam(:strict_id, 'Строгий', '[{"text":"2+2","options":["3","4"],"correctIndex":1}]');
select publish_exam(:strict_id)->>'code' as strict_code \gset
select pg_temp.check((copy_exam(:strict_id, 'Копия строгого')->>'strictMode')::boolean, 'копия сохраняет строгий режим');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format('select set_exam_strict(%s, false)', :strict_id), 'not_found');
reset request.jwt.claim.sub;
reset role;
set role anon;
select join_exam(:'strict_code', 'Арман') as ts \gset
select pg_temp.check((get_attempt(:'ts')->'exam'->>'strictMode')::boolean and (get_attempt(:'ts')->'exam'->>'maxLeaves') = '2', 'ученик видит настройки строгого режима');
select log_event(:'ts', 'paste', '{"text":"скопированный текст","blocked":true}');
select log_event(:'ts', 'leave', '{"reason":"fullscreen"}');
select log_event(:'ts', 'return', '{"awayMs":1000}');
select save_answers(:'ts', '{}');
select pg_temp.check((get_attempt(:'ts')->>'leaveCount') = '1', 'один уход');
select log_event(:'ts', 'leave', '{"reason":"hidden"}');
select pg_temp.check((get_attempt(:'ts')->>'locked')::boolean, 'после второго ухода работа заблокирована');
select pg_temp.expect_error(format($$ select save_answers(%L, '{}') $$, :'ts'), 'attempt_locked');
select pg_temp.expect_error(format($$ select submit_attempt(%L, '{}') $$, :'ts'), 'attempt_locked');
select pg_temp.expect_error(format('select unlock_participant(1)'), 'unauthorized');
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (p->>'id')::bigint as pid_s from jsonb_array_elements(exam_monitor(:strict_id, 0)->'participants') p \gset
select pg_temp.check(exam_monitor(:strict_id, 0)->'participants'->0->>'status' = 'locked', 'в мониторинге статус «заблокирован»');
select pg_temp.check(exists (select from jsonb_array_elements(exam_monitor(:strict_id, 0)->'events') ev where ev->>'type' = 'lock'), 'событие блокировки');
select pg_temp.check(exists (select from jsonb_array_elements(exam_monitor(:strict_id, 0)->'events') ev
  where ev->>'type' = 'paste' and (ev->'detail'->>'blocked')::boolean and not (ev->'detail'->>'large')::boolean), 'запрещённая вставка записана, но не считается большой');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format('select unlock_participant(%s)', :pid_s), 'not_found');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select unlock_participant(:pid_s);
reset request.jwt.claim.sub;
reset role;
set role anon;
select pg_temp.check(not (get_attempt(:'ts')->>'locked')::boolean and (get_attempt(:'ts')->>'leaveCount') = '0', 'разблокирован, счёт уходов сначала');
select log_event(:'ts', 'return', '{"awayMs":5000}');
select log_event(:'ts', 'leave', '{"reason":"blur"}');
select pg_temp.check(not (get_attempt(:'ts')->>'locked')::boolean, 'один уход после разблокировки — ещё не блокировка');
select submit_attempt(:'ts', '{"0":"1"}');

-- ---------- рубрика: критерии оценки ----------
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (create_exam('Рубрика', 'text')->>'id')::bigint as rub_id \gset
select pg_temp.expect_error(format($$ select save_exam(%s, 'Рубрика', '[{"kind":"text","text":"Эссе","rubric":[{"text":"","points":2}]}]') $$, :rub_id), 'invalid_rubric');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Рубрика', '[{"kind":"text","text":"Эссе","rubric":[{"text":"Мысль","points":0.5}]}]') $$, :rub_id), 'invalid_rubric');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Рубрика', '[{"kind":"text","text":"Эссе","rubric":[{"text":"Мысль","points":60},{"text":"Пример","points":50}]}]') $$, :rub_id), 'invalid_rubric');
select save_exam(:rub_id, 'Рубрика', '[{"kind":"text","text":"Эссе","points":1,"rubric":[{"text":" Главная мысль ","points":2},{"text":"Пример","points":1}]},{"kind":"text","text":"Без рубрики","rubric":[]}]') as rub \gset
select pg_temp.check((:'rub'::jsonb->'questions'->0->>'points')::int = 3, 'баллы вопроса = сумма критериев');
select pg_temp.check(:'rub'::jsonb->'questions'->0->'rubric'->0->>'text' = 'Главная мысль', 'текст критерия обрезан');
select pg_temp.check(not (:'rub'::jsonb->'questions'->1 ? 'rubric'), 'пустая рубрика не сохраняется');
select (:'rub'::jsonb->'questions'->0->>'id')::bigint as rq1 \gset
select publish_exam(:rub_id)->>'code' as rub_code \gset
select pg_temp.check(copy_exam(:rub_id, 'Рубрика 2') is not null, 'копия');
select pg_temp.check((select get_exam((e->>'id')::bigint)->'questions'->0->'rubric' from jsonb_array_elements(list_exams()) e where e->>'title' = 'Рубрика 2') is not null, 'рубрика копируется');
reset role;
reset request.jwt.claim.sub;
set role anon;
select join_exam(:'rub_code', 'Рустем') as rtoken \gset
select pg_temp.check(not (get_attempt(:'rtoken')->'questions'->0 ? 'rubric'), 'ученик не видит рубрику');
select submit_attempt(:'rtoken', jsonb_build_object(:'rq1', 'Моё эссе'));
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (exam_results(:rub_id)->'participants'->0->>'id')::bigint as rpid \gset
-- ИИ: баллы по критериям обрезаются по максимуму критерия, оценка — их сумма
select save_ai_grades(:rub_id, jsonb_build_array(jsonb_build_object('participantId', :rpid, 'questionId', :rq1, 'score', 1, 'comment', 'ok', 'criteria', '[5, 0.7]'::jsonb)));
select exam_results(:rub_id)->'participants'->0->'answers'->(:'rq1') as ra \gset
select pg_temp.check((:'ra'::jsonb->>'score')::numeric = 2.5 and :'ra'::jsonb->'criteria' = '[2, 0.5]'::jsonb, 'ИИ: критерии 2 + 0.5');
-- критерии неподходящей длины — берётся просто балл
select save_ai_grades(:rub_id, jsonb_build_array(jsonb_build_object('participantId', :rpid, 'questionId', :rq1, 'score', 1, 'comment', 'ok', 'criteria', '[1]'::jsonb)));
select exam_results(:rub_id)->'participants'->0->'answers'->(:'rq1') as ra \gset
select pg_temp.check((:'ra'::jsonb->>'score')::numeric = 1 and not (:'ra'::jsonb ? 'criteria'), 'неподходящие критерии отброшены');
select set_grade(:rpid, :rq1, 0, 'учитель', '[2, 1]'::jsonb);
select exam_results(:rub_id)->'participants'->0->'answers'->(:'rq1') as ra \gset
select pg_temp.check((:'ra'::jsonb->>'score')::numeric = 3 and :'ra'::jsonb->>'source' = 'teacher', 'учитель: оценка по критериям');
select set_grade(:rpid, :rq1, 1.5, 'без критериев');
select exam_results(:rub_id)->'participants'->0->'answers'->(:'rq1') as ra \gset
select pg_temp.check((:'ra'::jsonb->>'score')::numeric = 1.5 and not (:'ra'::jsonb ? 'criteria'), 'учитель: общий балл без критериев');

-- ---------- варианты: каждому ученику свои случайные вопросы ----------
select (create_exam('Варианты', 'quiz')->>'id')::bigint as var_id \gset
select save_exam(:var_id, 'Варианты', (select jsonb_agg(jsonb_build_object('text', 'В' || i, 'options', '["a","b"]'::jsonb, 'correctIndex', 0, 'points', 1))
  from generate_series(1, 6) i));
select pg_temp.expect_error(format('select set_exam_pick(%s, 0)', :var_id), 'invalid_request');
select pg_temp.check((set_exam_pick(:var_id, 3)->>'pickCount')::int = 3, 'вариант из 3 вопросов');
select publish_exam(:var_id)->>'code' as var_code \gset
select pg_temp.expect_error(format('select set_exam_pick(%s, 2)', :var_id), 'exam_locked');
reset role;
reset request.jwt.claim.sub;
set role anon;
select join_exam(:'var_code', 'В1') as vt1 \gset
select join_exam(:'var_code', 'В2') as vt2 \gset
select join_exam(:'var_code', 'В3') as vt3 \gset
select pg_temp.check(jsonb_array_length(get_attempt(:'vt1')->'questions') = 3, 'ученику 3 вопроса');
select pg_temp.check(get_attempt(:'vt1')->'questions' = get_attempt(:'vt1')->'questions', 'вариант не меняется');
select pg_temp.check(
  (select count(distinct (select string_agg(q->>'id', ',' order by q->>'id') from jsonb_array_elements(get_attempt(t)->'questions') q))
   from unnest(array[:'vt1', :'vt2', :'vt3']::uuid[]) t) > 1, 'варианты у учеников разные');
-- ответ на чужой вопрос не сохраняется; ответим верно на все вопросы своего варианта
select submit_attempt(:'vt1', (select jsonb_object_agg(q->>'id', '0') from jsonb_array_elements(get_attempt(:'vt1')->'questions') q)
  -- coalesce: если вариант В2 совпал с вариантом В1, чужих вопросов нет, а jsonb_object_agg по пустому набору — null
  || coalesce((select jsonb_object_agg(q.id::text, '0') from (select (x->>'id')::bigint id from jsonb_array_elements(get_attempt(:'vt2')->'questions') x) q
      where q.id not in (select (y->>'id')::bigint from jsonb_array_elements(get_attempt(:'vt1')->'questions') y)), '{}'::jsonb));
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select p as vp from jsonb_array_elements(exam_results(:var_id)->'participants') p where p->>'name' = 'В1' \gset
select pg_temp.check((:'vp'::jsonb->>'maxScore')::int = 3 and (:'vp'::jsonb->>'total')::numeric = 3
  and (:'vp'::jsonb->>'gradedCount')::int = 3 and jsonb_array_length(:'vp'::jsonb->'questionIds') = 3
  and (select count(*) from jsonb_object_keys(:'vp'::jsonb->'answers')) = 3, 'результат по своему варианту: 3 из 3');
select pg_temp.check((exam_monitor(:var_id, 0)->>'questionCount')::int = 3, 'в мониторинге 3 вопроса');
select pg_temp.check((select (e->>'avgPercent')::numeric from jsonb_array_elements(teacher_stats()->'exams') e where (e->>'id')::bigint = :var_id) = 100,
  'профиль: 100% по своему варианту');

-- ---------- банк вопросов ----------
select pg_temp.expect_error($$ select add_to_bank('Т', '[{"text":"","options":["a","b"],"correctIndex":0}]') $$, 'question_text_required');
select pg_temp.check(add_to_bank(' Дроби ', '[{"kind":"choice","text":"1/2 + 1/2","options":["1","2"],"correctIndex":0},{"kind":"text","text":"Что такое дробь?","rubric":[{"text":"Определение","points":2}]}]') = 2, 'в банк добавлено 2');
select pg_temp.check(add_to_bank('Дроби', '[{"kind":"choice","text":"1/2 + 1/2","options":["1","3"],"correctIndex":1}]') = 1, 'повтор обновляет');
select pg_temp.check(jsonb_array_length(list_bank()) = 2, 'дубликатов нет');
select pg_temp.check((select b->'options'->>1 from jsonb_array_elements(list_bank()) b where b->>'kind' = 'choice') = '3', 'вопрос обновлён');
select pg_temp.check((select (b->>'points')::int from jsonb_array_elements(list_bank()) b where b->>'kind' = 'text') = 2, 'баллы по рубрике');
select pg_temp.check((select bool_and(b->>'topic' = 'Дроби') from jsonb_array_elements(list_bank()) b), 'тема');
select (list_bank()->0->>'id')::bigint as bq1 \gset
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(list_bank() = '[]'::jsonb, 'чужой банк не виден');
select pg_temp.expect_error(format('select delete_bank_question(%s)', :bq1), 'not_found');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select delete_bank_question(:bq1);
select pg_temp.check(jsonb_array_length(list_bank()) = 1, 'удалён');
reset role;
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select list_bank() $$, 'unauthorized');
reset role;

-- ---------- пробный период ИИ, общий ключ и свой ключ ----------
-- B — обычный учитель (A уже администратор).
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(ai_status()->>'access' = 'trial' and (ai_status()->>'spent')::numeric = 0 and not (ai_status()->>'ownKey')::boolean, 'новый учитель на пробном периоде');
select pg_temp.expect_error($$ select ai_account('22222222-2222-2222-2222-222222222222') $$, 'permission denied for function ai_account');
select pg_temp.expect_error($$ select ai_save_key('22222222-2222-2222-2222-222222222222', 'sk-or-x', 'x') $$, 'permission denied for function ai_save_key');
select pg_temp.expect_error($$ select ai_add_usage('22222222-2222-2222-2222-222222222222', 'grade', 'm', 5) $$, 'permission denied for function ai_add_usage');
select pg_temp.expect_error($$ select * from ai_accounts $$, 'permission denied for table ai_accounts');
select pg_temp.expect_error($$ select admin_set_shared_ai('22222222-2222-2222-2222-222222222222', true) $$, 'forbidden');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(ai_status()->>'access' = 'admin', 'администратор без ограничений');

-- функция grade (service_role) записывает расходы и ключ
reset request.jwt.claim.sub;
set role service_role;
select ai_add_usage('22222222-2222-2222-2222-222222222222', 'grade', 'anthropic/claude', 1.25);
select pg_temp.check((ai_add_usage('22222222-2222-2222-2222-222222222222', 'grade', 'x', -1)->>'spent')::numeric = 1.25, 'отрицательная цена не уменьшает расход');
select pg_temp.check(ai_account('22222222-2222-2222-2222-222222222222')->>'access' = 'trial', 'до $2 пробный период идёт');
select pg_temp.check(ai_add_usage('22222222-2222-2222-2222-222222222222', 'feedback', 'openai/gpt-4o', 0.8)->>'access' = 'ended', '$2 потрачено — пробный период закончился');
select pg_temp.check(ai_account('22222222-2222-2222-2222-222222222222')->'apiKey' = 'null'::jsonb, 'своего ключа нет');
select pg_temp.expect_error($$ select ai_save_key('22222222-2222-2222-2222-222222222222', '  ', '1234') $$, 'ai_bad_own_key');
select pg_temp.check((ai_save_key('22222222-2222-2222-2222-222222222222', ' enc1:aaa:bbb ', '1234')->>'keyHint') = '1234', 'ключ сохранён');
select pg_temp.check(ai_account('22222222-2222-2222-2222-222222222222')->>'apiKey' = 'enc1:aaa:bbb', 'функция видит зашифрованный ключ');
select pg_temp.check(ai_account('11111111-1111-1111-1111-111111111111')->'apiKey' = 'null'::jsonb, 'ключ B не достаётся A');
reset role;

-- пробный период кончается и по времени
insert into auth.users (id, email, created_at) values ('33333333-3333-3333-3333-333333333333', 'c@school.kz', now() - interval '15 days');
set role service_role;
select pg_temp.check(ai_account('33333333-3333-3333-3333-333333333333')->>'access' = 'ended', 'через 14 дней пробный период закончился');
reset role;

set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select ai_status() as st \gset
select pg_temp.check((:'st'::jsonb->>'ownKey')::boolean and not (:'st'::jsonb ? 'apiKey'), 'учитель видит, что ключ есть, но не сам ключ');
select pg_temp.check(not (remove_ai_key()->>'ownKey')::boolean, 'ключ удалён');
-- администратор разрешает общий ключ
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(admin_set_shared_ai('33333333-3333-3333-3333-333333333333', true)->>'access' = 'allowed', 'админ разрешил общий ключ');
select pg_temp.expect_error($$ select admin_set_shared_ai('44444444-4444-4444-4444-444444444444', true) $$, 'not_found');
select admin_users() as au \gset
select pg_temp.check((select u->'ai'->>'access' from jsonb_array_elements((:'au'::jsonb)->'users') u
  where u->>'id' = '33333333-3333-3333-3333-333333333333') = 'allowed', 'админ видит доступ');
select pg_temp.check((select (u->'ai'->>'spent')::numeric from jsonb_array_elements((:'au'::jsonb)->'users') u
  where u->>'id' = '22222222-2222-2222-2222-222222222222') = 2.05, 'админ видит расход учителя');
select pg_temp.check(admin_set_shared_ai('33333333-3333-3333-3333-333333333333', false)->>'access' = 'ended', 'админ запретил общий ключ');
reset role;
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select ai_status() $$, 'unauthorized');
reset role;

-- ---------- формулы, реакции и «Заполни таблицу» ----------
select pg_temp.check(_sci_norm('O₂ + 2H₂ -> 2H₂O', true) = _sci_norm('2H₂+O₂ = 2H₂O', true), 'порядок слагаемых и вид стрелки не важны');
select pg_temp.check(_sci_norm('H₂O', true) <> _sci_norm('H2O', true), 'индекс и обычная цифра — разные записи');
select pg_temp.check(_sci_norm('Co', true) <> _sci_norm('CO', true) and _sci_norm('Вода', false) = _sci_norm(' вода ', false), 'регистр по настройке');
select pg_temp.check(_sci_norm('N₂ + 3H₂ <=> 2NH₃', true) = _sci_norm('3H₂+N₂⇄2NH₃', true), 'равновесие');
select pg_temp.check(_sci_norm('v = 9,8 * t', true) = _sci_norm('v=9.8·t', true), 'запятая и знак умножения');
select pg_temp.check(_sci_match('O₂|O2', 'O2', true) and not _sci_match('O₂', '', true), 'варианты ответа через |');

set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select (create_exam('Химия', 'quiz')->>'id')::bigint as sci_id \gset
select pg_temp.expect_error(format($$ select save_exam(%s, 'Х', '[{"kind":"formula","text":"x","spec":{"mode":"blanks","template":"H2O"}}]') $$, :sci_id), 'invalid_formula');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Х', '[{"kind":"formula","text":"x","spec":{"mode":"full","answers":[" "]}}]') $$, :sci_id), 'invalid_formula');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Х', '[{"kind":"table","text":"x","spec":{"rows":[[{"v":"a"},{"v":"b"}]]}}]') $$, :sci_id), 'invalid_table');
select pg_temp.expect_error(format($$ select save_exam(%s, 'Х', '[{"kind":"table","text":"x","spec":{"rows":[[{"v":"a"}],[{"v":"b"},{"v":"c","b":true}]]}}]') $$, :sci_id), 'invalid_table');
select save_exam(:sci_id, 'Химия', '[
  {"kind":"formula","text":"Допишите реакцию","points":2,"spec":{"mode":"blanks","template":"[2]H₂ + [O₂|O2] → 2H₂O","chem":true}},
  {"kind":"formula","text":"Напишите реакцию горения метана","points":3,"spec":{"mode":"full","answers":["CH₄ + 2O₂ → CO₂ + 2H₂O"]}},
  {"kind":"table","text":"Заполните таблицу","points":3,"spec":{"header":true,"rows":[
    [{"v":"Вещество"},{"v":"Формула"},{"v":"Класс"}],
    [{"v":"Вода"},{"v":"H₂O","b":true},{"v":"оксид","b":true}],
    [{"v":"Поваренная соль"},{"v":"NaCl","b":true},{"v":"соль"}]]}}]'::jsonb) as sci \gset
select pg_temp.check((:'sci'::jsonb)->'questions'->0->'spec'->>'template' = '[2]H₂ + [O₂|O2] → 2H₂O'
  and ((:'sci'::jsonb)->'questions'->2->'spec'->>'cs')::boolean = false, 'устройство вопросов сохранено');
select publish_exam(:sci_id)->>'code' as sci_code \gset
select (q->>'id')::bigint as f_blanks from jsonb_array_elements((:'sci'::jsonb)->'questions') q where q->>'text' = 'Допишите реакцию' \gset
select (q->>'id')::bigint as f_full from jsonb_array_elements((:'sci'::jsonb)->'questions') q where q->>'text' like 'Напишите%' \gset
select (q->>'id')::bigint as f_table from jsonb_array_elements((:'sci'::jsonb)->'questions') q where q->>'kind' = 'table' \gset

reset request.jwt.claim.sub;
set role anon;
select join_exam(:'sci_code', 'Әлия') as s1 \gset
select join_exam(:'sci_code', 'Марат') as s2 \gset
select get_attempt(:'s1') as sa \gset
select pg_temp.check((:'sa'::jsonb)::text not like '%O2%' and (:'sa'::jsonb)::text not like '%NaCl%' and (:'sa'::jsonb)::text not like '%CO₂%',
  'ученик не видит верных ответов');
select pg_temp.check((select q->'spec'->'parts' from jsonb_array_elements((:'sa'::jsonb)->'questions') q where (q->>'id')::bigint = :f_blanks)
  = '["", "H₂ + ", " → 2H₂O"]'::jsonb, 'пропуски формулы');
select pg_temp.check((select q->'spec'->'rows'->1 from jsonb_array_elements((:'sa'::jsonb)->'questions') q where (q->>'id')::bigint = :f_table)
  = '[{"v": "Вода"}, {"b": true}, {"b": true}]'::jsonb, 'пустые ячейки таблицы');
select submit_attempt(:'s1', jsonb_build_object(:'f_blanks', '["2", "O2"]', :'f_full', '2O₂ + CH₄ = 2H₂O + CO₂', :'f_table', '["H₂O", "Оксид", "NaCl"]'));
select submit_attempt(:'s2', jsonb_build_object(:'f_blanks', '["1", "O₂"]', :'f_full', 'CH4 + 2O2 -> CO2 + 2H2O', :'f_table', '["H₂O"]'));

reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select exam_results(:sci_id) as sr \gset
select pg_temp.check((select (p->>'total')::numeric from jsonb_array_elements((:'sr'::jsonb)->'participants') p where p->>'name' = 'Әлия') = 8,
  'всё верно — полный балл (порядок, стрелка, регистр в таблице)');
select pg_temp.check((select (p->'answers'->(:'f_blanks')::text->>'score')::numeric || '/' || (p->'answers'->(:'f_full')::text->>'score')::numeric
  || '/' || (p->'answers'->(:'f_table')::text->>'score')::numeric
  from jsonb_array_elements((:'sr'::jsonb)->'participants') p where p->>'name' = 'Марат') = '1/0/1', 'частичный балл за пропуски и ячейки');
select pg_temp.check((select p->'answers'->(:'f_full')::text->>'source' from jsonb_array_elements((:'sr'::jsonb)->'participants') p
  where p->>'name' = 'Марат') = 'auto', 'источник — автопроверка');
select (p->>'id')::bigint as marat from jsonb_array_elements((:'sr'::jsonb)->'participants') p where p->>'name' = 'Марат' \gset
select set_grade(:marat, :f_full, 2, 'Индексы обычными цифрами');
select pg_temp.check((select (p->'answers'->(:'f_full')::text->>'score')::numeric = 2 and (p->'answers'->(:'f_full')::text->>'auto')::numeric = 0
  from jsonb_array_elements(exam_results(:sci_id)->'participants') p where p->>'name' = 'Марат'), 'учитель исправил балл');
select set_grade(:marat, :f_full, null);
select pg_temp.check((select (p->'answers'->(:'f_full')::text->>'score')::numeric = 0
  from jsonb_array_elements(exam_results(:sci_id)->'participants') p where p->>'name' = 'Марат'), 'снова автопроверка');
select pg_temp.check(save_ai_grades(:sci_id, jsonb_build_array(jsonb_build_object('participantId', :marat, 'questionId', :f_table, 'score', 2, 'comment', 'ok'))) = 1,
  'ИИ может оценить таблицу даже в тесте');
select (copy_exam(:sci_id, 'Химия 2')->>'id')::bigint as sci2 \gset
select pg_temp.check(get_exam(:sci2)->'questions'->2->'spec' = get_exam(:sci_id)->'questions'->2->'spec', 'копия экзамена с таблицей');
select pg_temp.check(add_to_bank('Химия', get_exam(:sci_id)->'questions') = 3, 'формулы и таблица в банке');
select pg_temp.check((select b->'spec'->>'mode' from jsonb_array_elements(list_bank()) b where b->>'text' = 'Допишите реакцию') = 'blanks', 'банк хранит устройство');
select (create_exam('Физика', 'text')->>'id')::bigint as phys_id \gset
select pg_temp.check(jsonb_array_length(save_exam(:phys_id, 'Физика', '[{"kind":"formula","text":"Второй закон Ньютона","spec":{"mode":"full","answers":["F = ma"]}}]')->'questions') = 1,
  'формула и в экзамене с открытыми вопросами');
reset role;
reset request.jwt.claim.sub;

-- ---------- организации, мини-админы, блокировка и удаление ----------
insert into auth.users (id, email) values
  ('55555555-5555-5555-5555-555555555555', 'director@school1.kz'),
  ('66666666-6666-6666-6666-666666666666', 'teacher@school1.kz'),
  ('77777777-7777-7777-7777-777777777777', 'teacher@school2.kz');
set role authenticated;
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select pg_temp.check(admin_role() is null, 'обычный учитель не админ');
select pg_temp.expect_error($$ select admin_save_org(null, 'Школа 1') $$, 'forbidden');
select pg_temp.expect_error($$ select admin_ban_user('66666666-6666-6666-6666-666666666666', true) $$, 'forbidden');

-- главный админ A создаёт организации и назначает админа
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(admin_role() = 'super', 'A — главный админ');
select pg_temp.expect_error($$ select admin_save_org(null, '  ') $$, 'org_name_required');
select (admin_save_org(null, ' Школа 1 ')->>'id')::bigint as org1 \gset
select (admin_save_org(null, 'Школа 2')->>'id')::bigint as org2 \gset
select pg_temp.check(admin_save_org(:org1, 'Школа №1', false)->>'name' = 'Школа №1', 'организация переименована');
select pg_temp.check(admin_set_org('55555555-5555-5555-5555-555555555555', :org1, 'admin')->>'orgRole' = 'admin', 'назначен админ организации');
select pg_temp.check(admin_set_org('66666666-6666-6666-6666-666666666666', :org1)->>'orgName' = 'Школа №1', 'учитель в организации');
select admin_set_org('77777777-7777-7777-7777-777777777777', :org2);
select pg_temp.expect_error(format($$ select admin_set_org('66666666-6666-6666-6666-666666666666', %s, 'boss') $$, :org1), 'invalid_role');
select pg_temp.expect_error($$ select admin_ban_user('11111111-1111-1111-1111-111111111111', true) $$, 'admin_self');

-- админ организации видит только свою организацию
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select pg_temp.check(admin_role() = 'org' and not is_admin(), 'директор — админ организации');
select admin_users() as au \gset
select pg_temp.check((:'au'::jsonb)->>'role' = 'org' and ((:'au'::jsonb)->'totals'->>'users')::int = 2, 'видит только свою организацию');
select pg_temp.check(jsonb_array_length((:'au'::jsonb)->'orgs') = 1 and not ((:'au'::jsonb)->>'canShareAi')::boolean, 'одна организация, общий ключ нельзя');
select pg_temp.expect_error($$ select admin_ban_user('77777777-7777-7777-7777-777777777777', true) $$, 'not_found');
select pg_temp.expect_error($$ select admin_ban_user('11111111-1111-1111-1111-111111111111', true) $$, 'not_found');
select pg_temp.expect_error($$ select admin_ban_user('55555555-5555-5555-5555-555555555555', true) $$, 'admin_self');
select pg_temp.expect_error($$ select admin_save_org(null, 'Своя') $$, 'forbidden');
select pg_temp.expect_error($$ select admin_set_org('77777777-7777-7777-7777-777777777777', null) $$, 'forbidden');
select pg_temp.expect_error($$ select admin_set_shared_ai('66666666-6666-6666-6666-666666666666', true) $$, 'forbidden');
select pg_temp.check(_can_manage_folder('66666666-6666-6666-6666-666666666666') and not _can_manage_folder('77777777-7777-7777-7777-777777777777')
  and not _can_manage_folder('../x'), 'права на файлы библиотеки');

-- блокировка
select pg_temp.check((admin_ban_user('66666666-6666-6666-6666-666666666666', true)->>'banned')::boolean, 'учитель заблокирован');
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
select pg_temp.expect_error($$ select check_request() $$, 'account_banned');
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select check_request();
select pg_temp.check(((admin_users())->'totals'->>'banned')::int = 1, 'в итогах один заблокированный');
select pg_temp.check(not (admin_ban_user('66666666-6666-6666-6666-666666666666', false)->>'banned')::boolean, 'учитель разблокирован');
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
select check_request();
reset request.jwt.claim.sub;
set role anon;
select check_request();
set role authenticated;

-- главный админ разрешает организации общий ключ — теперь директор может открыть его своим
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select admin_save_org(:org1, 'Школа №1', true);
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select pg_temp.check(admin_set_shared_ai('66666666-6666-6666-6666-666666666666', true)->>'access' = 'allowed', 'директор открыл общий ключ');

-- удаление аккаунта со всеми данными
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
select (create_exam('Удаляемый', 'quiz')->>'id')::bigint as del_exam \gset
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select pg_temp.check(admin_user_files('66666666-6666-6666-6666-666666666666') = '[]'::jsonb, 'файлов нет');
select admin_delete_user('66666666-6666-6666-6666-666666666666');
select pg_temp.expect_error($$ select admin_delete_user('66666666-6666-6666-6666-666666666666') $$, 'not_found');
reset role;
select pg_temp.check(not exists (select from exams where id = :del_exam) and not exists (select from org_members where user_id = '66666666-6666-6666-6666-666666666666'), 'экзамены и членство удалены');
set role authenticated;

-- главный админ защищён, удаление организации не удаляет людей
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select admin_delete_org(:org1);
select pg_temp.check((select u->>'orgId' from jsonb_array_elements(admin_users()->'users') u
  where u->>'id' = '55555555-5555-5555-5555-555555555555') is null, 'после удаления организации пользователь без неё');
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select pg_temp.expect_error($$ select admin_users() $$, 'forbidden');
set request.jwt.claim.sub = '77777777-7777-7777-7777-777777777777';
reset role;
insert into public.org_members (user_id, org_id, role) values ('55555555-5555-5555-5555-555555555555', :org2, 'admin');
set role authenticated;
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select pg_temp.expect_error($$ select admin_ban_user('11111111-1111-1111-1111-111111111111', true) $$, 'not_found');
reset role;
insert into public.org_members (user_id, org_id, role) values ('11111111-1111-1111-1111-111111111111', :org2, 'member');
set role authenticated;
select pg_temp.expect_error($$ select admin_ban_user('11111111-1111-1111-1111-111111111111', true) $$, 'admin_protected');
reset role;
reset request.jwt.claim.sub;

-- ---------- классная работа по программированию ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error($$ select create_classwork(' ') $$, 'title_required');
select create_classwork('Циклы', '8А') as cw \gset
select (:'cw'::jsonb->>'id')::bigint as cw_id, :'cw'::jsonb->>'code' as cw_code \gset
select pg_temp.check(:'cw_code' ~ '^[A-HJ-NP-Z2-9]{6}$', 'у классной работы код из 6 символов');
select pg_temp.expect_error(format($$ select save_classwork(%s, 'Циклы', '8А', '[{"title":"Сумма","lang":"python","tests":[]}]') $$, :cw_id), 'task_needs_tests');
select pg_temp.expect_error(format($$ select save_classwork(%s, 'Циклы', '8А', '[{"title":"Сумма","lang":"go","tests":[{"input":"1","output":"1"}]}]') $$, :cw_id), 'invalid_code_lang');
select save_classwork(:cw_id, 'Циклы', '8А', '[
  {"title":"Сумма","text":"Сложите два числа","lang":"python","starter":"a = int(input())","reference":"print(1)",
   "tests":[{"input":"1\n2","output":"3","visible":true},{"input":"5\n5","output":"10"},{"input":"","output":""}]},
  {"title":"Привет","lang":"java","tests":[{"input":"","output":"Hello"}]}]') as saved \gset
select (:'saved'::jsonb->'tasks'->0->>'id')::bigint as t1, (:'saved'::jsonb->'tasks'->1->>'id')::bigint as t2 \gset
select pg_temp.check(jsonb_array_length(:'saved'::jsonb->'tasks'->0->'tests') = 2, 'пустой тест отброшен');
select pg_temp.check(list_classworks()->0->>'taskCount' = '2', 'в списке 2 задачи');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.expect_error(format('select get_classwork(%s)', :cw_id), 'not_found');
select pg_temp.expect_error(format('select classwork_progress(%s)', :cw_id), 'not_found');

-- ученик
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select classwork_by_code('NOPE00') $$, 'classwork_not_found');
select pg_temp.check(classwork_by_code(lower(:'cw_code'))->>'title' = 'Циклы', 'классная работа по коду');
select pg_temp.expect_error(format($$ select join_classwork(%L, ' ') $$, :'cw_code'), 'name_required');
select join_classwork(:'cw_code', 'Айгерим') as cw_token \gset
select classwork_attempt(:'cw_token') as att \gset
select pg_temp.check(:'att'::jsonb->'tasks'->0->'tests'->0->>'output' = '3', 'пример виден ученику');
select pg_temp.check(not (:'att'::jsonb->'tasks'->0->'tests'->1 ? 'output'), 'скрытый тест без ответа');
select pg_temp.check(:'att'::jsonb->'tasks'->0->'tests'->1->>'input' = E'5\n5', 'ввод скрытого теста есть');
select pg_temp.check(not (:'att'::jsonb->'tasks'->0 ? 'reference'), 'решение учителя скрыто');
select pg_temp.check((select count(*) from classwork_tasks) = 0, 'ученик не читает таблицы');

select classwork_save(:'cw_token', :t1, 'print(3)');
select classwork_check(:'cw_token', :t1, 'print(3)', '[{"output":"3\n"},{"output":"3"}]') as chk \gset
select pg_temp.check(:'chk'::jsonb->>'passed' = '1' and :'chk'::jsonb->>'total' = '2', 'пройден 1 из 2');
select pg_temp.check(not (:'chk'::jsonb->'tests'->1 ? 'expected'), 'ожидание скрытого теста не раскрыто');
select classwork_check(:'cw_token', :t1, 'print(a+b)', '[{"output":"3  \n\n"},{"output":"10"}]') as chk \gset
select pg_temp.check((:'chk'::jsonb->>'solved')::boolean, 'все тесты пройдены (пробелы в конце не важны)');
select classwork_check(:'cw_token', :t2, 'x', '[]', 'error: ; expected') as chk \gset
select pg_temp.check(:'chk'::jsonb->>'passed' = '0', 'ошибка компиляции — тесты не пройдены');
select classwork_check(:'cw_token', :t1, 'oops', '[{"output":"3"},{"output":"","error":"Traceback"}]') as chk \gset
select pg_temp.expect_error(format('select classwork_save(%L, %s, %L)', :'cw_token', :t1 + 1000, 'x'), 'not_found');
select pg_temp.expect_error($$ select classwork_attempt('00000000-0000-0000-0000-000000000000') $$, 'unauthorized');

-- учитель видит прогресс и код
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select classwork_progress(:cw_id) as prog \gset
select (:'prog'::jsonb->'students'->0->>'id')::bigint as cw_student \gset
select pg_temp.check(:'prog'::jsonb->'students'->0->'solutions'->(:t1)::text ? 'solvedAt', 'задача 1 отмечена решённой и после неудачной попытки');
select pg_temp.check(:'prog'::jsonb->'students'->0->'solutions'->(:t1)::text->>'checks' = '3', 'три проверки');
select pg_temp.check(classwork_solution(:cw_student, :t1)->>'code' = 'oops', 'учитель видит последний код');
-- правка задач сохраняет решения, удалённая задача уходит вместе с решениями
select save_classwork(:cw_id, 'Циклы 2', null, format('[{"id":%s,"title":"Сумма!","lang":"python","tests":[{"input":"1\n2","output":"3"}]}]', :t1)::jsonb);
select pg_temp.check(jsonb_object_keys(classwork_progress(:cw_id)->'students'->0->'solutions') = (:t1)::text, 'осталась одна задача с решением');
select copy_classwork(:cw_id, '') as cw2 \gset
select pg_temp.check(:'cw2'::jsonb->>'title' = 'Циклы 2' and :'cw2'::jsonb->>'taskCount' = '1' and :'cw2'::jsonb->>'studentCount' = '0', 'копия с задачами без учеников');
select set_classwork_open(:cw_id, false);
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error(format('select classwork_save(%L, %s, %L)', :'cw_token', :t1, 'x'), 'classwork_closed');
select pg_temp.expect_error(format($$ select join_classwork(%L, 'Б') $$, :'cw_code'), 'classwork_closed');
select pg_temp.check(not (classwork_attempt(:'cw_token')->>'isOpen')::boolean, 'закрытую работу видно');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select delete_classwork_student(:cw_student);
select delete_classwork(:cw_id);
select pg_temp.check(jsonb_array_length(list_classworks()) = 1, 'осталась копия');
reset role;
reset request.jwt.claim.sub;

-- ---------- игры (ООП) в классной работе ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select create_classwork('Game Jam', '10А') as gj \gset
select (:'gj'::jsonb->>'id')::bigint as gj_id, :'gj'::jsonb->>'code' as gj_code \gset
select save_classwork(:gj_id, 'Game Jam', '10А', '[
  {"title":"Своя игра","kind":"game","lang":"java","starter":"from engine import *","tests":[{"input":"1","output":"1"}],
   "game":{"require":["classes","poly","bogus","poly"],"gallery":true}},
  {"title":"Сумма","lang":"python","tests":[{"input":"1","output":"1"}]},
  {"title":"Без галереи","kind":"game","game":{"gallery":false}}]') as gsaved \gset
select (:'gsaved'::jsonb->'tasks'->0->>'id')::bigint as g1, (:'gsaved'::jsonb->'tasks'->1->>'id')::bigint as g2,
       (:'gsaved'::jsonb->'tasks'->2->>'id')::bigint as g3 \gset
select pg_temp.check(:'gsaved'::jsonb->'tasks'->0->>'kind' = 'game' and :'gsaved'::jsonb->'tasks'->0->>'lang' = 'python'
  and jsonb_array_length(:'gsaved'::jsonb->'tasks'->0->'tests') = 1, 'игра: всегда Python, тесты сохраняются');
select pg_temp.check(:'gsaved'::jsonb->'tasks'->0->'game'->'require' = '["classes","poly"]'::jsonb, 'игра: только известные проверки');
select pg_temp.check(:'gsaved'::jsonb->'tasks'->1->>'kind' = 'code', 'по умолчанию задача с тестами');
select pg_temp.expect_error(format($$ select save_classwork(%s, 'G', null, '[{"title":"X","kind":"quiz"}]') $$, :gj_id), 'invalid_tasks');
select pg_temp.check(copy_classwork(:gj_id, 'GJ2')->>'taskCount' = '3', 'копия с играми');
reset request.jwt.claim.sub;
set role anon;
select join_classwork(:'gj_code', 'Арман') as gt1 \gset
select join_classwork(:'gj_code', 'Дана') as gt2 \gset
select pg_temp.check(classwork_attempt(:'gt1')->'tasks'->0->'game'->'require' ? 'poly', 'ученик видит требования');
select pg_temp.expect_error(format('select classwork_check(%L, %s, %L, %L)', :'gt1', :g3, 'x', '[]'), 'invalid_task_kind');
select pg_temp.expect_error(format('select classwork_game_publish(%L, %s, %L, %L)', :'gt1', :g2, 'x', '[]'), 'invalid_task_kind');
select pg_temp.expect_error(format('select classwork_game_publish(%L, %s, %L, %L)', :'gt1', :g1, ' ', '[]'), 'game_empty');
select classwork_save(:'gt1', :g1, 'class A: pass');
select pg_temp.check(classwork_game_score(:'gt1', :g1, 50) = 50, 'счёт записан');
select pg_temp.check(classwork_game_score(:'gt1', :g1, 30) = 50, 'лучший счёт не уменьшается');
select classwork_game_publish(:'gt1', :g1, 'class A: pass', '["classes"]', 20, 'javascript:alert(1)') as pub \gset
select pg_temp.check(not (:'pub'::jsonb->>'solved')::boolean and :'pub'::jsonb->'missing' = '["poly"]'::jsonb, 'не хватает полиморфизма');
select pg_temp.check((:'pub'::jsonb->>'bestScore')::numeric = 50, 'лучший счёт сохранился');
select classwork_game_publish(:'gt1', :g1, 'class B: pass', '["classes","poly","static","x"]', 90, 'data:image/jpeg;base64,AAA') as pub \gset
select pg_temp.check((:'pub'::jsonb->>'solved')::boolean and (:'pub'::jsonb->>'bestScore')::numeric = 90, 'игра решена, счёт 90');
select pg_temp.check(jsonb_array_length(classwork_gallery(:'gt2', :g1)) = 1, 'другой ученик видит опубликованную игру');
select pg_temp.check(classwork_gallery(:'gt2', :g1)->0->>'code' = 'class B: pass' and not (classwork_gallery(:'gt2', :g1)->0->>'mine')::boolean, 'код в галерее');
select pg_temp.expect_error(format('select classwork_gallery(%L, %s)', :'gt2', :g3), 'gallery_off');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select classwork_progress(:gj_id) as gprog \gset
select (:'gprog'::jsonb->'students'->0->>'id')::bigint as gs1 \gset
select pg_temp.check(:'gprog'::jsonb->'students'->0->'solutions'->(:g1)::text ? 'publishedAt', 'учитель видит публикацию');
select pg_temp.check(classwork_games(:gj_id, :g1)->0->>'thumb' = 'data:image/jpeg;base64,AAA', 'картинка игры');
select pg_temp.expect_error(format('select classwork_set_points(%s, %s, 101)', :gs1, :g1), 'invalid_points');
select classwork_set_points(:gs1, :g1, 85, ' Отличные классы ');
select pg_temp.check(classwork_solution(:gs1, :g1)->>'note' = 'Отличные классы' and classwork_solution(:gs1, :g1)->>'points' = '85', 'баллы и комментарий');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.expect_error(format('select classwork_set_points(%s, %s, 5)', :gs1, :g1), 'not_found');
select pg_temp.expect_error(format('select classwork_games(%s, %s)', :gj_id, :g1), 'not_found');
reset request.jwt.claim.sub;
set role anon;
select pg_temp.check(classwork_attempt(:'gt1')->'solutions'->(:g1)::text->>'points' = '85', 'ученик видит баллы');
reset role;

-- ---------- хакатон ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error($$ select create_classwork('X', null, 'party') $$, 'invalid_mode');
select create_classwork('Хакатон', '11А', 'hackathon') as hk \gset
select (:'hk'::jsonb->>'id')::bigint as hk_id, :'hk'::jsonb->>'code' as hk_code \gset
select pg_temp.check(:'hk'::jsonb->>'mode' = 'hackathon' and :'hk'::jsonb->>'durationMin' = '90', 'хакатон на 90 минут');
select pg_temp.expect_error(format($$ select hackathon_control(%s, 'start') $$, :hk_id), 'no_tasks');
select pg_temp.expect_error(format($$ select save_classwork(%s, 'Хакатон', null, '[{"title":"Игра","kind":"game"}]') $$, :hk_id), 'task_needs_tests');
select pg_temp.expect_error(format($$ select save_classwork(%s, 'Хакатон', null, '[{"title":"A","lang":"python","points":0,"tests":[{"input":"1","output":"1"}]}]') $$, :hk_id), 'invalid_task_points');
select save_classwork(:hk_id, 'Хакатон', '11А', '[
  {"title":"A","lang":"python","starter":"print(42)","points":100,
   "tests":[{"input":"1","output":"1","visible":true},{"input":"2","output":"2"},{"input":"3","output":"3"},{"input":"4","output":"4"}]},
  {"title":"B","lang":"python","points":50,"tests":[{"input":"","output":"ok"}]}]') as hs \gset
select (:'hs'::jsonb->'tasks'->0->>'id')::bigint as h1, (:'hs'::jsonb->'tasks'->1->>'id')::bigint as h2 \gset
select pg_temp.check(:'hs'::jsonb->'tasks'->0->>'starter' is null, 'в хакатоне нет заготовки кода');
select pg_temp.check(not (:'hs'::jsonb->'tasks'->0->'tests'->0->>'visible')::boolean, 'в хакатоне нет примеров');
select pg_temp.check(:'hs'::jsonb->'tasks'->1->>'points' = '50', 'баллы задачи');
select save_classwork(:hk_id, 'Хакатон', '11А', (:'hs'::jsonb->'tasks') || '[{"title":"ООП","lang":"python","tests":[{"code":"print(1)","output":"1"}]},
  {"title":"Java","lang":"java","tests":[{"code":"x","output":"1"}]}]'::jsonb) as hs2 \gset
select pg_temp.check(:'hs2'::jsonb->'tasks'->2->'tests'->0->>'code' = 'print(1)', 'код проверки сохранён');
select pg_temp.check(not (:'hs2'::jsonb->'tasks'->3->'tests'->0 ? 'code'), 'у Java кода проверки нет');
select save_classwork(:hk_id, 'Хакатон', '11А', :'hs'::jsonb->'tasks');
reset request.jwt.claim.sub;
set role anon;
select pg_temp.check(classwork_by_code(:'hk_code')->>'mode' = 'hackathon', 'ученик видит, что это хакатон');
select join_classwork(:'hk_code', 'Аян') as ht1 \gset
select join_classwork(:'hk_code', 'Бота') as ht2 \gset
select pg_temp.check(jsonb_array_length(classwork_attempt(:'ht1')->'tasks') = 0, 'до старта задач не видно');
select pg_temp.expect_error(format('select classwork_check(%L, %s, %L, %L)', :'ht1', :h1, 'x', '[]'), 'hackathon_not_started');
select pg_temp.expect_error(format('select hackathon_control(%s, %L)', :hk_id, 'start'), 'unauthorized');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select hackathon_control(:hk_id, 'start') as hst \gset
select pg_temp.check(:'hst'::jsonb->>'startedAt' is not null and :'hst'::jsonb->>'endsAt' is not null, 'хакатон начался, есть время окончания');
select pg_temp.expect_error(format($$ select hackathon_control(%s, 'start') $$, :hk_id), 'hackathon_started');
reset request.jwt.claim.sub;
set role anon;
select classwork_attempt(:'ht1') as hatt \gset
select pg_temp.check(jsonb_array_length(:'hatt'::jsonb->'tasks') = 2, 'после старта задачи видны');
select pg_temp.check(not (:'hatt'::jsonb->'tasks'->0->'tests'->0 ? 'output') and :'hatt'::jsonb->'tasks'->0->>'starter' is null, 'ни примеров, ни заготовки');
select classwork_check(:'ht1', :h1, 'a', '[{"output":"1"},{"output":"2"},{"output":"x"},{"output":"x"}]') as hc \gset
select pg_temp.check(:'hc'::jsonb->>'score' = '50' and not (:'hc'::jsonb->'tests'->0 ? 'expected'), '2 из 4 тестов — 50 баллов, ожидание не раскрыто');
select classwork_check(:'ht1', :h1, 'b', '[{"output":"x"},{"output":"x"},{"output":"x"},{"output":"x"}]') as hc \gset
select pg_temp.check(:'hc'::jsonb->>'score' = '50' and :'hc'::jsonb->>'bestPassed' = '2', 'худшая попытка не уменьшает баллы');
select classwork_check(:'ht2', :h2, 'print("ok")', '[{"output":"ok"}]');
select classwork_check(:'ht2', :h1, 'c', '[{"output":"1"},{"output":"2"},{"output":"x"},{"output":"x"}]');
select hackathon_board(:'ht1') as hb \gset
select pg_temp.check(:'hb'::jsonb->0->>'name' = 'Бота' and :'hb'::jsonb->0->>'score' = '100' and :'hb'::jsonb->0->>'rank' = '1', 'Бота первая: 100 баллов');
select pg_temp.check((:'hb'::jsonb->1->>'mine')::boolean and :'hb'::jsonb->1->>'score' = '50' and not (:'hb'::jsonb->0 ? 'studentId'), 'Аян второй, без id учеников');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(jsonb_array_length(classwork_progress(:hk_id)->'board') = 2, 'учитель видит таблицу лидеров');
select set_hackathon(:hk_id, 30, false);
select hackathon_control(:hk_id, 'finish');
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error(format('select hackathon_board(%L)', :'ht1'), 'board_off');
-- время вышло (с запасом 30 секунд)
reset role;
update classworks set ends_at = now() - interval '1 minute' where id = :hk_id;
set role anon;
select pg_temp.expect_error(format('select classwork_check(%L, %s, %L, %L)', :'ht1', :h2, 'x', '[]'), 'hackathon_over');
select pg_temp.expect_error(format($$ select join_classwork(%L, 'Опоздавший') $$, :'hk_code'), 'hackathon_over');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select hackathon_control(:hk_id, 'extend', 10) as hx \gset
select pg_temp.check((:'hx'::jsonb->>'endsAt')::timestamptz > now() + interval '9 minutes', 'продлили на 10 минут');
-- пауза: таймер стоит, решения не принимаются; «Продолжить» сдвигает конец на длину паузы
select hackathon_control(:hk_id, 'pause') as hp \gset
select pg_temp.check(:'hp'::jsonb->>'pausedAt' is not null, 'хакатон на паузе');
reset role;
update classworks set paused_at = now() - interval '5 minutes' where id = :hk_id;
select ends_at as hk_end_before from classworks where id = :hk_id \gset
set role anon;
select pg_temp.check(classwork_attempt(:'ht1')->>'pausedAt' is not null, 'ученик видит паузу');
select pg_temp.check(classwork_state(:'ht1')->>'pausedAt' is not null, 'короткое состояние тоже видит паузу');
select pg_temp.expect_error(format('select classwork_check(%L, %s, %L, %L)', :'ht1', :h2, 'x', '[]'), 'hackathon_paused');
select pg_temp.expect_error(format('select classwork_save(%L, %s, %L)', :'ht1', :h2, 'x'), 'hackathon_paused');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select hackathon_control(:hk_id, 'resume') as hr2 \gset
select pg_temp.check(:'hr2'::jsonb->>'pausedAt' is null
  and (:'hr2'::jsonb->>'endsAt')::timestamptz between :'hk_end_before'::timestamptz + interval '299 seconds' and :'hk_end_before'::timestamptz + interval '301 seconds',
  'после паузы конец сдвинулся на 5 минут');
reset role;
select pg_temp.check((select paused_sec from classworks where id = :hk_id) between 299 and 301, 'длина пауз запомнена');
set role authenticated;
select hackathon_control(:hk_id, 'pause');
select hackathon_control(:hk_id, 'finish') as hf2 \gset
select pg_temp.check(:'hf2'::jsonb->>'pausedAt' is null, 'завершение снимает паузу');
select pg_temp.check(copy_classwork(:hk_id, 'Хакатон 2')->>'mode' = 'hackathon', 'копия — тоже хакатон');
select hackathon_control(:hk_id, 'restart') as hr \gset
select pg_temp.check(:'hr'::jsonb->>'startedAt' is null and (classwork_progress(:hk_id)->'board'->0->>'score')::int = 0, 'начали заново: результаты стёрты');
select pg_temp.expect_error(format($$ select hackathon_control(%s, 'start') $$, :gj_id), 'not_hackathon');
reset role;
reset request.jwt.claim.sub;

-- ---------- контроль учеников и описание ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select create_classwork('Контроль', null, 'hackathon') as wc \gset
select (:'wc'::jsonb->>'id')::bigint as wc_id, :'wc'::jsonb->>'code' as wc_code \gset
select save_classwork(:wc_id, 'Контроль', null, '[{"title":"A","lang":"python","tests":[{"input":"1","output":"1"}]}]',
  'Сделайте консольный магазин') as ws \gset
select (:'ws'::jsonb->'tasks'->0->>'id')::bigint as wt \gset
select pg_temp.check(:'ws'::jsonb->>'brief' = 'Сделайте консольный магазин', 'описание сохранено');
select pg_temp.check(save_classwork(:wc_id, 'Контроль', null, :'ws'::jsonb->'tasks')->>'brief' = 'Сделайте консольный магазин', 'null не стирает описание');
select pg_temp.expect_error(format('select set_classwork_watch(%s, true, 0, null)', :wc_id), 'invalid_request');
select set_classwork_watch(:wc_id, true, 2, 300);
reset request.jwt.claim.sub;
set role anon;
select join_classwork(:'wc_code', 'Ерлан') as wtok \gset
select pg_temp.check(classwork_attempt(:'wtok')->'brief' = 'null'::jsonb, 'до старта описания не видно');
select pg_temp.check(not classwork_event(:'wtok', 'leave'), 'до старта уходы не считаются');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select hackathon_control(:wc_id, 'start');
reset request.jwt.claim.sub;
set role anon;
select classwork_attempt(:'wtok') as wa \gset
select pg_temp.check(:'wa'::jsonb->>'brief' = 'Сделайте консольный магазин' and (:'wa'::jsonb->>'watch')::boolean and :'wa'::jsonb->>'maxLeaves' = '2', 'ученик видит описание и правила');
select pg_temp.check(not classwork_event(:'wtok', 'leave', '{"reason":"hidden"}'), 'первый уход — без блокировки');
select pg_temp.check(not classwork_event(:'wtok', 'leave'), 'повторный уход без возврата не считается');
select classwork_event(:'wtok', 'return', '{"awayMs":5000}');
select classwork_event(:'wtok', 'paste', '{"length":900,"blocked":true,"hash":true,"text":"## AI code"}');
select pg_temp.check(classwork_event(:'wtok', 'leave'), 'второй уход — блокировка');
select pg_temp.check((classwork_attempt(:'wtok')->>'locked')::boolean, 'ученик заблокирован');
select pg_temp.expect_error(format('select classwork_save(%L, %s, %L)', :'wtok', :wt, 'x'), 'attempt_locked');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select classwork_progress(:wc_id)->'students'->0 as wst \gset
select pg_temp.check((:'wst'::jsonb->>'locked')::boolean and :'wst'::jsonb->>'leaves' = '2' and :'wst'::jsonb->>'pastesHash' = '1', 'учитель видит блокировку, уходы и вставку с ##');
select pg_temp.check(jsonb_array_length(classwork_student_events((:'wst'::jsonb->>'id')::bigint)) = 5, 'пять событий');
select classwork_unlock_student((:'wst'::jsonb->>'id')::bigint);
reset request.jwt.claim.sub;
set role anon;
select classwork_save(:'wtok', :wt, 'print(1)');
select pg_temp.check(not classwork_event(:'wtok', 'leave'), 'после разблокировки уходы считаются заново');
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.expect_error(format('select classwork_unlock_student(%s)', (:'wst'::jsonb->>'id')::bigint), 'not_found');
reset role;
reset request.jwt.claim.sub;

-- ---------- хакатон-проект: игра с тестами ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select create_classwork('Dungeon', null, 'hackathon') as gp \gset
select (:'gp'::jsonb->>'id')::bigint as gp_id, :'gp'::jsonb->>'code' as gp_code \gset
select save_classwork(:gp_id, 'Dungeon', null, '[{"title":"L1","kind":"game","points":100,"starter":"x","tests":[{"code":"print(1)","output":"1"},{"code":"print(2)","output":"2"}]}]') as gps \gset
select (:'gps'::jsonb->'tasks'->0->>'id')::bigint as gp_t \gset
select pg_temp.check(:'gps'::jsonb->'tasks'->0->>'kind' = 'game' and :'gps'::jsonb->'tasks'->0->>'starter' is null
  and :'gps'::jsonb->'tasks'->0->'tests'->0->>'code' = 'print(1)', 'игра в хакатоне: без заготовки, с кодом проверки');
select hackathon_control(:gp_id, 'start');
reset request.jwt.claim.sub;
set role anon;
select join_classwork(:'gp_code', 'Мадина') as gpt \gset
select classwork_check(:'gpt', :gp_t, 'class Hero: pass', '[{"output":"1"},{"output":"x"}]') as gpc \gset
select pg_temp.check(:'gpc'::jsonb->>'score' = '50', 'игра: 1 из 2 тестов — 50 баллов');
select pg_temp.check(hackathon_board(:'gpt')->0->>'score' = '50', 'игра в таблице лидеров');
reset role;
set role anon;
select classwork_save(:'gpt', :gp_t, E'LEVEL = """\n####\n#..#\n####\n"""');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(not (classwork_progress(:gp_id)->'students'->0->>'hashInCode')::boolean, 'ряды карты из #### — не комментарий ##');
reset role;
set role anon;
select classwork_save(:'gpt', :gp_t, E'x = 1\n## AI says\n');
set role authenticated;
select pg_temp.check((classwork_progress(:gp_id)->'students'->0->>'hashInCode')::boolean, 'комментарий ## в коде виден учителю');
reset request.jwt.claim.sub;
reset role;

-- ---------- подсказки с ценой ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.expect_error(format('select save_classwork(%s, %L, null, %L)', :gp_id, 'Dungeon',
  '[{"title":"L1","kind":"game","points":30,"tests":[{"code":"print(1)","output":"1"}],"hints":[{"text":"a","cost":20},{"text":"b","cost":20}]}]'), 'hints_cost_too_high');
select save_classwork(:gp_id, 'Dungeon', null, format('[{"id":%s,"title":"L1","kind":"game","points":100,"tests":[{"code":"print(1)","output":"1"},{"code":"print(2)","output":"2"}],"hints":[{"title":"Game loop","text":"use update(dt)","cost":10},{"title":"","text":"map code","cost":30},{"text":"  "}]}]', :gp_t)::jsonb) as gph \gset
select pg_temp.check(jsonb_array_length(:'gph'::jsonb->'tasks'->0->'hints') = 2 and :'gph'::jsonb->'tasks'->0->'hints'->1->>'title' = 'Hint', 'подсказки сохранены, пустая отброшена');
reset request.jwt.claim.sub;
set role anon;
select classwork_attempt(:'gpt')->'tasks'->0->'hints' as gpa \gset
select pg_temp.check(:'gpa'::jsonb->0->>'text' is null and :'gpa'::jsonb->0->>'cost' = '10', 'ученик не видит текст закрытой подсказки');
select classwork_hint(:'gpt', :gp_t, 1) as gh \gset
select pg_temp.check(:'gh'::jsonb->>'text' = 'map code' and :'gh'::jsonb->>'maxScore' = '70', 'подсказка открыта, максимум 70');
select classwork_hint(:'gpt', :gp_t, 1) as gh \gset
select pg_temp.check(:'gh'::jsonb->>'maxScore' = '70', 'повторное открытие бесплатно');
select pg_temp.expect_error(format('select classwork_hint(%L, %s, 5)', :'gpt', :gp_t), 'not_found');
select pg_temp.check(classwork_attempt(:'gpt')->'tasks'->0->'hints'->1->>'text' = 'map code', 'открытая подсказка видна после перезагрузки');
select classwork_check(:'gpt', :gp_t, 'x', '[{"output":"1"},{"output":"2"}]') as gpc \gset
select pg_temp.check(:'gpc'::jsonb->>'score' = '70', 'все тесты, подсказка за 30 — 70 баллов');
select pg_temp.check(hackathon_board(:'gpt')->0->>'score' = '70', 'таблица лидеров учитывает подсказки');
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(classwork_progress(:gp_id)->'students'->0->'solutions'->(:gp_t)::text->'hintsUsed' = '[1]'::jsonb, 'учитель видит открытые подсказки');
select pg_temp.check(classwork_progress(:gp_id)->'tasks'->0->'hints'->0->>'text' is null, 'в прогрессе без текста подсказок');
reset request.jwt.claim.sub;
reset role;

-- ---------- «Решение проблемы» ----------
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select create_classwork('Проблемы ООП', '10А', 'problem') as pm \gset
select (:'pm'::jsonb->>'id')::bigint as pm_id, :'pm'::jsonb->>'code' as pm_code \gset
select pg_temp.check((:'pm'::jsonb->>'taskCount')::int = 21 and (:'pm'::jsonb->>'watch')::boolean and :'pm'::jsonb->>'maxLeaves' = '3', '21 проблема, контроль включён, 3 ухода');
select pg_temp.check(problem_overview(:pm_id)->'tasks'->0->>'key' = 'td1', 'первая проблема td1');
reset request.jwt.claim.sub;
set role anon;
select pg_temp.check(classwork_by_code(:'pm_code')->>'mode' = 'problem', 'режим виден по коду');
select join_classwork(:'pm_code', 'Ученик 1') as p1 \gset
select join_classwork(:'pm_code', 'Ученик 2') as p2 \gset
select join_classwork(:'pm_code', 'Ученик 3') as p3 \gset
select pg_temp.check(problem_attempt(:'p1')->>'stage' = '1', 'этап 1 после входа');
select pg_temp.expect_error(format('select problem_room(%L)', :'p1'), 'problem_not_solved');
select problem_sandbox(:'p1', '[1,2,3]');
select problem_reflect(:'p1', '{"rate":{"class":4},"clear":"классы"}') as a1 \gset
select problem_reflect(:'p2', '{"rate":{"class":2}}') as a2 \gset
select problem_reflect(:'p3', '{"rate":{"class":5}}') as a3 \gset
select pg_temp.check(:'a1'::jsonb->>'stage' = '2' and :'a1'::jsonb->>'taskId' is not null, 'после опросника выпала проблема');
select pg_temp.check(:'a1'::jsonb->>'room' <> :'a2'::jsonb->>'room' and :'a2'::jsonb->>'room' <> :'a3'::jsonb->>'room'
  and :'a1'::jsonb->>'room' <> :'a3'::jsonb->>'room', 'три ученика — три разные игры');
select (:'a1'::jsonb->>'taskId')::bigint as t1, (:'a2'::jsonb->>'taskId')::bigint as t2 \gset
select pg_temp.check(jsonb_array_length(:'a1'::jsonb->'tasks') = 7, '7 задач своей игры');
select pg_temp.check((select count(*) from jsonb_array_elements(:'a1'::jsonb->'tasks') x where x->'tests' <> 'null'::jsonb) = 1, 'тесты только у своей проблемы');
select pg_temp.check(problem_reflect(:'p1', '{"rate":{"class":5}}')->>'taskId' = :'t1'::text, 'повторный опросник не меняет проблему');
-- обмен
select pg_temp.check(jsonb_array_length(problem_attempt(:'p1')->'classmates') = 2, 'двое для обмена');
select problem_swap_request(:'p1', (problem_attempt(:'p2')->>'me')::bigint) as sw \gset
select pg_temp.expect_error(format('select problem_swap_request(%L, %s)', :'p1', (problem_attempt(:'p3')->>'me')::bigint), 'swap_pending');
select (problem_attempt(:'p2')->'swaps'->0->>'id')::bigint as sw_id \gset
select pg_temp.check((problem_attempt(:'p2')->'swaps'->0->>'incoming')::boolean, 'второй видит входящий обмен');
select problem_swap_answer(:'p2', :sw_id, true) as a2 \gset
select pg_temp.check((:'a2'::jsonb->>'taskId')::bigint = :t1 and (problem_attempt(:'p1')->>'taskId')::bigint = :t2, 'проблемы обменялись');
-- своя проблема решается, чужая нет
select pg_temp.expect_error(format('select problem_save(%L, %s, %L, %L)', :'p1', :t1, 'x', '{}'), 'problem_not_yours');
select problem_save(:'p1', :t2, 'def f(self): pass', '{"blocks":{}}');
select pg_temp.check(problem_attempt(:'p1')->'solutions'->(:t2)::text->'blocks' = '{"blocks":{}}'::jsonb, 'блоки сохранены');
select classwork_check(:'p1', :t2, 'ok', (select jsonb_agg(jsonb_build_object('output', x->>'output')) from jsonb_array_elements(t->'tests') x)) as ck
  from jsonb_array_elements(problem_attempt(:'p1')->'tasks') t where (t->>'id')::bigint = :t2 \gset
select pg_temp.check((:'ck'::jsonb->>'solved')::boolean, 'проблема решена');
select pg_temp.check(problem_attempt(:'p1')->>'stage' = '3', 'этап 3');
select problem_room(:'p1') as rm \gset
select pg_temp.check(:'rm'::jsonb->'fixes' ? (select t->>'key' from jsonb_array_elements(problem_attempt(:'p1')->'tasks') t where (t->>'id')::bigint = :t2), 'решение попало в сборку игры');
select pg_temp.check((select (x->>'blocks')::int = 1 and (x->>'solved')::int = 0 from jsonb_array_elements(:'rm'::jsonb->'board') x where x->>'room' = :'rm'::jsonb->>'room'), 'в таблице игр: блоками 1, на Python 0');
select pg_temp.expect_error(format('select problem_swap_request(%L, %s)', :'p1', (problem_attempt(:'p3')->>'me')::bigint), 'swap_not_allowed');
-- чат и лайки
select problem_post(:'p1', 'Вот моё решение', :t2) as m1 \gset
select pg_temp.expect_error(format('select problem_post(%L, %L)', :'p1', 'ещё'), 'too_fast');
select pg_temp.expect_error(format('select problem_post(%L, %L)', :'p2', 'привет'), 'problem_not_solved');
select pg_temp.expect_error(format('select problem_like(%L, %s)', :'p1', :m1), 'invalid_request');
select pg_temp.check(problem_room(:'p1')->'messages'->0->'blocks' = '{"blocks":{}}'::jsonb, 'решение приложено к сообщению');
select pg_temp.check(jsonb_array_length(problem_room(:'p1', :m1)->'messages') = 0, 'новых сообщений нет');
-- этап 3: можно чинить другие проблемы своей игры
select (t->>'id')::bigint as t_other from jsonb_array_elements(problem_attempt(:'p1')->'tasks') t where (t->>'id')::bigint <> :t2 limit 1 \gset
select problem_save(:'p1', :t_other, 'x', null);
select pg_temp.check((select count(*) from jsonb_array_elements(problem_attempt(:'p1')->'tasks') x where x->'tests' <> 'null'::jsonb) = 7, 'на этапе 3 открыты тесты всей игры');
-- этап 3: метод вручную на Python
select problem_py_save(:'p1', 'class Player: pass');
select pg_temp.check(problem_attempt(:'p1')->>'pyFile' = 'class Player: pass', 'файл Python сохранён');
select pg_temp.expect_error(format('select problem_py_save(%L, %L)', :'p2', 'x'), 'problem_not_solved');
select jsonb_agg(jsonb_build_object('output', x->>'output')) as good, jsonb_agg(jsonb_build_object('output', 'нет')) as bad
  from jsonb_array_elements(problem_attempt(:'p1')->'tasks') t, jsonb_array_elements(t->'tests') x where (t->>'id')::bigint = :t2 \gset
select pg_temp.check(not (problem_py_check(:'p1', :t2, 'def a(self): pass', :'bad')->>'solved')::boolean, 'Python: неверный вывод не засчитан');
select pg_temp.check(not (problem_room(:'p1')->'pyFixes' ? (select t->>'key' from jsonb_array_elements(problem_attempt(:'p1')->'tasks') t where (t->>'id')::bigint = :t2)), 'нерешённый Python не попал в игру');
select pg_temp.check((problem_py_check(:'p1', :t2, 'def good(self): pass', :'good')->>'solved')::boolean, 'Python: метод решён');
select problem_py_check(:'p1', :t2, 'def worse(self): pass', :'bad');
select problem_room(:'p1') as rm2 \gset
select pg_temp.check((select x->>'code' from jsonb_each(:'rm2'::jsonb->'pyFixes') e(k, x)) = 'def good(self): pass', 'в игре остаётся код, прошедший тесты');
select pg_temp.check((select (x->>'solved')::int from jsonb_array_elements(:'rm2'::jsonb->'board') x where x->>'room' = :'rm2'::jsonb->>'room') = 1, 'в таблице игр на Python 1 из 7');
select pg_temp.check((problem_attempt(:'p1')->'solutions'->(:t2)::text->>'pyChecks')::int = 3, 'считаются проверки Python');
select pg_temp.expect_error(format('select problem_py_check(%L, %s, %L, %L)', :'p1', :t1, 'x', '[]'), 'problem_not_yours');
select problem_py_draft(:'p1', :t2, E'def a(self):\n    return 1');
select pg_temp.check((select x->>'code' from jsonb_each(problem_room(:'p1')->'pyDrafts') e(k, x)) = E'def a(self):\n    return 1', 'черновик виден на общем экране');
select pg_temp.expect_error(format('select problem_py_draft(%L, %s, %L)', :'p2', :t2, 'x'), 'problem_not_solved');
-- учитель
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select problem_overview(:pm_id) as ov \gset
select pg_temp.check(jsonb_array_length(:'ov'::jsonb->'students') = 3 and :'ov'::jsonb->'students'->0->'reflection'->'rate'->>'class' = '5', 'учитель видит учеников и рефлексию');
select pg_temp.check(jsonb_array_length(problem_teacher_room(:pm_id, :'rm'::jsonb->>'room')->'messages') = 1, 'учитель видит чат');
select pg_temp.check((problem_set_bonus(:pm_id, 50)->>'bonus')::int = 50, 'экстра-баллы');
select problem_set_lang(:pm_id, 'en');
select pg_temp.check(problem_overview(:pm_id)->>'lang' = 'en', 'язык урока');
select pg_temp.check(classwork_by_code(problem_overview(:pm_id)->>'code')->>'lang' = 'en', 'язык урока виден ученику');
select copy_classwork(:pm_id, 'PM2')->>'id' as pm2_id \gset
select pg_temp.check(problem_overview(:pm2_id)->>'lang' = 'en', 'копия сохраняет язык урока');
select problem_set_lang(:pm_id, '');
select pg_temp.check(problem_overview(:pm_id)->>'lang' is null, 'язык урока снят');
select problem_assign((problem_attempt(:'p3')->>'me')::bigint, null);
select problem_delete_message(:m1);
reset request.jwt.claim.sub;
set role anon;
select pg_temp.check(problem_attempt(:'p3')->>'stage' = '1', 'учитель вернул ученика на этап 1');
select pg_temp.check(jsonb_array_length(problem_room(:'p1')->'messages') = 0, 'сообщение удалено');
select pg_temp.check((select count(*) from classwork_tasks) = 0, 'ученик не читает таблицы');
reset role;

-- ---------- профиль учителя и «Сообщество» ----------
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.check(my_profile()->>'name' = 'a', 'имя по умолчанию — начало почты');
select pg_temp.expect_error($$ select save_profile('A', 'x', 's', 'm', 'javascript:alert(1)') $$, 'bad_avatar');
select pg_temp.expect_error(format('select save_profile(%L, null, null, null, null)', repeat('x', 81)), 'profile_too_long');
select pg_temp.check(save_profile('Айгуль', 'Учитель информатики', 'Школа 5', 'Информатика', 'data:image/jpeg;base64,AAAA')->>'school' = 'Школа 5', 'профиль сохранён');
select create_exam('Пустой', 'quiz')->>'id' as empty_id \gset
select pg_temp.expect_error(format('select set_exam_shared(%s, true)', :empty_id), 'no_questions');
select set_exam_shared(:exam_id, true, 'Для 7 класса');
select pg_temp.check((select e->>'sharedAt' from jsonb_array_elements(list_exams()) e where (e->>'id')::bigint = :exam_id) is not null, 'опубликованный экзамен отмечен');
-- учитель B видит ленту, ставит лайк и копирует
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.check(community_exams()->0->>'title' = 'Алгебра 7 класс' and community_exams()->0->'author'->>'name' = 'Айгуль'
  and not (community_exams()->0->'author' ? 'email'), 'лента: экзамен и автор без почты');
select pg_temp.check(jsonb_array_length(community_exams('школа 5')) = 1 and jsonb_array_length(community_exams('нет такого')) = 0, 'поиск по школе');
select pg_temp.check(not (shared_exam_preview(:exam_id)->'questions'->0 ? 'correctIndex'), 'в просмотре нет ответов');
select pg_temp.expect_error(format('select shared_exam_preview(%s)', :empty_id), 'not_shared');
select pg_temp.check((toggle_exam_like(:exam_id)->>'liked')::boolean, 'лайк');
select pg_temp.check(not (toggle_exam_like(:exam_id)->>'liked')::boolean, 'лайк снят');
select toggle_exam_like(:exam_id);
select copy_shared_exam(:exam_id)->>'id' as copy_id \gset
select pg_temp.check((select e->>'status' from jsonb_array_elements(list_exams()) e where (e->>'id')::bigint = :copy_id) = 'draft', 'копия — черновик B');
select pg_temp.check(jsonb_array_length(save_exam(:copy_id, 'Алгебра (копия)', (select jsonb_agg(jsonb_build_object('text', q->>'text', 'options', q->'options', 'correctIndex', (q->>'correctIndex')::int)) from jsonb_array_elements(get_exam(:copy_id)->'questions') q))->'questions') = 2, 'копия с ответами, можно править');
select pg_temp.check((community_exams()->0->>'likes')::int = 1 and (community_exams()->0->>'copies')::int = 1 and (community_exams()->0->>'liked')::boolean, 'счётчики');
select pg_temp.check((teacher_public_profile('11111111-1111-1111-1111-111111111111')->>'copies')::int = 1, 'страница учителя');
select pg_temp.expect_error(format('select set_exam_shared(%s, false)', :exam_id), 'not_found');
-- автор снимает с публикации
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select set_exam_shared(:exam_id, false);
select pg_temp.check(community_exams() = '[]'::jsonb, 'снят с публикации');
reset request.jwt.claim.sub;
set role anon;
select pg_temp.expect_error($$ select community_exams() $$, 'unauthorized');
select pg_temp.expect_error($$ select my_profile() $$, 'unauthorized');
reset role;
