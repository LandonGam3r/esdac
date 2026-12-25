/* Flight help for keyboard, mouse and touch: turns a simple stick position into sensible
 * control movements. It keeps the nose where you leave it, stops just short of the stall
 * and works the rudder. It only moves the normal controls, so the physics stay the same. */
(function (root, factory) { const m = factory(); if (typeof module === 'object' && module.exports) module.exports = m; else (root.WW = root.WW || {}).assist = m; })
(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const cl = (x, a, b) => x < a ? a : x > b ? b : x, G = 9.80665;
  function create(ac) {
    const I = { p: 0, r: 0, y: 0, hi: 0, hdg: null }, c = ac.controls, s = ac.state;
    function sync() { I.p = s.defl[1]; I.r = s.defl[0]; I.y = s.defl[2]; I.hdg = null; }
    function direct(cmd) { c.pitch = cmd.pitch; c.roll = cmd.roll; c.yaw = cmd.yaw; }
    function apply(dt, cmd) {
      const o = ac.out; if (o.V === undefined) { direct(cmd); return; }
      if (s.onGround || o.ias < 38) { /* rolling: keep straight unless told to turn */
        if (cmd.yaw || !s.onGround) I.hdg = null; else if (I.hdg === null) { I.hdg = o.heading; I.hi = 0; }
        let e = I.hdg === null ? 0 : I.hdg - o.heading; if (e > Math.PI) e -= 2 * Math.PI; if (e < -Math.PI) e += 2 * Math.PI;
        I.hi = cl(I.hi + e * dt * 4 * Math.min(1, o.ias / 15), -0.6, 0.6); c.yaw = cl(cmd.yaw + (cmd.yaw ? 0 : e * 7 + I.hi) - s.w[2] * 2.2, -1, 1); c.roll = cl(cmd.roll - o.roll * 3 - s.w[0] * 0.8, -1, 1);
        /* tail held down when slow, then a slightly raised nose so it flies itself off */
        const nose = o.ias < 28 ? 0.35 : c.throttle > 0.5 ? cl((0.12 - o.pitch) * 4, -0.3, 0.5) : 0.1; c.pitch = cl(cmd.pitch + nose - s.w[1] * 1.6, -1, 1); I.p = c.pitch * 0.5; I.r = 0; I.y = c.yaw * 0.5; return;
      }
      const qb = 0.5 * o.rho * o.V * o.V, k = cl(7400 / qb, 0.12, 2.5), W = ac.data.wing, base = Math.cos(o.pitch) * Math.cos(o.roll);
      const mach = 1 - 0.42 * cl((o.mach - 0.28) / 0.42, 0, 1), avail = qb * W.area * (1.38 * mach + 0.45 * s.flap) / (s.mass * G), top = Math.min(7.5, avail * 0.95);
      const want = cl(cmd.pitch >= 0 ? base + cmd.pitch * Math.max(0, top - base) : base + cmd.pitch * (base + 2.5), -Math.min(3, avail * 0.6), Math.max(top, 0.2));
      /* never let the wing pass its stalling angle, whatever the stick asks */
      const aLim = (14.2 - 5 * cl((o.mach - 0.28) / 0.42, 0, 1)) / 57.3, e = Math.min(want - o.gLoad, (aLim - o.alpha - s.w[1] * 0.12) * 22), qRef = G * (want - base) / Math.max(o.V, 40);
      I.p = cl(I.p + e * dt * 0.30 * k, -0.9, 1); c.pitch = cl(I.p + e * 0.05 * k - (s.w[1] - qRef) * 0.45 * k, -1, 1);
      const free = Math.abs(cmd.roll) < 0.03, low = free && o.agl < 25 && s.gear > 0.5 && Math.abs(o.roll) < 0.6 ? -o.roll * 3.2 : 0; if (free && Math.abs(s.w[0]) < 0.3) I.r = cl(I.r - s.w[0] * dt * 0.9 * k, -0.5, 0.5); if (low) I.r = cl(I.r + low * dt, -0.5, 0.5); c.roll = cl(cmd.roll + low + I.r - (free ? s.w[0] * 0.5 * k : 0), -1, 1);
      if (!cmd.yaw) I.y = cl(I.y + o.beta * dt * 2.5 * k, -1, 1); c.yaw = cl(cmd.yaw * 0.8 + I.y + (cmd.yaw ? 0 : o.beta * 1.6 * k) - s.w[2] * 0.25 * k * (Math.abs(o.roll) < 0.3 ? 1 : 0), -1, 1);
    }
    return { apply, sync, direct, I };
  }
  return { create };
});
