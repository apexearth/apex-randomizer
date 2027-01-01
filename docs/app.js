import { LABS, makeCore, encode, decode, cleanSeed, newSeed, DEFAULTS } from './core.js?v=43b2bb47';
const SITE = 'https://apexearth.github.io/apex-randomizer/#';
const $ = id => document.getElementById(id), esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const [CAT, SLOTS] = await Promise.all(['catalog.json?v=43b2bb47', 'slots.json?v=43b2bb47'].map(f => fetch(f).then(r => { if (!r.ok) throw new Error(f); return r.json(); })))
  .catch(() => { $('title').textContent = 'The unit list did not load'; $('intro').textContent = 'Check your connection and reload the page.'; throw new Error('data'); });
const core = makeCore(CAT), LAB = Object.fromEntries(CAT.labs.map(l => [l.id, l])), X = Object.fromEntries(CAT.extra.map(l => [l.id, l]));

const fmt = n => n >= 10000 ? Math.round(n / 1000) + 'k' : n >= 1000 ? Math.round(n).toLocaleString('en-US') : String(Math.round(n));
const x1 = v => Math.round(v * 10) / 10 + '×', r5 = v => Math.round(v / 5) * 5;
const pos = i => `background-size:${CAT.cols * 100}% ${CAT.rows * 100}%;background-position:${i % CAT.cols * 100 / (CAT.cols - 1)}% ${Math.floor(i / CAT.cols) * 100 / (CAT.rows - 1)}%`;
const MV = { air: 'Flies', hover: 'Hovers', sea: 'Sails', bot: 'Walks', tank: 'Drives' }, USED = { air: 'fly', hover: 'hover', sea: 'sail', bot: 'walk', tank: 'drive' };
const POW = { cloak: ['Cloaks', 'can turn invisible for energy'], regen: ['Heals', 'repairs itself'], blast: ['Big blast', 'huge explosion when it dies'], jam: ['Jams radar', 'hides itself and friends from radar'], twin: ['Twin shot', 'fires two weaker shots'], shove: ['Shoves', 'hits knock things back'], learn: ['Grows', 'becomes a next-tier unit after destroying about twice its cost, or is tougher in the last tier'], shield: ['Shield', 'carries its own bubble'], cluster: ['Cluster', 'shells split into fragments'], bounce: ['Bounces', 'shells bounce along the ground'] };
Object.assign(POW, { metal: ['Makes metal', 'also trickles out some metal'] });
const BUB = [POW.shield, ['Wide shield', 'its bubble also covers its neighbours'], ['Dome', 'its bubble covers a whole group'], ['Shield carrier', 'gives up most of its gun for a strong dome over the whole group']], pw = u => u.pow === 'shield' ? BUB[u.bub] : POW[u.pow];
const mix = w => ({ houses: Math.min(100, w * 2), shields: r5(w * 0.25), menus: Math.min(100, r5(w * 1.5)), builders: Math.min(100, r5(w * 1.5)), weapons: w, moves: r5(w * 0.6), powers: r5(w * 0.6), size: Math.min(4, Math.round(10 + w * w * 0.005) / 10), spread: r5(w * 0.8) }), ODD = Object.keys(mix(0));
const PRESETS = [
  ['New but familiar', { ...DEFAULTS, ...mix(20) }], ['Normal units, new labs', { ...DEFAULTS, ...mix(0) }], ['Flying circus', { ...DEFAULTS, ...mix(40), moves: 90 }],
  ['Pocket titans', { ...DEFAULTS, ...mix(25), size: 4, power: 4 }], ['Total chaos', { ...DEFAULTS, ...mix(100), tiers: 5, per: 10, size: 3 }],
];

const keep = { get: () => { try { return JSON.parse(localStorage.getItem('shuffled-labs') || '[]').filter(s => decode(s)); } catch { return []; } }, set: v => { try { localStorage.setItem('shuffled-labs', JSON.stringify(v)); } catch { /* private window */ } } };
let c = { ...DEFAULTS }, hl = null, ex = 1, f = 0, back = [], saved = keep.get(), cameFrom = '', roll, exSeed = newSeed(), done = {};
const strangeOf = () => { let best = 0, bd = 1e9; for (let w = 0; w <= 100; w += 5) { const m = mix(w), d = Math.abs(m.weapons - c.weapons) + Math.abs(m.moves - c.moves) / 0.6 + Math.abs(m.powers - c.powers) / 0.6 + Math.abs(m.size - c.size) / 0.03 + Math.abs(m.spread - c.spread) / 0.8 + (Math.abs(m.menus - c.menus) + Math.abs(m.builders - c.builders)) / 1.5 + Math.abs(m.shields - c.shields) + Math.abs(m.houses - c.houses) / 2; if (d < bd) { bd = d; best = w; } } return best; };

