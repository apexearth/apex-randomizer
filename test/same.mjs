// Compares the page's roll with the game's. Usage: same.mjs LOG [LOG ...]; each log holds "SLUNIT" lines from test/probe.lua.
import fs from 'node:fs';
import { makeCore, decode } from '../src/core.js';
const C = makeCore(JSON.parse(fs.readFileSync(new URL('../data/catalog.json', import.meta.url), 'utf8')));
let bad = 0;
for (const f of process.argv.slice(2)) {
  const t = fs.readFileSync(f, 'utf8'), code = t.match(/\[Apex Randomizer\] (SL1\.[\w.-]+)/)?.[1];
  if (!code) { console.log(f, 'NO ROLL IN LOG'); bad++; continue; }
  const cfg = decode(code), want = {}, R = C.roll(cfg); const seen = new Set(); let n = 0, off = 0; const eg = [];
  R.factions.forEach(F => F.tiers.forEach(T => T.labs.forEach(L => L.units.forEach((u, i) => { want[[F.i, T.t, L.l, i].join('.')] = u; }))));
  for (const m of t.matchAll(/SLUNIT (\S+) (\d+) ([\d.]+) ([\d.]+) (\w+) (.+)/g)) {
    const u = want[m[1]]; seen.add(m[1]); n++; const near = (a, b, p) => Math.abs(a - b) <= Math.max(1.01, Math.abs(b) * p);
    const ok = u && C.name(u) === m[6].trim() && near(+m[2], u.metal, 0.002) && near(+m[3], u.hp, 0.01) && near(+m[4], u.sp, 0.02);
    if (!ok) { off++; if (eg.length < 4) eg.push(m[0] + '  PAGE ' + (u ? [C.name(u), u.metal, u.hp, u.sp].join(' ') : 'none')); }
  }
  // Builders and their menus: SLCON place.side metal health speed buildpower name | building building ...
  let cons = 0;
  for (const m of t.matchAll(/SLCON (\d+)\.(\d+)\.(\d+)\.(\w+) (\d+) ([\d.]+) ([\d.]+) ([\d.]+) ([^|\n]+) \|([\w ]*)/g)) {
    const side = m[4], u = C.builder(cfg, +m[1], +m[2], +m[3], side), near = (a, b, p) => Math.abs(a - b) <= Math.max(1.01, Math.abs(b) * p); cons++;
    const page = u.menu.map(x => x.b.id).sort().join(' '), game = m[10].trim().split(' ').sort().join(' ');
    const ok = page === game && near(+m[5], u.metal, 0.002) && near(+m[6], u.hp, 0.01) && near(+m[7], u.sp, 0.02) && near(+m[8], u.wt, 0.02) && (!u.odd || C.conName(u) === m[9].trim());
    if (!ok) { off++; if (eg.length < 4) eg.push(m[0] + '\n   PAGE ' + [C.conName(u), u.metal, u.hp, u.sp, u.wt].join(' ') + ' | ' + page); }
  }
  let houses = 0;
  for (const m of t.matchAll(/SLHOUSE (\w+) ([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+) ([^\r\n]+)/g)) {
    const u = C.house(cfg, m[1]), near = (a, b, p) => Math.abs(a - b) <= Math.max(1.01, Math.abs(b) * p); houses++;
    const ok = u.odd && C.houseName(u) === m[6].trim() && near(+m[2], u.metal, 0.002) && near(+m[3], u.hp, 0.01) && (!+m[4] || near(+m[4], u.r, 0.02)) && (!+m[5] || near(+m[5], u.out, 0.02));
    if (!ok) { off++; if (eg.length < 8) eg.push(m[0] + '\n   PAGE ' + [C.houseName(u), u.metal, u.hp, u.r, u.out].join(' ')); }
  }
  if (cfg.houses) { const n = JSON.parse(fs.readFileSync(new URL('../data/catalog.json', import.meta.url), 'utf8')).builds.filter(b => C.house(cfg, b.id).odd).length; if (n !== houses) { off++; eg.push(`${houses} reinvented buildings in the game, ${n} on the page`); } console.log(`   ${houses} reinvented buildings compared`); }
  if ((cfg.menus || cfg.builders) && !cons) { off++; eg.push('no builders in the log'); }
  if (cons) console.log(`   ${cons} builders compared`);
  console.log(off || seen.size !== Object.keys(want).length ? 'DIFFERENT' : 'SAME', code, `${n} units in game, ${Object.keys(want).length} on page, ${off} differ`); eg.forEach(e => console.log('  ', e));
  if (off || seen.size !== Object.keys(want).length) bad++;
}
process.exit(bad ? 1 : 0);
