// The roll. src/core.lua is the same thing for the game, and test/same.mjs compares the two.
// The game's Lua has 24-bit numbers, so every choice uses whole numbers below 2^23. Only stats use fractions.
// How far a body can be moved out of its own class: the grade, and what it does to price and strength (percent).
// Units are never drawn bigger or smaller: that needs a program on every player's computer.
export const SIZES = [50, 60, 70, 80, 90, 100, 115, 130, 150, 175, 200, 250, 300, 350, 400];
const CUBE = [13, 22, 34, 51, 73, 100, 152, 220, 338, 536, 800, 1563, 2700, 4288, 6400];
const SPREADW = [9, 10, 11, 12, 13, 15, 16, 18, 20, 22, 25, 28, 31, 35, 39, 44];
export const POWERS = ['cloak', 'regen', 'blast', 'jam', 'twin', 'shove', 'learn', 'shield', 'cluster', 'bounce'];
// Every lab by side, tier (basic, advanced, gantry) and kind: bots, vehicles, aircraft, ships.
export const LABS = { arm: [['armlab', 'armvp', 'armap', 'armsy'], ['armalab', 'armavp', 'armaap', 'armasy'], ['armshltx']], cor: [['corlab', 'corvp', 'corap', 'corsy'], ['coralab', 'coravp', 'coraap', 'corasy'], ['corgant']], leg: [['leglab', 'legvp', 'legap', 'legsy'], ['legalab', 'legavp', 'legaap', 'legadvshipyard'], ['leggant']] };
// Bubbles: personal, wide enough for neighbours, or a dome over a group. Any other power costs the same as a personal one.
// The last kind is a shield carrier: a quarter of its gun, and the strongest bubble.
const BUBBLE = [1.15, 1.35, 1.6, 1.6], bubble = n => n % 100 < 60 ? 0 : n % 100 < 85 ? 1 : 2, SHIELDWORD = ['Shielded', 'Guardian', 'Dome', 'Aegis'];
const QUICK = [60, 75, 90, 100, 115, 130, 160, 200], CONPOW = ['cloak', 'regen', 'jam', 'shield'];
const S1 = 'rusty brave loud tiny angry lucky sleepy golden feral crooked salty wobbly dusty cosmic humble jolly mighty nimble polite rowdy silent spicy stubborn velvet wicked zesty frosty grumpy hollow itchy jumpy kindly'.split(' ');
const S2 = 'otter tick bulldog comet pawn toaster walrus turnip hornet anvil goose kettle badger cactus dagger ember falcon goblin hammer igloo jackal kraken lantern mango noodle oyster pickle quarry rocket saddle teapot vulture'.split(' ');
const NA = 'Rust Glass Thunder Velvet Iron Cinder Hollow Copper Midnight Salt Ember Static Granite Feral Quiet Crooked'.split(' ');
const NB = 'Choir Legion Foundry Syndicate Herd Orchard Armada Union Parade Swarm Court Garrison Circus Pact Engine Brigade'.split(' ');
const MOVEWORD = { air: 'Flying', hover: 'Hover', sea: 'Floating' };
const POWERWORD = { cloak: 'Ghost', regen: 'Healing', blast: 'Volatile', jam: 'Jammer', twin: 'Twin', shove: 'Slamming', learn: 'Rising', shield: 'Shielded', cluster: 'Cluster', bounce: 'Bouncing' };
export const DEFAULTS = { seed: '', tiers: 4, power: 3, weapons: 20, moves: 10, powers: 10, spread: 15, size: 1.2, per: 8, labs: 2, factions: 2, mix: true, fair: true, air: true, water: true, color: true, legion: true, extra: true, scav: true, menus: 30, builders: 30, shields: 5, houses: 40, pace: 150 };