const RANGE = [
  ['Pace', [['pace', 'Pace of the game', 50, 300, 25]]],
  ['Tiers', [['tiers', 'How many tiers', 1, 6, 1], ['power', 'Power jump per tier', 1.5, 8, 0.5]]],
  ['Units', [['weapons', 'Swapped weapons', 0, 100, 5], ['moves', 'Changed movement', 0, 100, 5], ['powers', 'Special powers', 0, 100, 5], ['shields', 'Shield carriers', 0, 100, 5], ['size', 'Looks that lie', 1, 4, 0.1], ['spread', 'Strength spread', 0, 100, 5]]],
  ['Buildings and builders', [['houses', 'Reinvented buildings', 0, 100, 5], ['menus', 'Shuffled build menus', 0, 100, 5], ['builders', 'Odd builders', 0, 100, 5]]],
  ['Factions and labs', [['factions', 'Factions', 1, 3, 1], ['labs', 'Land labs per tier', 1, 2, 1], ['per', 'Units per lab', 4, 12, 1]]],
];
const TICKS = [['mix', 'Mix parts from every faction'], ['fair', 'Price follows strength'], ['legion', 'Use Legion parts'], ['extra', 'Use the Extra Units pack'], ['scav', 'Use the Scavengers pack'], ['air', 'Air labs'], ['water', 'Shipyards'], ['color', 'Odd-coloured shots']];
$('controls').innerHTML = `<div class="row strange" data-row="strange"><div><label for="r-strange">How strange?</label><output id="o-strange"></output></div><input type="range" id="r-strange" min="0" max="100" step="5"><div class="ends"><span>Mostly normal</span><span>Anything goes</span></div><div class="note">Moves the Units and Buildings sliders together.</div></div>`
  + RANGE.map(([h, items]) => `<section><h2>${h}</h2>${items.map(([k, l, a, b, s]) => `<div class="row" data-row="${k}"><div><label for="r-${k}">${l}</label><output id="o-${k}"></output></div><input type="range" id="r-${k}" min="${a}" max="${b}" step="${s}"><div class="note" id="n-${k}" hidden></div></div>`).join('')}</section>`).join('')
  + `<section>${TICKS.map(([k, l]) => `<label class="row tick" data-row="${k}"><input type="checkbox" id="r-${k}"><span>${l}</span></label>`).join('')}<div class="note">Your commander always stays normal. Every builder keeps the essentials, a gun and an anti-air gun.</div></section>`
  + `<section><label for="code"><b>Setup code</b></label><input id="code" class="txt" autocomplete="off" spellcheck="false"><div class="note" id="codeNote">Paste a code or a link here to load that game.</div></section>`;

const NUM = ['no', 'one', 'two', 'three', 'four', 'five', 'six'], many = v => v === 0 ? 'None' : v <= 10 ? 'A few' : v <= 20 ? 'A fifth' : v === 25 ? 'A quarter' : v <= 35 ? 'A third' : v < 65 ? 'About half' : v < 90 ? 'Most' : v < 100 ? 'Nearly all' : 'All', low = s => s[0].toLowerCase() + s.slice(1);
const classX = () => { const v = c.size ** 3; return v < 10 ? Math.round(v * 10) / 10 : Math.round(v); };
const PACE = () => c.pace < 100 ? 'slow' : c.pace === 100 ? 'normal speed' : c.pace <= 150 ? 'quick' : c.pace <= 200 ? 'fast' : 'very fast';
function sentence() {
  const say = (k, pre, txt, post = '') => `${pre}<span class="nb"><button class="say${hl === k || (hl === 'strange' && ODD.includes(k)) ? ' on' : ''}" data-jump="${k}">${txt}</button>${post}</span>`;
  const cheap = Math.round((1 - 100 / c.pace) * 100);
  return [say('pace', 'The game is ', PACE()) + (c.pace === 100 ? ', at normal prices. ' : `: everything costs ${Math.abs(cheap)}% ${cheap > 0 ? 'less' : 'more'} and builds ${cheap > 0 ? 'faster' : 'slower'}. `), say('tiers', 'You get ', NUM[c.tiers] + (c.tiers > 1 ? ' tiers' : ' tier'), c.tiers > 1 ? ',' : '.'), c.tiers > 1 ? say('power', ' each ', c.power + '×') + ' as strong as the last.' : '',
    say('weapons', ' ', many(c.weapons)) + ' of the units carry another unit’s gun, ', say('moves', '', low(many(c.moves))) + ' move in a way they never did before, and ', say('powers', '', low(many(c.powers))) + ' have a special power.', say('shields', ' ', many(c.shields)) + ' are shield carriers.',
    c.size === 1 ? say('size', ' Bodies ', 'stay in their own class', '.') : say('size', ' Bodies can be up to ', classX() + '× stronger or weaker') + ' than usual.', say('spread', ' Units in the same tier are ', c.spread === 0 ? 'evenly matched' : c.spread <= 15 ? 'nearly even' : c.spread <= 40 ? 'a bit uneven' : c.spread <= 75 ? 'very uneven' : 'wildly uneven', ','),
    say('fair', ' and prices ', c.fair ? 'match their strength' : 'don’t warn you', '.'), say('factions', c.factions > 1 ? ' There are ' : ' There is ', NUM[c.factions] + (c.factions > 1 ? ' factions' : ' faction')), say('mix', ' built from ', c.mix ? 'everyone’s parts' : c.factions > 1 ? 'their own parts' : 'its own parts', ','),
    say('labs', ' with ', c.labs > 1 ? 'a bot lab and a vehicle lab' : 'one land lab') + ' a tier,', say('air', ' ', c.air ? 'an air lab' : 'no aircraft'), say('water', ' and ', c.water ? 'a shipyard' : 'no ships', ','), say('per', ' ', c.per + ' units') + ' in each.', say('menus', ' ', many(c.menus)) + ' of what constructors build is swapped for something else, and ', say('builders', '', low(many(c.builders))) + ' of the constructors are odd ones.', say('houses', ' ', many(c.houses)) + ' of the buildings are reinvented, for the economy and for defence.'].join('');
}

