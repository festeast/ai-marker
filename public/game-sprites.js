// Встроенные пиксельные картинки (спрайты) для игр учеников. Общие для потока игры (game-worker.js)
// и страницы (панель «Спрайты» справа от редактора). Картинка 8×8 точек, у спрайт-листа — несколько кадров.
// Имя спрайта ученик пишет в коде: Entity(x, y, image="slime"), screen.image("heart", x, y, 16, 16).
const GAME_SPRITES = (() => {
  const HERO_TOP = ['..hhhh..', '.hhhhhh.', '.hwkhwk.', '.hhhhhh.', 'abbbbbba', '.bbbbbb.'];
  const LEGS = [['..l..l..', '..l..l..'], ['.l....l.', 'l......l'], ['..l..l..', '..l..l..'], ['..ll.ll.', '..l..l..']];
  const HERO_PAL = { h: '#4cc9f0', w: '#ffffff', k: '#0b1020', b: '#3a86ff', a: '#4cc9f0', l: '#1d3557' };
  const SK_PAL = { s: '#e9ecef', k: '#0b1020', d: '#adb5bd' };
  const SK_TOP = ['..sss...', '.skskk..', '.sssss..', '..s.s...', '.sdsds..', '..sss...'];
  return {
    hero: { pal: HERO_PAL, frames: [HERO_TOP.concat(LEGS[0])] },
    hero_walk: { pal: HERO_PAL, frames: LEGS.map((l) => HERO_TOP.concat(l)) },
    enemy: { pal: { r: '#ff4d6d', w: '#ffffff', k: '#0b1020' }, frames: [['........', '..rrrr..', '.rrrrrr.', 'rrwkrwkr', 'rrrrrrrr', 'rrrrrrrr', '.rrrrrr.', '........']] },
    slime: { pal: { g: '#80ed99', d: '#38b000', w: '#ffffff', k: '#0b1020' }, frames: [
      ['........', '........', '...gg...', '..gggg..', '.gwkgwk.', '.gggggg.', 'gggggggg', 'dddddddd'],
      ['........', '........', '........', '..gggg..', '.gwkgwk.', 'gggggggg', 'gggggggg', 'dddddddd']] },
    skeleton: { pal: SK_PAL, frames: [SK_TOP.concat(['..s.s...', '.s...s..']), SK_TOP.concat(['..s.s...', '..s.s...'])] },
    ghost: { pal: { w: '#e0fbfc', k: '#0b1020', b: '#98c1d9' }, frames: [['..wwww..', '.wwwwww.', '.wkwwkw.', '.wwwwww.', '.wwwwww.', '.wwwwww.', '.wbwwbw.', '.w.ww.w.']] },
    boss: { pal: { p: '#9d4edd', d: '#5a189a', y: '#ffd60a', k: '#0b1020' }, frames: [['y.y..y.y', 'yyyyyyyy', '.pppppp.', 'ppykpykp', 'pppppppp', 'pdpppppd', '.pdddddp', '.pp..pp.']] },
    coin: { pal: { g: '#ffd166', h: '#fff3b0' }, frames: [['..gggg..', '.gggggg.', 'ggghhggg', 'ggghhggg', 'gggggggg', 'gggggggg', '.gggggg.', '..gggg..']] },
    gem: { pal: { c: '#4cc9f0', l: '#caf0f8', d: '#0077b6' }, frames: [['........', '..cccc..', '.clcccc.', 'cclccccc', '.cccccd.', '..cccd..', '...cd...', '........']] },
    potion: { pal: { g: '#adb5bd', r: '#ef233c', l: '#ff8fa3' }, frames: [['...gg...', '...gg...', '..gggg..', '.rrrrrr.', 'rlrrrrrr', 'rlrrrrrr', 'rrrrrrrr', '.rrrrrr.']] },
    heart: { pal: { r: '#ef233c', l: '#ff8fa3' }, frames: [['........', '.rr..rr.', 'rlrrrrrr', 'rrrrrrrr', 'rrrrrrrr', '.rrrrrr.', '..rrrr..', '...rr...']] },
    sword: { pal: { s: '#dee2e6', d: '#adb5bd', b: '#8d5524', y: '#ffd166' }, frames: [['......sd', '.....sd.', '....sd..', '...sd...', 'y.sd....', '.yy.....', '.by.....', 'b..y....']] },
    shield: { pal: { b: '#3a86ff', d: '#1d3557', y: '#ffd166' }, frames: [['yyyyyyyy', 'ybbbbbby', 'ybbyybby', 'ybyyyyby', 'ybbyybby', '.ybbbby.', '..ybby..', '...yy...']] },
    key: { pal: { y: '#ffd166', d: '#b08900' }, frames: [['........', '.yyy....', 'y...y...', 'y...yyyy', '.yyy..yd', '......y.', '........', '........']] },
    trap: { pal: { s: '#adb5bd', k: '#343a40' }, frames: [['........', '........', '........', '.s..s..s', '.s..s..s', 'sss.sss.', 'kkkkkkkk', 'kkkkkkkk']] },
    chest: { pal: { b: '#8d5524', d: '#5c3a12', y: '#ffd166' }, frames: [['........', '.bbbbbb.', 'bddddddb', 'bbbbbbbb', 'yyyyyyyy', 'bbbyybbb', 'bbbbbbbb', 'dddddddd']] },
    door: { pal: { b: '#8d5524', d: '#5c3a12', y: '#ffd166' }, frames: [['.dddddd.', 'dbbbbbbd', 'dbbdbbbd', 'dbbdbbbd', 'dbbbbbyd', 'dbbdbbbd', 'dbbdbbbd', 'dbbbbbbd']] },
    wall: { pal: { k: '#5c6b8a', m: '#1b263b' }, frames: [['kkkkkkkm', 'kkkkkkkm', 'mmmmmmmm', 'kkmkkkkk', 'kkmkkkkk', 'mmmmmmmm', 'kkkkkkkm', 'kkkkkkkm']] },
    floor: { pal: { f: '#2b2d42', g: '#3d405b' }, frames: [['ffffffff', 'fgffffff', 'ffffffgf', 'ffffffff', 'fffgffff', 'ffffffff', 'gfffffgf', 'ffffffff']] },
    tree: { pal: { g: '#2d6a4f', l: '#52b788', b: '#8d5524' }, frames: [['..gggg..', '.gglggg.', 'gglggggg', 'gggggglg', '.gggggg.', '...bb...', '...bb...', '..bbbb..']] },
    fire: { pal: { r: '#ef233c', o: '#fb8500', y: '#ffd166' }, frames: [
      ['...r....', '..rr..r.', '..ror.r.', '.rooorr.', '.royyor.', 'rroyyorr', '.rooyor.', '..rrrr..'],
      ['....r...', '.r..rr..', '.r.ror..', '.rrooor.', '.royyor.', 'rroyyorr', '.royoor.', '..rrrr..']] },
    // Казахские национальные игры (проект хакатона «Steppe Games»)
    batyr: { pal: { w: '#f8f9fa', k: '#212529', s: '#e0ac69', r: '#c1121f', y: '#ffd166' }, frames: [
      ['...ww...', '..wwww..', '.kkkkkk.', '..sksk..', '.rrrrrr.', 'yrrrrrry', '.rr..rr.', '.kk..kk.']] },
    aksakal: { pal: { p: '#5a189a', s: '#e0ac69', k: '#212529', w: '#f8f9fa', g: '#2d6a4f', b: '#5c3a12' }, frames: [
      ['..pppp..', '..ssss..', '..sksk..', '..wwww..', '.gwwwwg.', '.gggggg.', '.gggggg.', '..b..b..']] },
    palvan: { pal: { k: '#212529', s: '#e0ac69', b: '#1d4ed8', y: '#ffd166', d: '#343a40' }, frames: [
      ['..kkkk..', '..ssss..', '..sksk..', 'ssbbbbss', 's.bbbb.s', '..yyyy..', '..dd.dd.', '..kk.kk.'],
      ['..kkkk..', '..ssss..', '..sksk..', '.sbbbbs.', '.sbbbbs.', '..yyyy..', '.dd..dd.', '.kk..kk.']] },
    rider: { pal: { s: '#e0ac69', r: '#2a9d8f', h: '#8d5524', k: '#212529' }, frames: [
      ['....ss..', '....rr..', '...rrr.h', '.hhhhhhh', 'hhhhhhh.', 'khhhhh..', '.h.h.h..', '.h...h..'],
      ['....ss..', '....rr..', '...rrr.h', '.hhhhhhh', 'hhhhhhh.', 'khhhhh..', 'h..h..h.', '..h...h.']] },
    asyk: { pal: { c: '#f1e3c6', d: '#c9a66b' }, frames: [
      ['........', '..cccc..', '.cddddc.', 'cddccddc', 'cddccddc', '.cddddc.', '..cccc..', '........']] },
    dastarkhan: { pal: { y: '#e9a23b', r: '#c1121f', w: '#ffd166', b: '#5c3a12' }, frames: [
      ['........', '..y.y.y.', '.yyyyyy.', 'rrrrrrrr', 'rwrwrwrw', 'rrrrrrrr', '.b....b.', '.b....b.']] },
    yurt: { pal: { w: '#f8f9fa', r: '#c1121f', d: '#8d5524' }, frames: [
      ['...ww...', '..wwww..', '.wwwwww.', 'rwrwrwrw', 'wwwwwwww', 'wwwddwww', 'wwwddwww', 'wwwddwww']] },
    stone: { pal: { g: '#adb5bd', l: '#dee2e6', d: '#6c757d' }, frames: [
      ['........', '........', '...gg...', '..gggg..', '.gglggg.', 'gggggggd', 'gggggddd', '.dddddd.']] },
    ornament: { pal: { b: '#1d3557', y: '#ffd166' }, frames: [
      ['bbbbbbbb', 'byybbyyb', 'bbyyyybb', 'bbbyybbb', 'bbbyybbb', 'bbyyyybb', 'byybbyyb', 'bbbbbbbb']] },
    steppe: { pal: { f: '#4a5d23', g: '#6b8e23', y: '#dda15e' }, frames: [
      ['ffffffff', 'fgffffyf', 'ffffffff', 'fffgffff', 'ffffffff', 'gfffffgf', 'fffyffff', 'ffffffff']] },
  };
})();

// Лист кадров на холсте: одна строка, кадры 8×8 слева направо.
function makeSpriteSheet(def, mkCanvas) {
  const n = def.frames.length;
  const c = mkCanvas(8 * n, 8);
  const x = c.getContext('2d');
  def.frames.forEach((rows, f) => rows.forEach((row, y) => [...row].forEach((ch, xx) => {
    const col = def.pal[ch];
    if (col) { x.fillStyle = col; x.fillRect(f * 8 + xx, y, 1, 1); }
  })));
  return { img: c, fw: 8, fh: 8, cols: n, frames: n };
}
