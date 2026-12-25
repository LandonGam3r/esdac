/* Flies the aircraft through standard flight tests and compares with published figures.
 *   node tools/bench.js          print the table
 *   node tools/bench.js --write  also refresh data/performance.js and docs/PERFORMANCE.md */
'use strict';
const fs = require('fs'), path = require('path');
const flight = require('../core/flightmodel.js'), atmo = require('../core/atmosphere.js'), pilotLib = require('../core/pilot.js'), P51 = require('../data/p51d.js');
const FT = 0.3048, MPH = 0.44704, LB = 0.45359237, DT = 1 / 120, clamp = flight.clamp;
function make(o) {
  const ac = flight.create(P51, { ground: () => -9000 }); ac.place(o); ac.state.mass = (o.lb || 9760) * LB; ac.state.burnFuel = false;
  Object.assign(ac.controls, { throttle: 1, wep: false, rpm: 3000 }, o.ctl || {}); ac.state.rpm = 3000; ac.state.flap = ac.controls.flap; ac.state.gear = ac.controls.gearDown ? 1 : 0;
  if (o.alt > 5200) ac.state.blower = 'high';
  return { ac, ap: pilotLib.create(ac) };
}
function levelSpeed(ft, wep, lb) {
  const alt = ft * FT, { ac, ap } = make({ alt, tas: 172 + ft * 0.0009, pitch: 0.01, lb, ctl: { wep } });
  let sum = 0, n = 0; for (let t = 0; t < 200; t += DT) { ac.step(DT); ap.fly(DT, { alt }); if (t > 185) { sum += ac.out.V; n++; } }
  return { v: sum / n / MPH, hp: ac.out.hp, map: ac.out.map, blower: ac.state.blower, eff: ac.out.propEff, mach: ac.out.mach, err: Math.abs(ac.out.alt - alt) };
}
function climb(ft, iasMph, wep, lb) {
  const { ac, ap } = make({ alt: ft * FT - 500, tas: atmo.tasFromCas(iasMph * MPH, ft * FT), pitch: 0.2, lb, ctl: { wep } });
  let r = 0; ap.I.ias = 0.25; let e0 = null;
  for (let t = 0; t < 90; t += DT) { ac.step(DT); ap.fly(DT, { ias: iasMph * MPH }); if (t > 25 && ac.out.alt > ft * FT - 100 && e0 === null) e0 = { t, h: ac.out.alt + ac.out.V ** 2 / 19.613 }; if (e0 && ac.out.alt > ft * FT + 100) { r = (ac.out.alt + ac.out.V ** 2 / 19.613 - e0.h) / (t - e0.t); break; } if (t > 24 && e0 === null && ac.out.alt > ft * FT + 100) e0 = null; if (ac.out.alt > ft * FT - 130 && t < 25) ac.state.pos[2] += 200; }
  return { fpm: r / FT * 60, hp: ac.out.hp, ias: ac.out.ias / MPH };
}
function stall(lb, flap, gear) {
  const { ac, ap } = make({ alt: 1500 * FT, tas: 68, pitch: 0.08, lb, ctl: { throttle: 0, flap, gearDown: gear } });
  let min = 999, peak = 0, dropped = null; const h0 = 1500 * FT;
  for (let t = 0; t < 90; t += DT) {
    ac.step(DT); const o = ac.out;
    /* hold altitude with the stick with the engine idling while speed bleeds off */
    ap.fly(DT, { alt: h0 }); ac.controls.throttle = 0.015;
    if (t > 4 && Math.abs(o.gLoad - 1) < 0.08) min = Math.min(min, o.ias);
    if (t > 4 && (o.climb < -4 || Math.abs(o.roll) > 0.45)) { dropped = { roll: o.roll, ias: o.ias }; break; }
  }
  return { mph: min / MPH, dropped };
}
function turn(ft, lb, wep) {
  /* best level turn found by trying banks: speed must hold steady */
  let best = null;
  for (let b = 58; b <= 78; b += 1) {
    const { ac, ap } = make({ alt: ft * FT, tas: 105, pitch: 0.05, lb, ctl: { wep } }); let hdg = 0, last = null, t0 = 0, v = 0, n = 0, ok = true, bank = 0;
    for (let t = 0; t < 110; t += DT) { ac.step(DT); const o = ac.out; bank = Math.min(b * Math.PI / 180, bank + DT * 0.35);
      turnPilot(ac, ap, bank, ft * FT); if (t > 80) { if (last !== null) { let d = o.heading - last; if (d < -3) d += 2 * Math.PI; hdg += d; } last = o.heading; v += o.ias; n++; t0 += DT; }
      if (t > 20 && Math.abs(o.alt - ft * FT) > 90) { ok = false; break; } }
    if (!ok) continue; const T = t0 / (hdg / (2 * Math.PI)); if (hdg > 0.5 && (!best || T < best.s)) best = { s: T, ias: v / n / MPH, bank: b, g: ac.out.gLoad };
  }
  return best;
}
function turnPilot(ac, ap, bank, alt) {
  const o = ac.out, c = ac.controls, s = ac.state; ap.fly(DT, { alt, roll: bank });
  const vs = clamp((alt - o.alt) * 0.25, -10, 10), g = clamp((1 + clamp((vs - o.climb) * 0.09, -0.5, 0.5)) / Math.max(0.2, Math.cos(o.roll)), 0, 7), e = g - (o.gLoad || 1);
  ap.I.g = clamp((ap.I.g || 0) + e * DT * 0.22, -0.3, 1); c.pitch = clamp(ap.I.g + e * 0.05 - (s.w[1] - 9.81 * g * Math.sin(Math.abs(o.roll)) ** 2 / Math.max(o.V, 40)) * 0.35, -1, 1);
}
function roll(iasMph, ft) {
  const { ac, ap } = make({ alt: ft * FT, tas: atmo.tasFromCas(iasMph * MPH, ft * FT), pitch: 0.02, lb: 9500, ctl: { throttle: 0.7 } });
  for (let t = 0; t < 6; t += DT) { ac.step(DT); ap.fly(DT, { alt: ft * FT }); }
  let max = 0; for (let t = 0; t < 2; t += DT) { ac.controls.roll = 1; ac.controls.pitch = ap.I.elev; ac.step(DT); max = Math.max(max, ac.state.w[0]); } return max * 180 / Math.PI;
}
function takeoff(lb) {
  const ac = flight.create(P51), s = ac.state, c = ac.controls, h = DT / 2; ac.place({ alt: 1.76, pitch: 0.19, tas: 0 });
  s.mass = lb * LB; s.burnFuel = false; s.gear = 1; s.rpm = 1000; s.flap = 0.4; Object.assign(c, { gearDown: true, flap: 0.4, throttle: 1, wep: false, trimPitch: 0.1 });
  c.brake = 1; for (let t = 0; t < 2.5; t += h) ac.step(h); c.brake = 0; const x0 = s.pos[0]; let air = 0;
  for (let t = 0; t < 40; t += h) {
    const o = ac.out, tgt = o.ias > 60 * MPH ? 0.2 : 0.13;
    c.yaw = clamp(-o.heading * 5 - s.w[2] * 3, -1, 1); c.roll = clamp(-o.roll * 3 - s.w[0], -1, 1); c.pitch = clamp((tgt - o.pitch) * 5 - s.w[1] * 1.6, -1, 1);
    ac.step(h); if (s.crashed) return { ft: NaN, why: s.crashed }; if (!s.onGround) { air += h; if (air > 0.5) return { ft: (s.pos[0] - x0) / FT - air * o.V / FT, mph: o.ias / MPH, drift: s.pos[1] }; } else air = 0;
  }
  return { ft: NaN };
}
module.exports = { table, takeoff, make, levelSpeed, climb, stall, turn, roll, DT, FT, MPH, LB };
function table() {
  const W = 'Wright Field test, 15 June 1945', rows = [], add = (test, ref, got, unit, tol, source) => rows.push({ test, ref, got: +got.toFixed(unit === 's' ? 1 : 0), unit, tol, source, diff: +((got / ref - 1) * 100).toFixed(1), ok: Math.abs(got / ref - 1) * 100 <= tol });
  for (const [ft, v] of [[0, 375], [5000, 396], [10000, 417], [15000, 411], [20000, 421], [26000, 442], [30000, 429], [35000, 407]]) add(`Top speed, ${ft ? ft.toLocaleString('en-US') + ' ft' : 'sea level'}, war emergency power`, v, levelSpeed(ft, true, 9650).v, 'mph', 3, W);
  for (const [ft, v] of [[0, 363], [13200, 413], [28000, 438]]) add(`Top speed, ${ft ? ft.toLocaleString('en-US') + ' ft' : 'sea level'}, military power`, v, levelSpeed(ft, false, 9650).v, 'mph', 3, W);
  for (const [ft, v, i, lb] of [[1000, 3600, 165, 9755], [5000, 3575, 165, 9733], [10000, 2925, 165, 9710], [20000, 3050, 158, 9660], [25000, 2375, 156.5, 9630], [30000, 1700, 151.5, 9600]]) add(`Climb rate, ${ft.toLocaleString('en-US')} ft`, v, climb(ft, i, true, lb).fpm, 'ft/min', 10, W);
  add('Stall, gear and flaps up, 9,000 lb', 102, stall(9000, 0, false).mph, 'mph', 5, 'FlightGear P-51D data');
  add('Stall, gear and flaps down, 9,071 lb', 95.4, stall(9071, 1, true).mph, 'mph', 5, 'North American report NA-46-130');
  add('Take-off run, 9,611 lb', 1040, takeoff(9611).ft, 'ft', 15, 'North American report NA-46-130');
  add('Full turn at 500 ft, 9,550 lb', 20.5, turn(500, 9550, true).s, 's', 8, 'DCS player test (no wartime figure found)');
  return rows;
}
if (require.main === module) {
  const rows = table(); for (const r of rows) console.log((r.ok ? 'ok  ' : 'MISS'), r.test.padEnd(56), String(r.ref).padStart(6), String(r.got).padStart(6), r.unit.padEnd(6), (r.diff > 0 ? '+' : '') + r.diff + '%');
  console.log('roll deg/s', [150, 200, 250, 300, 350, 400].map(v => v + ':' + roll(v, 10000).toFixed(0)).join('  '));
  if (process.argv.includes('--write')) {
    const root = path.join(__dirname, '..');
    fs.writeFileSync(path.join(root, 'data/performance.js'), '/* Generated by tools/bench.js. Do not edit by hand. */\n(typeof self !== "undefined" ? (self.WW = self.WW || {}) : module.exports).performance = ' + JSON.stringify(rows, null, 1) + ';\n');
    fs.writeFileSync(path.join(root, 'docs/PERFORMANCE.md'), '# Flight tests: P-51D\n\nGenerated by `node tools/bench.js --write`. The simulated aircraft is flown by an autopilot through each test.\n\n| Test | Published | Simulator | Difference | Allowed | Source |\n|---|---|---|---|---|---|\n' + rows.map(r => `| ${r.test} | ${r.ref} ${r.unit} | ${r.got} ${r.unit} | ${r.diff > 0 ? '+' : ''}${r.diff}% | ±${r.tol}%${r.ok ? '' : ' **(missed)**'} | ${r.source} |`).join('\n') + '\n');
  }
}
