'use strict';
const test = require('node:test'), assert = require('node:assert');
const B = require('../tools/bench.js'), F = require('../core/flightmodel.js'), A = require('../core/atmosphere.js'), P51 = require('../data/p51d.js');
const near = (a, b, tol, m) => assert.ok(Math.abs(a - b) <= tol, `${m || ''} got ${a}, wanted ${b} ±${tol}`);
const settle = (o, t = 20) => { const x = B.make(o); for (let i = 0; i < t / B.DT; i++) { x.ac.step(B.DT); x.ap.fly(B.DT, { alt: o.alt }); } return x; };

test('standard atmosphere matches the published table', () => {
  near(A.at(0).rho, 1.225, 0.001); near(A.at(5000).p, 54020, 60); near(A.at(11000).T, 216.65, 0.1);
  near(A.cas(A.impact(A.at(0).p, 100 / 340.294)), 100, 0.05); near(A.tasFromCas(100, 0), 100, 0.05);
});
test('every published figure is met within its limit', () => { const r = B.table(); assert.deepStrictEqual(r.filter(x => !x.ok).map(x => `${x.test}: ${x.got} vs ${x.ref}`), []); });
test('controls act in the right direction', () => {
  for (const [name, i] of [['roll', 0], ['pitch', 1], ['yaw', 2]]) { const { ac } = settle({ alt: 2000, tas: 120, pitch: 0.03, ctl: { throttle: 0.6 } }); const w0 = ac.state.w[i]; ac.controls[name] += 0.3; for (let t = 0; t < 0.3; t += B.DT) ac.step(B.DT); assert.ok(ac.state.w[i] > w0 + 0.03, name); }
});
test('nose settles again after a tug on the stick', () => {
  const { ac } = settle({ alt: 2000, tas: 130, pitch: 0.03, ctl: { throttle: 0.75 } }, 40), p = ac.controls.pitch;
  ac.controls.pitch = p + 0.25; for (let t = 0; t < 0.4; t += B.DT) ac.step(B.DT); ac.controls.pitch = p; for (let t = 0; t < 3; t += B.DT) ac.step(B.DT);
  near(ac.out.gLoad, 1, 0.12, 'g after 3 s'); near(ac.state.w[1], 0, 0.03, 'pitch rate');
});
test('sideways swing dies out after a rudder kick', () => {
  const { ac } = settle({ alt: 2000, tas: 125, pitch: 0.03, ctl: { throttle: 0.75 } }, 40), y = ac.controls.yaw; let early = 0, late = 0;
  for (let t = 0; t < 8; t += B.DT) { ac.controls.yaw = y + (t < 0.5 ? 0.5 : 0); ac.step(B.DT); const b = Math.abs(ac.out.beta); if (t < 1.5) early = Math.max(early, b); if (t > 6) late = Math.max(late, b); }
  assert.ok(late < early * 0.25, `${late} vs ${early}`);
});
test('losing the outer left wing rolls the aircraft left (ready for milestone 3)', () => {
  const { ac } = settle({ alt: 2000, tas: 130, pitch: 0.03, ctl: { throttle: 0.75 } }); ac.sections.filter(s => s.kind === 'wing' && s.side < 0).slice(-3).forEach(s => { s.health = 0; });
  for (let t = 0; t < 0.6; t += B.DT) ac.step(B.DT); assert.ok(ac.state.w[0] < -0.4, 'roll rate ' + ac.state.w[0]);
});
test('parks on its wheels without sinking or bouncing', () => {
  const ac = F.create(P51, { ground: () => 22 }); ac.place({ alt: 23.6, tas: 0, pitch: 0.235 }); ac.state.gear = 1; Object.assign(ac.controls, { gearDown: true, throttle: 0, brake: 1 }); ac.state.rpm = 800;
  for (let t = 0; t < 8; t += 1 / 240) ac.step(1 / 240); assert.strictEqual(ac.state.crashed, null); assert.ok(ac.state.onGround); near(Math.hypot(...ac.state.vel), 0, 0.12, 'speed'); near(ac.out.agl, 1.38, 0.12, 'height');
});
test('survives a minute of random control abuse without breaking the maths', () => {
  let seed = 5; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647 * 2 - 1;
  for (let k = 0; k < 12; k++) { const ac = F.create(P51, { ground: () => -1e5 }); ac.place({ alt: 3000 + k * 500, tas: 40 + k * 18, pitch: rnd(), roll: rnd() * 3 });
    for (let i = 0; i < 60 * 240; i++) { if (i % 90 === 0) Object.assign(ac.controls, { roll: rnd(), pitch: rnd(), yaw: rnd(), throttle: Math.abs(rnd()), flap: Math.abs(rnd()), wep: rnd() > 0 }); ac.step(1 / 240); }
    assert.strictEqual(ac.state.crashed, null); assert.ok(ac.out.V < 420, 'speed ' + ac.out.V); assert.ok(Math.hypot(...ac.state.w) < 25, 'spin rate'); }
});
test('engine off: total energy only goes down', () => {
  const { ac } = B.make({ alt: 3000, tas: 130, ctl: { throttle: 0 } }); ac.state.fuel = 0; const e = () => 9.80665 * ac.out.alt + ac.out.V ** 2 / 2; for (let i = 0; i < 240; i++) ac.step(B.DT); let last = e();
  for (let i = 0; i < 20; i++) { for (let j = 0; j < 120; j++) ac.step(B.DT); assert.ok(e() < last); last = e(); }
});