const div = (a, b) => (a - a % b) / b;
// Prices and health a person would have picked: 87, 435, 1230, 23400.
const nice = v => { const x = Math.round(v), s = x < 100 ? 1 : x < 1000 ? 5 : x < 10000 ? 10 : 100; return Math.round(x / s) * s; };
// Four small counters stirred by each letter.
export function hash(st, str) {
  let [a, b, c, d] = st;
  for (let i = 0; i < str.length + 4; i++) {
    const ch = i < str.length ? str.charCodeAt(i) : 7;
    a = (a * 33 + ch + d) % 2039; b = (b * 37 + a + ch) % 2029; c = (c * 41 + b) % 2027; d = (d * 43 + c + 1) % 2017;
  }
  return [a, b, c, d];
}
const num = st => st[0] * 2039 + st[1];

export const newSeed = (rnd = Math.random) => { const p = n => Math.floor(rnd() * n); return S1[p(32)] + '-' + S2[p(32)] + '-' + (100 + p(900)); };

export function makeCore(CAT) {
  const U = CAT.units;
  const boats = u => u.mv === 'sea';
  const sort = u => u.mv === 'air' ? 2 : boats(u) ? 3 : u.mv === 'bot' ? 0 : 1;
  const usable = U.filter(u => boats(u) || u.w !== 'Torpedo');
  const has = (c, x) => x.pk === 1 ? c.extra : x.pk === 2 ? c.scav : true;
  // The labs of every tier: 0 bots (or everything on land, if that is the only land lab), 1 vehicles and hovercraft, 2 aircraft, 3 ships.
  const kinds = c => [0, ...(c.labs > 1 ? [1] : []), ...(c.air ? [2] : []), ...(c.water ? [3] : [])];
  const of = (list, side, c) => list.filter(u => has(c, u) && (side ? u.id.startsWith(side) : c.legion || c.factions > 2 || !u.id.startsWith('leg')));

  // A tier is `power` times as strong as the last and costs that much more.
  const step = c => Math.round(10 * c.power);
  // Pace: everything except commanders costs and takes this much less.
  const paced = (c, v) => Math.max(1, nice(v * 100 / c.pace));
  function prices(c) { const out = []; let p = 130; for (let t = 0; t < c.tiers; t++) { out.push(p); p = Math.min(100000, div(p * step(c), 10)); } return out; }

  // What a lab always has, by place in it: an anti-air unit everywhere; then a bomber and a gunship, a submarine or torpedo boat, or something with a long reach.
  const ROLE = [(u, l) => u.aa, (u, l) => !u.aa && (l === 2 ? u.w === 'Bomb' : l === 3 ? u.w === 'Torpedo' : u.r >= 600), (u, l) => l === 2 && !u.aa && u.w !== 'Bomb'];
  function unit(c, base, key, p0, all, used) {
    const st = hash(base, key), r = k => num(hash(st, k)), [, , l, slot] = key.split('.').map(Number);
    const mine = u => l === 0 && c.labs < 2 ? sort(u) < 2 : sort(u) === l;
    let pool = all.filter(mine), role = false, moved = false;
    if (slot < 3) { const x = pool.filter(u => ROLE[slot](u, l)); if (x.length) { pool = x; role = true; } }
    // A body from another lab, changed to move like this one's. Only flying and hovering can be added to a body.
    if (!role && (l === 1 || l === 2 || l === 0 && c.labs < 2) && r('move') % 100 < c.moves) {
      const x = all.filter(u => !mine(u) && sort(u) !== 2 && !u.sub && u.w !== 'Torpedo'); if (x.length) { pool = x; moved = true; }
    }
    const here = key.slice(0, key.lastIndexOf('.')) + ':', fresh = list => { const x = list.filter(u => !used[here + u.id]); return x.length ? x : list; };   // no body twice in one lab
    const want = div(p0 * SPREADW[r('want') % 16], 20);
    const max = Math.round(c.size * 100), lo = Math.max(50, div(10000, max));
    let fit = [], near = [], best = 0, lend = false;
    const measure = list => { fit = []; near = []; best = 0; for (const b of list) {
      const need = Math.min(100000, Math.max(5, div(want * 20, b.m) * 5));
      let s = -1;
      for (let i = 0; i < 15; i++) if (SIZES[i] >= lo && SIZES[i] <= max) { s = i; if (CUBE[i] * 6 >= need * 5) break; }
      const k = CUBE[s];
      if (k * 3 >= need * 2 && k * 2 <= need * 3) fit.push({ b, s, k });
      else { const d = need > k ? div(need * 10, k) : div(k * 10, need); near.push({ b, s, k, d }); if (!best || d < best) best = d; }
    } };
    measure(fresh(pool));
    // No anti-air unit as big as this tier: a big body takes an anti-air gun.
    if (role && slot === 0 && !fit.length) { const was = [fit, near, best]; measure(fresh(all.filter(u => mine(u) && !u.na && !u.sub))); if (fit.length) lend = true; else [fit, near, best] = was; }
    // Nothing of the right size: the nearest bodies, at the price and strength they can carry, so looks never lie.
    if (!fit.length) fit = near.filter(x => x.d * 2 <= best * 3);
    // Bodies that suit this price as they are come first, unless the setting asks for odd ones.
    const plain = fit.filter(x => x.k === 100);
    if (plain.length && r('odd') % 100 >= div(max * 2, 5) - 30) fit = plain;
    let pick = null;
    for (let i = 0; i < 4; i++) { const x = fit[r('body' + i) % fit.length]; if (!pick || (used[x.b.id] || 0) < (used[pick.b.id] || 0)) pick = x; if (!used[pick.b.id]) break; }
    const body = pick.b; used[body.id] = (used[body.id] || 0) + 1; used[here + body.id] = 1;
    let gun = body;
    const mv = moved ? (l === 2 ? 'air' : 'hover') : body.mv, chance = used[body.id] > 1 ? Math.max(c.weapons, 60) : c.weapons;   // the same body twice should differ
    if (lend && !body.aa) {
      let cand = all.filter(g => g.gun && g.aa && (l !== 3 || boats(g))); const big = cand.filter(g => g.m * 8 >= body.m); if (big.length) cand = big;
      if (cand.length) gun = cand[r('which') % cand.length];
    } else if (!body.na && !(body.sub && mv === 'sea') && !(role && slot === 1) && r('gun') % 100 < chance) {   // na: no aiming script, so only its own bombs work; surface guns do not fire under water
      const wild = !role && r('wild') % 100 < c.weapons, odd = c.weapons > 50;
      const cand = all.filter(g => g.gun && g.w !== body.w && g.w !== 'Torpedo' && (g.w !== 'Bomb' || l === 2 && !role) && (l !== 3 || boats(g)) && (wild || g.aa === body.aa && Math.abs(g.r - body.r) < 160) && (odd || g.m <= body.m * 4 && g.m * 6 >= body.m));
      if (cand.length) gun = cand[r('which') % cand.length];
    }
    let pow = '';
    if (r('pow') % 100 < c.powers) {
      const list = POWERS.filter(p => p === 'cluster' || p === 'bounce' ? gun.w === 'Cannon' : p === 'twin' ? gun.w !== 'Beam' && gun.w !== 'Flame' && gun.w !== 'Bomb' : p === 'shove' ? gun.w !== 'Stun' && gun.w !== 'Beam' : true);
      pow = list[r('kind') % list.length];
    }
    let bub = pow === 'shield' ? bubble(r('bub')) : 0;
    if (gun.w !== 'Bomb' && r('aegis') % 100 < c.shields) { pow = 'shield'; bub = 3; }
    const luck = (r('l1') % 101 + r('l2') % 101 - 100) * c.spread;                 // -10000..10000
    return Object.assign({ key, body, gun, mv, S: SIZES[pick.s], k: pick.k, pow, bub, luck, hue: r('hue') % 360 }, stats(c, body, gun, mv, pick.k, pow, luck, +key.split('.')[1] === c.tiers - 1, bub, p0, +key.split('.')[1]));
  }

  // Cheap units get more damage and health for each metal than dear ones: across the normal game, at equal range, damage grows
  // with price^0.75 and health with price^0.9. Shrinking a unit in a straight line would leave it too weak for a cheap tier.
  const less = (k, p) => k < 1 ? k ** p : k;
  // What a unit's health and damage are multiplied by. First, its tier: `power` times the last, for its share of the tier's price.
  // Second, units far from what the normal game gives for the price, range and speed are brought most of the way back.
  // The normal game: root of health x damage = 168 x (price / 130)^0.866 x (range / 450)^-0.8 x (speed / 70)^-0.3.
  // The 1.05 makes the average step come out at `power` (test/tiers.mjs).
  const KIND = { aa: 2.48, Bomb: 2.91, Stun: 2.83, Torpedo: 1.04 };
  function lift(c, m, hp, dps, gun, sp, mv, p0, t) {
    const E = 168 * (m / 130) ** 0.866, bomb = gun.w === 'Bomb', R = bomb ? 1 : Math.max(100, gun.r) / 450, V = Math.max(10, sp) / 70;
    const tier = c.power ** (1.05 * t) * m / p0 * 168 / E * R ** 0.4 * V ** 0.15;
    if (dps <= 0) return Math.max(0.4, Math.min(5, tier));
    // Anti-air, bombs and stun guns have their own usual strength. Too strong is taken back further than too weak is made up.
    const x = E * (KIND[gun.aa ? 'aa' : gun.w] || 1) * R ** -0.8 * V ** -0.3 * (mv === 'air' ? 0.8 : 1) / Math.sqrt(hp * dps);
    return Math.max(0.3, Math.min(5, tier * (x < 1 ? Math.max(0.35, x ** 0.9) : Math.min(1.5, x ** 0.6))));
  }
  function stats(c, body, gun, mv, k100, pow, luck, last, bub, p0, t) {
    const k = k100 / 100, L = luck >= 0 ? 1 + luck / 8000 : 1 / (1 - luck / 8000), q = Math.sqrt(L);
    const flew = mv === 'air' && body.mv !== 'air', fell = mv !== 'air' && body.mv === 'air';
    const metal = Math.max(10, nice(body.m * k * (c.fair ? L * (pow ? BUBBLE[bub] : 1) : 1)));
    // A borrowed gun hits as hard as its old owner's would at this price.
    let g = gun === body ? k : body.m * k / gun.m;
    if (gun !== body && g > 4) g = 4 + (g - 4) * 0.3;   // big bodies get less out of a small gun
    g = less(g, 0.75);
    const sp0 = body.sp * (flew ? 2 : fell ? 0.4 : mv === 'hover' && body.mv !== 'hover' ? 1.2 : 1), hp0 = body.hp * less(k, 0.9) * (flew ? 0.6 : fell ? 1.6 : 1);
    const F = lift(c, body.m * k, hp0, Math.round(gun.dps) * g, gun, sp0, mv, p0, t);
    g *= F * (bub === 3 ? 0.25 : 1);
    let hp = nice(hp0 * F * q);
    if (pow === 'learn' && last) hp = nice(hp * 1.25);
    const dps = gun.dps * g * q * (pow === 'twin' ? 1.3 : 1);
    const sp = sp0;
    const sp2 = gun.w === 'Bomb' && gun !== body ? Math.max(150, sp) : sp;
    return { metal: paced(c, metal), energy: paced(c, nice(body.e * k)), hp, dps: Math.round(dps * 10) / 10, sp: sp2 < 10 ? Math.round(sp2 * 10) / 10 : Math.round(sp2), rng: gun.r, gunk: g * q, q, L };
  }

  function roll(cfg) {
    const c = Object.assign({}, DEFAULTS, cfg), base = hash([1, 2, 3, 4], c.seed), P = prices(c), fs = [];
    for (let f = 0; f < c.factions; f++) {
      const side = c.mix ? '' : ['arm', 'cor', 'leg'][f], used = {}, tiers = [];
      const all = of(usable, side, c);
      const n1 = num(hash(base, 'fa' + f)) % 16, n2 = num(hash(base, 'fb' + f)) % 16;
      for (let t = 0; t < c.tiers; t++) {
        const labs = [];
        for (const l of kinds(c)) {
          const units = [];
          for (let i = 0; i < c.per; i++) units.push(unit(c, base, [f, t, l, i].join('.'), P[t], all, used));
          labs.push({ units, wet: l === 3, l });
        }
        tiers.push({ t, labs, price: P[t] });
      }
      fs.push({ i: f, name: NA[n1] + ' ' + NB[n2], tiers });
    }
    return { cfg: c, factions: fs };
  }

  const B = CAT.builds, BY = Object.fromEntries(B.map(b => [b.id, b])), W = CAT.bodies, WY = Object.fromEntries(W.map(b => [b.id, b])), LY = Object.fromEntries(CAT.labs.map(l => [l.id, l]));
  // The main constructor of a lab and what it builds. Rolled apart from the units, so these settings never change a unit.
  function builder(cfg, f, t, l, side) {
    const c = Object.assign({}, DEFAULTS, cfg), st = hash(hash([1, 2, 3, 4], c.seed), 'con' + [f, t, l].join('.')), r = k => num(hash(st, k));
    const wet = l === 3, own = WY[LY[LABS[side][Math.min(t, 1)][l]].con], from = x => has(c, x) && (c.mix ? c.legion || c.factions > 2 || !x.id.startsWith('leg') : x.id.startsWith(['arm', 'cor', 'leg'][f]));
    let body = own, mv = own.mv, q = 100, pow = '', bub = 0;
    if (r('odd') % 100 < c.builders) {
      const pool = W.filter(b => from(b) && (sort(b) === l || l === 0 && c.labs < 2 && sort(b) < 2));   // each lab's builder moves like the lab's units
      if (own.mv !== 'air') { body = pool[r('body') % pool.length]; mv = body.mv; }   // jet flames go by name, so planes keep their body
      q = QUICK[r('quick') % 8];
      if (mv === 'tank' && r('move') % 100 < 35) mv = 'hover';
      if (r('pow') % 100 < 35) pow = CONPOW[r('kind') % 4];
      if (pow === 'shield') bub = bubble(r('bub'));
    }
    const odd = body !== own || q !== 100 || pow !== '' || mv !== own.mv, m = t > 1 ? 2 ** (t - 1) : 1, slow = v => v === 'air' ? 0.6 : 1;
    const pay = m * (c.fair ? q / 100 * (pow ? BUBBLE[bub] : 1) : 1), metal = nice(own.m * pay);
    const flew = mv === 'air' && body.mv !== 'air';
    const u = { t, l, wet, own, body, mv, q, pow, bub, odd, metal, energy: nice(own.e * pay), wt: Math.max(5, Math.round(own.wt * m * q / 100 * slow(mv) / slow(own.mv))),
      hp: odd ? nice(body.hp * (metal / body.m) ** 0.9 * (flew ? 0.5 : 1)) : nice(own.hp * m), sp: Math.round(body.sp * (flew ? 2 : mv === 'hover' && body.mv !== 'hover' ? 1.2 : 1)) };
    // Its menu. What everyone needs stays; the rest may turn into something else from any faction or tier.
    const T = t < 1 ? 1 : 2, list = own.builds.map(x => BY[x]), have = new Set(own.builds);
    const menu = list.map((b, j) => {
      if (b.must || r(j + 'x') % 100 >= c.menus) return { b, was: null };
      const tier = r(j + 't') % 10 < 7 ? T : 3 - T;
      let cand = B.filter(x => from(x) && !x.must && x.wet === b.wet && x.t === tier && (T > 1 || x.m <= 3000) && !have.has(x.id));
      if (r(j + 'j') % 10 < 5) { const like = cand.filter(x => x.j === b.j); if (like.length) cand = like; }
      if (!cand.length) return { b, was: null };
      const x = cand[r(j + 'p') % cand.length]; have.add(x.id); return { b: x, was: b };
    });
    // Everyone keeps a gun and an anti-air gun, on land and at sea.
    for (const j of ['g', 'a', 'g', 'a']) for (const w of [0, 1]) if (!menu.some(x => x.b.j === j && x.b.wet === w)) { const i = list.findIndex(b => b.j === j && b.wet === w); if (i >= 0) menu[i] = { b: list[i], was: null }; }
    u.metal = paced(c, u.metal); u.energy = paced(c, u.energy);
    return Object.assign(u, { menu });
  }
  // Reinvented buildings; the same as src/houses.lua. Matching buildings of all factions roll together, so nobody opens with a worse economy.
  const WIDE = [50, 65, 80, 100, 125, 160, 200, 250], TIGHT = [65, 80, 90, 100, 110, 125, 140, 160], SPOT = [80, 90, 100, 110, 125, 140, 110, 125];
  const REACH = [70, 80, 90, 110, 125, 140, 160, 180], NANO = [75, 100, 100, 125, 150], GUNR = [75, 85, 100, 100, 115, 130], EFF = [85, 90, 100, 100, 110, 120];
  const ECO = ['shield', 'cloak', 'regen', 'blast', 'metal'], WAR = ['shield', 'cloak', 'regen', 'blast', 'jam', 'twin', 'shove', 'cluster', 'bounce'];
  const family = b => 'mcsnr'.includes(b.j) ? b.j + b.t : b.j === 'e' ? b.id.slice(3).replace(/^uw/, '').replace(/^anaval/, '').replace(/^advgeo/, 'ageo').replace(/^fusion/, 'fus') : b.id;
  function house(cfg, id) {
    const c = Object.assign({}, DEFAULTS, cfg), b = BY[id], j = b.j, arms = j === 'g' || j === 'a' || j === 't', st = hash(hash([1, 2, 3, 4], c.seed), 'house' + family(b)), r = k => num(hash(st, k));
    const u = { b, q: 100, rng: 100, eff: 100, luck: 0, L: 1, pow: '', bub: 0, gun: arms && b.slots ? b : null, odd: false, metal: b.m, energy: b.e, hp: b.hp, dps: b.dps || 0, r: b.r || 0, out: b.out || 0 };
    const legion = c.legion || c.factions > 2;
    if (j === 'k' || j === 'b' || arms && !b.slots || !legion && id.startsWith('leg') || !has(c, b) || r('odd') % 100 >= c.houses) { u.metal = paced(c, b.m); u.energy = paced(c, b.e); return u; }
    u.odd = true;
    const wind = id.slice(3) === 'win', reach = j === 'r' || j === 'u';
    if (reach) u.rng = REACH[r('q') % 8]; else u.q = (j === 'm' ? SPOT : b.t === 1 && !arms ? TIGHT : WIDE)[r('q') % 8];
    if (wind) u.q = Math.max(100, u.q);
    if (j === 'c') u.eff = EFF[r('eff') % 6]; if (j === 'n') u.rng = NANO[r('rng') % 5];
    if (arms) {
      u.rng = GUNR[r('rng') % 6]; u.luck = (r('l1') % 101 + r('l2') % 101 - 100) * c.spread; u.L = u.luck >= 0 ? 1 + u.luck / 8000 : 1 / (1 - u.luck / 8000);
      if (!b.high && r('gun') % 2 === 0) {
        const cand = U.filter(g => g.gun && has(c, g) && g.w !== 'Bomb' && (g.w === 'Torpedo') === (j === 't') && !!g.aa === (j === 'a') && g.w !== b.w && g.r * 5 >= b.r * 3 && g.r * 5 <= b.r * 8 && g.m <= b.m * 6 && (legion || !g.id.startsWith('leg')));
        if (cand.length) u.gun = cand[r('which') % cand.length];
      }
    }
    if (j !== 'w' && r('pow') % 100 < 35) {
      const w = arms && u.gun.w, list = arms ? WAR.filter(p => p === 'cluster' || p === 'bounce' ? w === 'Cannon' : p === 'twin' ? w !== 'Beam' && w !== 'Flame' : p === 'shove' ? w !== 'Stun' && w !== 'Beam' : true) : ECO.filter(p => p !== 'metal' || j === 'e');
      u.pow = list[r('kind') % list.length]; if (u.pow === 'shield') u.bub = bubble(r('bub'));
    }
    const q = u.q / 100, g = u.rng / 100;
    const pay = (reach ? g ** 1.2 : arms || j === 'w' ? q : (q > 1 ? q ** 0.75 : q) * (j === 'n' ? g ** 0.5 : 1)) * u.eff / 100 * (u.pow === 'metal' ? 1.2 : u.pow === 'shield' || arms && u.pow ? BUBBLE[u.bub] : 1) * (c.fair ? u.L : 1);
    u.metal = paced(c, Math.max(1, nice(b.m * pay))); u.energy = paced(c, nice(b.e * pay));
    u.hp = Math.max(1, nice(b.hp * (j === 'w' || j === 'm' ? q : q ** 0.9) * u.L));
    if (arms) { u.r = Math.round(u.gun.r * g); u.dps = b.dps * q * u.L * g ** -0.8 * (u.gun !== b ? Math.max(0.5, Math.min(1.5, (b.r / u.gun.r) ** 0.8)) * (u.gun.w === 'Stun' ? 0.5 : 1) : 1) * (u.pow === 'twin' ? 1.3 : 1); }
    else { u.out = u.out * q; u.r = u.r * g; }
    return u;
  }
  function houseName(u) {
    const s = u.b.j === 'r' || u.b.j === 'u' ? u.rng : u.q, W = u.gun ? ['Mighty', 'Heavy', 'Flimsy', 'Light'] : ['Grand', 'Rich', 'Tiny', 'Small'];
    if (!u.odd) return u.b.n;
    return [s >= 200 ? W[0] : s >= 125 ? W[1] : s <= 65 ? W[2] : s <= 80 ? W[3] : '', u.gun && u.rng !== 100 ? (u.rng > 100 ? 'Long' : 'Short') : '', u.pow === 'metal' ? 'Golden' : u.pow === 'shield' ? SHIELDWORD[u.bub] : POWERWORD[u.pow], u.gun && u.gun !== u.b ? (u.gun.aa ? 'Flak' : u.gun.w) : '', u.b.n].filter(Boolean).join(' ');
  }
  function conName(u) {
    const n = u.t > 1 || u.odd ? 'Tier ' + (u.t + 1) + ' ' : '';
    if (!u.odd) return n + u.own.n;
    const w = u.body.n.replace(/^Legion /, '').replace(/^Advanced /, '');
    return n + [u.q > 150 ? 'Hasty' : u.q > 110 ? 'Quick' : u.q < 80 ? 'Lazy' : '', u.pow === 'shield' ? SHIELDWORD[u.bub] : POWERWORD[u.pow], u.mv !== u.body.mv ? MOVEWORD[u.mv] : '', /Constr/.test(w) ? w : w + ' Builder'].filter(Boolean).join(' ');
  }

  function name(u) {
    const s = u.S, sw = s >= 300 ? 'Titan' : s >= 175 ? 'Mighty' : s >= 130 ? 'Heavy' : s <= 60 ? 'Flimsy' : s <= 80 ? 'Light' : '';
    return [sw, u.pow === 'shield' ? SHIELDWORD[u.bub] : POWERWORD[u.pow], u.mv !== u.body.mv ? MOVEWORD[u.mv] : '', u.gun !== u.body ? (u.gun.aa ? 'Flak' : u.gun.w) : '', u.body.n].filter(Boolean).join(' ');
  }

  // Typical share of each oddity for a setup, averaged over many seeds.
  function odds(cfg, n = 12) {
    let N = 0, fly = 0, gun = 0, plain = 0, size = 0, pow = 0; const gap = [];
    for (let i = 0; i < n; i++) for (const T of roll({ ...cfg, seed: 'odds' + i, factions: 1 }).factions[0].tiers) for (const L of T.labs) {
      const v = L.units.map(u => u.L); gap.push(Math.max(...v) / Math.min(...v));
      for (const u of L.units) { N++; fly += u.mv !== u.body.mv; gun += u.gun !== u.body; size += u.S !== 100; pow += u.pow !== ''; plain += u.S === 100 && u.gun === u.body && u.mv === u.body.mv && !u.pow; }
    }
    gap.sort((a, b) => a - b); const p = x => Math.round(100 * x / N);
    return { fly: p(fly), gun: p(gun), plain: p(plain), size: p(size), pow: p(pow), gap: gap[gap.length >> 1] };
  }
  return { roll, name, paced, builder, conName, house, houseName, odds, prices, kinds, count: c => of(usable, '', { ...DEFAULTS, ...c }).length };
}