const lines = () => { const L = [['Line 1: your setup', `!bset tweakdefs ${btoa(`SL_SETUP = "${encode(c)}"`).replace(/=+$/, '')}`], ...SLOTS.map((s, i) => [`Line ${i + 2}: the mod, part ${i + 1} of ${SLOTS.length}`, `!bset tweakdefs${i + 1} ${s}`])]; if (c.extra || c.scav) L.push([`Line ${L.length + 1}: loads the extra unit packs`, '!bset experimentalextraunits 1']); if (c.legion || c.factions > 2) L.push([`Line ${L.length + 1}: turns Legion on, whose units are in the mix`, '!bset experimentallegionfaction 1']); return L; };
const APEX = 'https://github.com/apexearth/bar-ai/releases/latest';
// The lobby greets everyone who joins with this; $$ starts a new line.
const welcome = () => ['Welcome! This lobby plays Apex Randomizer: the bot, vehicle, air and ship labs build newly invented units' + (c.seed ? '.' : ', different every game.'), (c.seed ? 'See every unit in this game: ' : 'Your commander’s description shows the seed. Type it in here to see every unit: ') + SITE + encode(c), 'Want computer opponents? We recommend the Apex AI, which works out what each new unit is good for. Only the host installs it: ' + APEX];
const labAt = (side, t, l) => LAB[(LABS[side][t] || [])[l] || (l > 1 ? LABS[side][1][l] : LABS[side][2][0])], labPic = (side, t, l) => labAt(side, t, l)?.i ?? 0;
const labName = l => l ? ['', 'Vehicle Lab', 'Air Lab', 'Shipyard'][l] : c.labs > 1 ? 'Bot Lab' : 'Land Lab', usual = (side, t, l) => LAB[LABS[side][Math.min(t, 1)][l]]?.help || [];

