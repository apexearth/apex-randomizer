// How much stronger each tier really is than the last, averaged over 40 seeds.
import fs from 'node:fs'; import { makeCore, decode } from '../src/core.js';
const K = JSON.parse(fs.readFileSync('data/catalog.json')), C = makeCore(K);
const med = a => { a = [...a].sort((x, y) => x - y); return a[a.length >> 1]; }, g = a => Math.exp(a.reduce((s, x) => s + Math.log(x), 0) / a.length);
function show(base, seeds) { const T = [[], [], [], []]; for (const s of seeds) C.roll(decode(base + s)).factions.forEach(F => F.tiers.forEach(t => t.labs.forEach(L => L.units.forEach(u => { if (u.dps > 0 && !u.gun.aa && u.gun.w !== 'Stun') T[t.t].push(u); }))));
  let p; console.log(base, seeds.length, 'seeds'); T.filter(a => a.length).forEach((a, t) => { const r = { metal: g(a.map(u => u.metal)), hp: g(a.map(u => u.hp)), dps: g(a.map(u => u.dps)), rng: g(a.map(u => u.rng)), sp: g(a.map(u => u.sp)) }; r.str = Math.sqrt(r.hp * r.dps);
    const s = a.map(u => Math.sqrt(u.hp * u.dps)).sort((x, y) => x - y); console.log(' tier', t + 1, a.length, Object.entries(r).map(([k, v]) => `${k} ${v.toFixed(0)}${p ? ' x' + (v / p[k]).toFixed(2) : ''}`).join(' | '), ` low10% ${s[s.length / 10 | 0].toFixed(0)} high10% ${s[s.length * .9 | 0].toFixed(0)}`); p = r; }); }
for (const [p, n] of [[30, 4], [40, 4], [20, 4]]) for (const o of ['20.10.10.15.15', '0.0.0.0.10', '80.50.50.15.25']) show(`SL1.${n}.${p}.${o}.8.2.2.27.30.30.5.40.100.`, [...Array(40)].map((_, i) => 'x-' + i));
