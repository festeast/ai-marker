// Проверка: блоки решения учителя и «сломанные» стартовые блоки превращаются Blockly в Python.
// node tools/problem/verify-blocks.js <путь к node_modules с blockly>  → JSON { key: { ref, bug } } в stdout.
const path = require('path');
const fs = require('fs');
const nm = process.argv[2];
global.Blockly = require(path.join(nm, 'blockly'));
global.python = require(path.join(nm, 'blockly/python'));
global.t = (k) => k;
global.LANG = 'ru';
global.window = {};
const root = path.join(__dirname, '..', '..');
eval(fs.readFileSync(path.join(root, 'public/problem-blocks.js'), 'utf8').replace('const ProblemBlocks =', 'global.ProblemBlocks ='));
eval(fs.readFileSync(path.join(root, 'public/problem-games.js'), 'utf8').replace('const PROBLEM_GAMES =', 'global.PROBLEM_GAMES ='));
ProblemBlocks._define();
const sql = fs.readFileSync(path.join(root, 'supabase/schema.sql'), 'utf8');
const set = JSON.parse(sql.split('$psetj$')[1]);
const out = {};
for (const x of set) {
  const p = PROBLEM_GAMES.problems[x.key];
  const ref = JSON.parse(x.reference);
  out[x.key] = { ref: ProblemBlocks.toCode(p, ref.blocks), bug: ProblemBlocks.toCode(p, p.start) };
}
process.stdout.write(JSON.stringify(out));
