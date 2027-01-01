// Packs the mod into lobby slots (dist/slots.json, dist/slot*.lua) and the page into docs/.
import fs from 'node:fs'; import crypto from 'node:crypto'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const R = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..'), rd = p => fs.readFileSync(path.join(R, p), 'utf8');
const CAT = JSON.parse(rd('data/catalog.json')), LIMIT = 16384;
// Only strip what is safe: whole-line comments, indentation, blank lines, and spaces beside punctuation outside strings.
const tight = l => l.replace(/\s+--[^"\]]*$/, '').split(/("(?:[^"\\]|\\.)*")/).map((p, i) => i % 2 ? p : p.replace(/ *([,={}()+*<>~\/;]) */g, '$1')).join('').replace(/([,={}()+*<>~\/;]) +(?=")/g, '$1').replace(/" +(?=[,={}()+*<>~\/;])/g, '"');
const squeeze = s => s.split(/\r?\n/).map(l => l.trim()).filter(l => l && !l.startsWith('--')).map(tight).join('\n') + '\n';
const M = { air: 'a', hover: 'h', sea: 's', bot: 'b', tank: 't' };
const kinds = [...new Set(CAT.units.map(u => u.w))];
const rows = CAT.units.map(u => [u.id, u.n, u.m, u.sub ? 'u' : M[u.mv], kinds.indexOf(u.w) + 1, u.r, u.aa + 2 * u.pk, (u.gun ? 1 : 0) + (u.na ? 2 : 0), Math.round(u.dps), u.slots.join('+')].join(',')).join(';');
const data = `SL = {}
SL.K = { ${kinds.map(k => `"${k}"`).join(', ')} }
SL.M = { a = "air", h = "hover", s = "sea", u = "sea", b = "bot", t = "tank" }
function SL.units()
local o = {}
for id, n, m, mv, w, r, aa, g, dps, s in (SL.raw .. ";"):gmatch("([^,;]+),([^,;]+),(%d+),(%a),(%d+),(%d+),(%d),(%d),(%d+),([%d%+]+);") do
local slots = {}
for x in s:gmatch("%d+") do slots[#slots + 1] = tonumber(x) end
local d = UnitDefs[id] or {}
o[#o + 1] = { id = id, n = n, m = tonumber(m), hp = tonumber(d.health) or 0, sp = tonumber(d.speed) or 0, mv = SL.M[mv], sub = mv == "u", w = SL.K[tonumber(w)], r = tonumber(r), aa = aa % 2, pk = math.floor(aa / 2), dps = tonumber(dps), g = g % 2 == 1, na = tonumber(g) > 1, slots = slots }
end
return o
end
SL.con = { ${Object.entries({ ...CAT.cons, ...Object.fromEntries(CAT.bodies.map(b => [b.id, b.n])) }).map(([k, v]) => `${k} = "${v}"`).join(', ')} }
SL.raw = "${rows}"
`;
// Buildings and builder bodies. Building: id, job, digit (tier 2: 1, at sea: 2, everyone keeps it: 4, dear: 8).
const D36 = b => ((b.t > 1 ? 1 : 0) + (b.wet ? 2 : 0) + (b.must ? 4 : 0) + (b.m > 3000 ? 8 : 0)).toString(16);
const extra = `function SL.builds()
local B, W = {}, {}
for id, j, x in ("${CAT.builds.map(b => b.id + b.j.toUpperCase() + D36(b)).join('')}"):gmatch("(%l[%l%d]-)(%u)(%x)") do
x = tonumber(x, 16)
B[#B + 1] = { id = id, pk = #B >= ${CAT.builds.filter(b => b.pk < 2).length} and 2 or #B >= ${CAT.builds.filter(b => !b.pk).length} and 1 or 0, j = j:lower(), t = x % 2 + 1, wet = x % 4 >= 2, must = x % 8 >= 4, big = x >= 8 }
end
for id, m in ("${CAT.bodies.map(b => b.id + M[b.mv].toUpperCase()).join('')}"):gmatch("(%l+)(%u)") do W[#W + 1] = { id = id, mv = SL.M[m:lower()] } end
return B, W
end
`;
// Names of all buildings, and each tower's guns: name,slots,kind,range,damage,1 if it has a high arc.
const tower = CAT.builds.map((b, i) => b.slots && [i + 1, b.slots.join('+'), kinds.indexOf(b.w) + 1, b.r, b.dps, b.high].join(',')).filter(Boolean).join(';');
const called = CAT.builds.map(b => b.n).join(';');
if (/["\\\n]/.test(tower + called) || CAT.builds.some(b => b.slots && !kinds.includes(b.w))) throw new Error('unsafe tower');
const towers = `function SL.houses()
local B, W = SL.builds()
local i = 0
for n in SL.called:gmatch("[^;]+") do i = i + 1; local b = B[i]; b.n, b.m = n, UnitDefs[b.id] and tonumber(UnitDefs[b.id].metalcost) or 0 end
for i, s, w, r, d, h in ("${tower};"):gmatch("(%d+),([%d%+]+),(%d+),(%d+),(%d+),(%d);") do
local b = B[tonumber(i)]
b.slots = {}
for x in s:gmatch("%d+") do b.slots[#b.slots + 1] = tonumber(x) end
b.w, b.r, b.dps, b.high = SL.K[tonumber(w)], tonumber(r), tonumber(d), h == "1"
end
return B
end
`;
if (/["\\\n]/.test(rows)) throw new Error('unsafe name in catalog');
const slots = [data, squeeze(rd('src/core.lua')), `SL.called = "${called.slice(0, called.length >> 1)}"\n` + squeeze(rd('src/units.lua')), squeeze(extra) + squeeze(rd('src/builders.lua') + rd('src/labs.lua')), `SL.called = SL.called .. "${called.slice(called.length >> 1)}"\n` + squeeze(towers) + squeeze(rd('src/houses.lua'))];
// The lobby host accepts only A-Z a-z 0-9 - _ here, so no padding.
const b64 = s => Buffer.from(s, 'utf8').toString('base64url');
fs.mkdirSync(path.join(R, 'dist'), { recursive: true });
slots.forEach((s, i) => { const n = b64(s).length; console.log(`slot ${i + 1}: ${n} characters`); if (n >= LIMIT) throw new Error('over the lobby limit'); fs.writeFileSync(path.join(R, `dist/slot${i + 1}.lua`), s); });
fs.writeFileSync(path.join(R, 'dist/slots.json'), JSON.stringify(slots.map(b64)));
if (fs.existsSync(path.join(R, 'site/index.html'))) {
  const D = path.join(R, 'docs'); fs.mkdirSync(D, { recursive: true });
  for (const f of fs.readdirSync(path.join(R, 'site'))) fs.copyFileSync(path.join(R, 'site', f), path.join(D, f));
  fs.copyFileSync(path.join(R, 'src/core.js'), path.join(D, 'core.js'));
  for (const f of ['units.webp', 'catalog.json']) fs.copyFileSync(path.join(R, 'data', f), path.join(D, f));
  fs.copyFileSync(path.join(R, 'dist/slots.json'), path.join(D, 'slots.json'));
  fs.copyFileSync(path.join(R, 'widget/apex_randomizer.lua'), path.join(D, 'apex_randomizer.lua'));
  fs.writeFileSync(path.join(D, '.nojekyll'), '');
  // Every address carries a stamp of the content, so browsers never show an old copy.
  const v = '?v=' + crypto.createHash('sha1').update(fs.readdirSync(D).filter(f => f !== 'index.html').sort().map(f => fs.readFileSync(path.join(R, { 'app.js': 'site', 'style.css': 'site' }[f] || 'docs', f))).map(b => crypto.createHash('sha1').update(b).digest('hex')).join()).digest('hex').slice(0, 8);
  const stamp = (f, ...names) => { let t = fs.readFileSync(path.join(D, f), 'utf8'); for (const n of names) { if (!t.includes(n)) throw new Error(n + ' not in ' + f); t = t.replaceAll(n, n + v); } fs.writeFileSync(path.join(D, f), t); };
  { const f = path.join(D, 'index.html'), t = fs.readFileSync(f, 'utf8'); if (!t.includes('vVERSION')) throw new Error('no version on the page'); fs.writeFileSync(f, t.replace('vVERSION', 'v' + rd('VERSION').trim())); }
  stamp('index.html', 'href="style.css', 'src="app.js'); stamp('app.js', './core.js', 'catalog.json', 'slots.json'); stamp('style.css', 'units.webp');
  console.log('page in docs/');
}