const bits = c => (c.mix ? 1 : 0) + (c.fair ? 2 : 0) + (c.water ? 4 : 0) + (c.color ? 8 : 0) + (c.legion || c.factions > 2 ? 16 : 0) + (c.air ? 32 : 0) + (c.extra ? 64 : 0) + (c.scav ? 128 : 0);
export const cleanSeed = s => String(s).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 32);
export const encode = c => ['SL1', c.tiers, Math.round(c.power * 10), c.weapons, c.moves, c.powers, c.spread, Math.round(c.size * 10), c.per, c.labs, c.factions, bits(c), ...(c.menus || c.builders || c.shields || c.houses || c.pace !== 100 ? [c.menus, c.builders, c.shields, c.houses, c.pace] : []), cleanSeed(c.seed) || 'surprise'].join('.');
export function decode(s) {
  const m = String(s).match(/SL1((?:\.\d+){11,16})\.([a-z0-9-]+)/); if (!m) return null;
  const n = m[1].slice(1).split('.').map(Number), cl = (x, a, b) => Math.max(a, Math.min(b, x));
  return { tiers: cl(n[0], 1, 6), power: cl(n[1], 15, 80) / 10, weapons: cl(n[2], 0, 100), moves: cl(n[3], 0, 100), powers: cl(n[4], 0, 100), spread: cl(n[5], 0, 100), size: cl(n[6], 10, 40) / 10, per: cl(n[7], 4, 12), labs: cl(n[8], 1, 2), factions: cl(n[9], 1, 3), mix: !!(n[10] & 1), fair: !!(n[10] & 2), water: !!(n[10] & 4), color: !!(n[10] & 8), air: !!(n[10] & 32), extra: !!(n[10] & 64), scav: !!(n[10] & 128), legion: !!(n[10] & 16) || n[9] > 2, menus: cl(n[11] || 0, 0, 100), builders: cl(n[12] || 0, 0, 100), shields: cl(n[13] || 0, 0, 100), houses: cl(n[14] || 0, 0, 100), pace: cl(n[15] || 100, 50, 300), seed: m[2] === 'surprise' ? '' : m[2] };
}
export const WORDS = { S1, S2 };