let timer = 0;
function draw(soon) {
  const known = !!c.seed, code = encode(c), n = c.tiers, P = core.prices(c);
  f = Math.min(f, c.factions - 1);
  roll = core.roll({ ...c, seed: known ? c.seed : 'maybe-' + ex });
  $('sentence').innerHTML = sentence();
  $('presets').innerHTML = PRESETS.map(([name, p], i) => `<button class="preset${Object.keys(p).every(k => k === 'seed' || p[k] === c[k]) ? ' on' : ''}" data-preset="${i}">${name}</button>`).join('');
  $('savedLine').hidden = !saved.length;
  $('saved').innerHTML = saved.map((s, i) => `<button class="preset${s === code ? ' on' : ''}" data-saved="${i}">${esc(decode(s).seed)}</button>`).join('');
  const sw = strangeOf(), show = { strange: sw === 0 ? 'Normal' : sw <= 20 ? 'A little' : sw <= 45 ? 'Quite' : sw <= 70 ? 'Very' : sw < 100 ? 'Wild' : 'Total chaos', tiers: n, power: c.power + '×', size: c.size === 1 ? 'None' : 'up to ' + classX() + '×', factions: c.factions, labs: c.labs, per: c.per, pace: c.pace / 100 + '×' };
  for (const k of ['strange', ...RANGE.flatMap(r => r[1].map(i => i[0]))]) { const v = k === 'strange' ? sw : c[k], el = $('r-' + k); if (el.value !== String(v)) el.value = v; const t = String(show[k] ?? v + '%'); $('o-' + k).textContent = t; el.setAttribute('aria-valuetext', t); }
  for (const [k] of TICKS) $('r-' + k).checked = c[k] || (k === 'legion' && c.factions > 2);
  $('r-legion').disabled = c.factions > 2;
  document.querySelectorAll('[data-row]').forEach(e => e.classList.toggle('on', e.dataset.row === hl));
  const note = (k, t) => { $('n-' + k).hidden = !t; $('n-' + k).textContent = t; };
  const pm = v => core.paced(c, v);
  note('pace', 'Cheaper, quicker to build. Changes units, labs and buildings, not your commander.');
  note('power', `Average unit: ${fmt(pm(P[0]))} metal in tier 1` + (n > 1 ? `, ${fmt(pm(P[n - 1]))} in tier ${n}.` : '.') + (P[n - 1] > 60000 ? ' Few games last long enough to build that.' : ''));
  note('size', c.size > 1.5 ? 'Small-looking units can be very strong, and big ones weak.' : 'Small units are weak and big ones strong, as you would expect.');
  note('per', `${c.factions * n * core.kinds(c).length * c.per} units in this game.`);
  note('factions', c.factions === 2 ? 'Armada players get the first, Cortex the second.' : c.factions === 3 ? 'Armada, Cortex and Legion players each get one.' : 'Everyone builds the same units.');
  if (document.activeElement !== $('code')) $('code').value = code;
  if (document.activeElement !== $('seed')) $('seed').value = c.seed;
  $('newSeed').textContent = known ? 'New seed' : 'Pick a seed'; $('seedMore').hidden = !known; $('undo').disabled = !back.length;
  $('other').hidden = known; $('save').hidden = !known; const isSaved = saved.includes(code); $('save').textContent = isSaved ? 'Remove from saved' : 'Save this game';
  const link = known && cameFrom === code;
  $('title').textContent = link ? 'Every unit in this game' : known ? 'What this seed gives you' : 'What you might see';
  $('intro').textContent = link ? `This link is for seed ${c.seed}. These are exactly the units in that game, for every faction. Hover over one or tap it for its stats.` : known ? `Everyone who plays seed ${c.seed} with this setup gets exactly these units. Hover over one or tap it for its stats.` : 'These are only maybes. Your units are rolled when the game starts, and nobody knows them until then. Hover over one or tap it to see what its stats could look like.';
  $('main').className = known ? 'sure' : 'maybe';
  $('facs').hidden = c.factions < 2;
  $('facs').innerHTML = roll.factions.map((F, i) => `<button class="tab${i === f ? ' on' : ''}" data-fac="${i}" aria-pressed="${i === f}">${known ? esc(F.name) : 'Faction ' + (i + 1)}</button>`).join('');
  $('tree').innerHTML = tree(known);
  $('demoSeed').textContent = known ? c.seed : exSeed; const dc = encode({ ...c, seed: known ? c.seed : exSeed }); $('demoLink').textContent = SITE.replace('https://', '') + dc; $('demoLink').href = '#' + dc;
  $('welcome').innerHTML = welcome().map(t => `<div>${esc(t).replace(/https:\S+/, u => `<a href="${u}" target="_blank" rel="noopener">${u}</a>`)}</div>`).join('');
  $('lines').innerHTML = lines().map(([l, text], i) => `<li><button class="btn${done[i] === text ? ' done' : ''}" data-line="${i}">${done[i] === text ? 'Copied' : 'Copy line ' + (i + 1)}</button><span>${l.replace(/^Line \d+: /, '')}${i ? '' : ` <code>${esc(code)}</code>`}</span></li>`).join('');
  hideTip();
  try { history.replaceState(null, '', '#' + code); } catch { /* opened from a file */ }
  clearTimeout(timer); timer = setTimeout(facts, soon ? 120 : 0);
}
function facts() {
  const o = core.odds(c);
  $('facts').innerHTML = [[o.fly + '%', 'move in a new way'], [o.gun + '%', 'carry another unit’s gun'], [o.pow + '%', 'have a special power'], [o.plain + '%', 'are normal units you know'], [x1(o.gap), 'best against worst in a lab']].map(([v, k]) => `<div><b>${v}</b>${k}</div>`).join('');
}
// Bars on each unit. Half a bar is the middle unit of its tier, a full one is double that or more.
const BARS = [['Metal', u => u.metal, 1], ['Energy', u => u.energy, 1], ['Health', u => u.hp], ['Damage', u => u.dps], ['Range', u => u.gun.w === 'Bomb' ? 0 : u.rng], ['Speed', u => u.sp]];
function barsOf(T) {
  const mid = BARS.map(([, v]) => { const a = T.labs.flatMap(L => L.units).map(v).filter(x => x > 0).sort((x, y) => x - y); return a[a.length >> 1] || 1; });
  return u => '<span class="bars" aria-hidden="true">' + BARS.map(([n, v, cost], i) => `<span>${n === 'Damage' && u.gun.w === 'Stun' ? 'Stun' : n}</span><i><b${cost ? ' class="cost"' : ''} style="width:${Math.round(Math.min(1, v(u) / mid[i] / 2) * 100)}%"></b></i>`).join('') + '</span>';
}
// Every reinvented building this faction can make, next to the normal one.
const house = id => core.house(roll.cfg, id), pct = (v, w) => { const d = Math.round((v / w - 1) * 100); return d === 0 ? 'same' : (d > 0 ? '+' : '−') + Math.abs(d) + '%'; };
const MAKES = { m: ['Metal made', 1], c: ['Energy turned into metal', 1], s: ['Stores', 1], n: ['Build speed', 1], e: ['Energy made', 1], r: ['Reach', 0], u: ['Reach', 0] };
function changes(u) {
  const b = u.b, L = [['Metal', fmt(u.metal), pct(u.metal, core.paced(c, b.m)), 1], ['Energy', fmt(u.energy), pct(u.energy, core.paced(c, b.e || 1)), 1]], M = MAKES[b.j];
  if (M) { const by = M[1] ? u.q : u.rng; L.push([M[0], b.id.endsWith('win') ? (u.q > 100 ? '+' + Math.round(12 * (u.q - 100) / 100) : 'wind') : M[1] ? (b.id.endsWith('tide') || !u.out || b.j === 'm' ? x1(by / 100) : fmt(u.out)) : fmt(u.r), by === 100 ? 'same' : pct(by, 100)]); }
  if (b.j === 'n') L.push(['Reach', Math.round(u.r), pct(u.rng, 100)]);
  if (b.j === 'c') L.push(['Metal for its energy', x1(u.eff / 100), pct(u.eff, 100)]);
  if (u.gun) L.push(['Damage a second', u.gun.w === 'Stun' ? 'stuns' : fmt(u.dps), u.gun.w === 'Stun' ? '' : pct(u.dps, b.dps)], ['Range', u.r, pct(u.r, b.r)]);
  L.push(['Health', fmt(u.hp), pct(u.hp, b.hp)]);
  return L;
}
function town(F, side, known) {
  const ids = new Set(); for (const T of F.tiers) for (const L of T.labs) for (const x of core.builder(roll.cfg, f, T.t, L.l, side).menu) ids.add(x.b.id);
  const all = CAT.builds.filter(b => ids.has(b.id)).map(b => house(b.id)).filter(u => u.odd);
  if (!all.length) return '';
  const card = u => `<button class="unit" data-house="${u.b.id}"><span class="shot"><span class="u" style="${pos(u.b.i)}"></span>${u.gun && u.gun !== u.b ? `<span class="u gun" style="${pos(u.gun.i)}"></span>` : ''}${u.pow ? `<span class="tag pow">${pw(u)[0]}</span>` : ''}</span><span class="nm">${esc(core.houseName(u))}</span><span class="diffs">${changes(u).filter(r => r[2] && r[2] !== 'same' && r[0] !== 'Energy').slice(0, 4).map(([k, , d, cost]) => `<span>${cost ? 'Cost' : k.replace(' a second', '').replace('Energy turned into metal', 'Converts').replace('Metal for its energy', 'Thrift').replace(' made', '')}</span><b${cost ? ' class="pay"' : ''}>${d}</b>`).join('')}</span></button>`;
  const part = (h, js) => { const a = all.filter(u => js.includes(u.b.j)).sort((x, y) => x.b.t - y.b.t || x.b.m - y.b.m); return a.length ? `<h4>${h}</h4><div class="units">${a.map(card).join('')}</div>` : ''; };
  return `<section class="tier"><div><h3>Buildings</h3><p class="note">${known ? 'These buildings are' : 'Buildings that might be'} different from the normal game. Every other one is as you know it.</p></div>` + part('Economy', 'ecmsn') + part('Defence', 'gat') + part('Everything else', 'ruw') + '</section>';
}
function houseTip(el) {
  const k = 'house' + el.dataset.house; if (tipKey === k) return; hideTip(); tipKey = k; el.classList.add('on'); el.setAttribute('aria-describedby', 'tip');
  const u = house(el.dataset.house), b = u.b;
  $('tip').innerHTML = `<h3>${esc(core.houseName(u))}</h3><div class="dim">Tier ${b.t} building</div>` + (u.gun ? `<div><b>${u.gun.w} weapon</b>, ${u.gun === b ? 'its own' : 'taken from ' + esc(u.gun.n)}</div>` : '') + (u.pow ? `<div><b>${pw(u)[0]}</b>, ${pw(u)[1]}</div>` : '')
    + `<table>${changes(u).map(([k2, v, d]) => `<tr><th>${k2}</th><td>${v}</td><td>${d}</td></tr>`).join('')}</table><div class="dim">${c.seed ? '' : 'Just an example, not a promise. '}Changes are against the normal ${esc(b.n)}.</div>`;
  place(el);
}
// The constructor that comes out of each lab, and the changes to its menu.
const tile = u => `<button class="unit" data-con="${u.t}.${u.l}"><span class="shot"><span class="u" style="${pos(u.body.i)}"></span>${u.mv !== u.body.mv ? `<span class="tag">${MV[u.mv]}</span>` : ''}${u.pow ? `<span class="tag pow">${pw(u)[0]}</span>` : ''}</span><span class="nm">${esc(core.conName(u).replace(/^Tier \d+ /, ''))}</span></button>`;
function crew(T, side, known) {
  return `<div class="crew"><h4>${known ? 'Constructors' : 'What the constructors might be'}</h4><div class="cons">` + T.labs.map(L => {
    const u = core.builder(roll.cfg, f, T.t, L.l, side), news = u.menu.filter(x => x.was), gone = [...new Set(news.map(x => x.was.n))].filter(n => !news.some(x => x.b.n === n));
    return `<div class="con">${tile(u)}<div><b>From the ${labName(L.l)}</b> ${news.length ? 'can also build:' : 'builds its normal menu.'}<div class="news">`
      + news.map(x => `<span class="new" title="${fmt(house(x.b.id).metal)} metal, instead of the ${esc(x.was.n)}"><span class="u" style="${pos(x.b.i)}"></span>${esc(core.houseName(house(x.b.id)))}</span>`).join('') + '</div>' + (gone.length ? `<div class="note">But not: ${esc(gone.join(', '))}.</div>` : '') + '</div></div>'; }).join('') + '</div></div>';
}
function tree(known) {
  const side = ['arm', 'cor', 'leg'][f], F = roll.factions[f];
  return F.tiers.map((T, i) => { const who = X[side + (i ? i > 1 ? 'ack' : 'ck' : 'com')] || X.armcom, bars = barsOf(T);
    return `<section class="tier"><div class="who"><span class="u" role="img" aria-label="${i ? 'Constructor' : 'Commander'}" style="${pos(who.i)}"></span><div><h3>Tier ${i + 1}</h3>${i ? 'Tier ' + i + ' constructors' : 'Your commander'} can build ${T.labs.length > 1 ? 'these labs' : 'this lab'}. Units cost around ${fmt(T.price)} metal.</div></div><div class="labs">`
      + T.labs.map(L => `<div class="lab"><div><span class="u pic" style="${pos(labPic(side, i, L.l))}"></span>${labName(L.l)} ${known ? 'builds' : 'might build'}</div><div class="units">`
        + L.units.map(u => `<button class="unit" data-key="${u.key}"><span class="shot"><span class="u" style="${pos(u.body.i)}"></span>${u.gun !== u.body ? `<span class="u gun" style="${pos(u.gun.i)}"></span>` : ''}${u.mv !== u.body.mv ? `<span class="tag">${MV[u.mv]}</span>` : ''}${u.pow ? `<span class="tag pow">${pw(u)[0]}</span>` : ''}</span><span class="nm">${esc(core.name(u))}</span>${bars(u)}</button>`).join('') + '</div>' + (usual(side, i, L.l).length ? `<p class="note">Also, as usual: ${esc(usual(side, i, L.l).join(', '))}.</p>` : '') + '</div>').join('') + '</div>' + crew(T, side, known) + '</section>'; }).join('') + town(F, side, known);
}

let tipKey = '', pinned = false;
function hideTip() { tipKey = ''; pinned = false; $('tip').hidden = true; document.querySelectorAll('.unit.on').forEach(e => { e.classList.remove('on'); e.removeAttribute('aria-describedby'); }); }
function conTip(el) {
  const k = 'con' + el.dataset.con; if (tipKey === k) return; hideTip(); tipKey = k; el.classList.add('on'); el.setAttribute('aria-describedby', 'tip');
  const [t, l] = el.dataset.con.split('.').map(Number), u = core.builder(roll.cfg, f, t, l, ['arm', 'cor', 'leg'][f]), m = t > 1 ? 2 ** (t - 1) : 1, o = u.own;
  const diff = (v, w) => { const d = Math.round((v / w - 1) * 100); return d === 0 ? 'same' : d > 200 ? x1(v / w) : (d > 0 ? '+' : '−') + Math.abs(d) + '%'; };
  const rows = [['Build speed', u.wt, diff(u.wt, o.wt * m)], ['Metal', fmt(u.metal), diff(u.metal, core.paced(c, o.m * m))], ['Energy', fmt(u.energy), diff(u.energy, core.paced(c, o.e * m))], ['Health', fmt(u.hp), diff(u.hp, o.hp * m)], ['Speed', u.sp, diff(u.sp, o.sp)]];
  $('tip').innerHTML = `<h3>${esc(core.conName(u))}</h3><div class="dim">Builds tier ${t + 1} buildings and labs</div><div><b>${esc(u.body.n)} body</b>${u.body === o ? ', the usual one' : ''}</div><div><b>${MV[u.mv]}</b>, ${u.mv === u.body.mv ? 'as normal' : 'used to ' + USED[u.body.mv]}</div>` + (u.pow ? `<div><b>${pw(u)[0]}</b>, ${pw(u)[1]}</div>` : '')
    + `<table>${rows.map(([k, v, d]) => `<tr><th>${k}</th><td>${v}</td><td>${d}</td></tr>`).join('')}</table><div class="dim">${c.seed ? '' : 'Just an example, not a promise. '}Changes are against the normal ${esc(o.n)}${m > 1 ? ' of this tier' : ''}.</div>`;
  place(el);
}
function showTip(el) {
  if (el.dataset.con) return conTip(el);
  if (el.dataset.house) return houseTip(el);
  if (tipKey === el.dataset.key) return; hideTip(); tipKey = el.dataset.key; el.classList.add('on'); el.setAttribute('aria-describedby', 'tip');
  const [a, t, l, i] = tipKey.split('.').map(Number), u = roll.factions[a].tiers[t].labs.find(L => L.l === l).units[i], b = u.body, luck = Math.round((u.L - 1) * 100);
  const diff = (v, w) => { const d = Math.round((v / w - 1) * 100); return d === 0 ? 'same' : d > 200 ? x1(v / w) : (d > 0 ? '+' : '−') + Math.abs(d) + '%'; };
  const stats = [['Metal', fmt(u.metal), diff(u.metal, core.paced(c, b.m))], ['Energy', fmt(u.energy), diff(u.energy, core.paced(c, b.e))], ['Health', fmt(u.hp), diff(u.hp, b.hp)], ['Damage a second', u.gun.w === 'Stun' ? 'stuns' : fmt(u.dps), u.gun.w === 'Stun' || b.w === 'Stun' ? '' : diff(u.dps, b.dps)], ['Range', u.gun.w === 'Bomb' ? 'overhead' : u.rng, u.gun.w === 'Bomb' ? '' : diff(u.rng, b.r)], ['Speed', Math.round(u.sp), diff(u.sp, b.sp)]];
  $('tip').innerHTML = `<h3>${esc(core.name(u))}</h3><div class="dim">Tier ${t + 1}${u.gun.aa ? ', shoots only aircraft' : ''}</div><div><b>${esc(b.n)} body</b>, ${u.k === 100 ? 'at its usual price level' : 'made ' + x1(u.k / 100) + ' as dear as usual'}</div><div><b>${u.gun.w} weapon</b>, ${u.gun === b ? 'its own' : 'taken from ' + esc(u.gun.n)}</div><div><b>${MV[u.mv]}</b>, ${u.mv === b.mv ? 'as normal' : 'used to ' + USED[b.mv]}</div>`
    + (u.pow ? `<div><b>${pw(u)[0]}</b>, ${pw(u)[1]}</div>` : '') + `<div><b>${luck > 0 ? '+' : ''}${luck}% strength</b>, ${Math.abs(luck) < 4 ? 'average for its tier' : luck > 0 ? 'strong for its tier' : 'weak for its tier'}</div>`
    + `<table>${stats.map(([k, v, d]) => `<tr><th>${k}</th><td>${v}</td><td>${d}</td></tr>`).join('')}</table><div class="dim">${c.seed ? '' : 'Just an example, not a promise. '}Changes are against the normal ${esc(b.n)}.</div>`;
  place(el);
}
function place(el) {
  const tip = $('tip'); tip.hidden = false; const q = el.getBoundingClientRect(), w = tip.offsetWidth, h = tip.offsetHeight, H = innerHeight;
  tip.style.left = Math.max(8, Math.min(q.left, document.documentElement.clientWidth - w - 8)) + 'px';
  tip.style.top = Math.max(8, Math.min(q.bottom + h + 6 > H && q.top > H - q.bottom ? q.top - h - 6 : q.bottom + 6, H - h - 8)) + 'px';
}
const tree$ = $('tree'), unitOf = e => e.target.closest?.('.unit');
tree$.addEventListener('pointerover', e => { const u = unitOf(e); if (u && e.pointerType === 'mouse') showTip(u); });
tree$.addEventListener('pointerout', e => { const u = unitOf(e); if (u && e.pointerType === 'mouse' && !u.contains(e.relatedTarget)) hideTip(); });
tree$.addEventListener('focusin', e => { const u = unitOf(e); if (u && u.matches(':focus-visible')) showTip(u); });
tree$.addEventListener('focusout', hideTip);
addEventListener('scroll', () => { if (tipKey) hideTip(); }, { passive: true });
addEventListener('keydown', e => { if (e.key === 'Escape') hideTip(); });

async function copy(text, el, label) {
  let ok = true;
  try { await navigator.clipboard.writeText(text); } catch { const t = document.createElement('textarea'); t.value = text; document.body.append(t); t.select(); ok = document.execCommand('copy'); t.remove(); }
  $('live').textContent = ok ? 'Copied' : 'Copying was blocked'; el.textContent = ok ? 'Copied' : 'Copying was blocked';
  if (label) setTimeout(() => { el.textContent = label; }, 1800);
  return ok;
}
const set = (p, k = null, soon) => { Object.assign(c, p); hl = k; draw(soon); };
const load = d => { back = []; c = { ...DEFAULTS, ...d }; hl = null; draw(); };
const DO = {
  newSeed() { if (c.seed) back = back.concat(c.seed).slice(-30); set({ seed: newSeed() }); },
  undo() { if (back.length) set({ seed: back.pop() }); }, hide() { set({ seed: '' }); }, other() { ex++; draw(); },
  save() { const k = encode(c); saved = saved.includes(k) ? saved.filter(s => s !== k) : saved.concat(k).slice(-40); keep.set(saved); draw(); },
  copyLink(el) { copy(SITE + encode(c), el, 'Copy link'); }, copyWelcome(el) { copy('$welcome-message ' + welcome().join('$$'), el, 'Copy welcome message'); }, toPlay(el, e) { e.preventDefault(); $('play').scrollIntoView({ behavior: 'smooth' }); },
};
document.addEventListener('click', async e => {
  const el = e.target.closest('button,a'); if (!el) { if (tipKey) hideTip(); return; }
  const d = el.dataset;
  if (d.do) DO[d.do](el, e);
  else if (d.key || d.con || d.house) { if (tipKey === (d.key || (d.con ? 'con' + d.con : 'house' + d.house)) && pinned) hideTip(); else { showTip(el); pinned = true; } }
  else if (d.preset) set({ ...PRESETS[d.preset][1], seed: c.seed });
  else if (d.saved) load(decode(saved[d.saved]));
  else if (d.fac) { f = +d.fac; draw(); tree$.parentNode.querySelector(`[data-fac="${f}"]`)?.focus({ preventScroll: true }); }
  else if (d.jump) { hl = d.jump; draw(); const r = $('r-' + hl); r.focus({ preventScroll: true }); r.scrollIntoView({ block: 'nearest', behavior: 'smooth' }); }
  else if (d.line) { const t = lines()[d.line][1]; if (await copy(t, el)) { done[d.line] = t; el.classList.add('done'); } }
});
$('controls').addEventListener('input', e => {
  const k = e.target.id.replace(/^r-/, '');
  if (e.target.type === 'range') set(k === 'strange' ? mix(+e.target.value) : { [k]: +e.target.value }, k, true);
  else if (e.target.type === 'checkbox') set({ [k]: e.target.checked }, k);
  else if (e.target.id === 'code') { const d = decode(e.target.value), v = e.target.value.trim(); $('codeNote').textContent = d ? 'Loaded.' : v ? 'That isn’t an Apex Randomizer code.' : 'Paste a code or a link here to load that game.'; if (d) { cameFrom = encode({ ...DEFAULTS, ...d }); load(d); } }
});
$('seed').addEventListener('input', e => set({ seed: cleanSeed(e.target.value) }, null, true));
$('seed').addEventListener('blur', () => { $('seed').value = c.seed; }); $('code').addEventListener('blur', () => { $('code').value = encode(c); });
const fromHash = () => { const d = decode(location.hash); if (!d) return false; const k = encode({ ...DEFAULTS, ...d }); if (k === encode(c) && roll) return true; cameFrom = d.seed ? k : ''; load(d); return true; };
addEventListener('hashchange', () => { if (fromHash()) scrollTo(0, 0); });
$('off').textContent = ['', 1, 2, 3, 4, 5].map(i => `!bset tweakdefs${i} 0`).join('\n') + '\n$welcome-message';
if (!fromHash()) draw();
