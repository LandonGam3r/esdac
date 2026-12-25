/* A small autopilot. The test bench flies with it, the game uses it for "level the
 * aircraft", and the milestone 4 opponent will build on it. It only moves the same
 * controls a person has. */
(function (root, factory) {
  const m = factory();
  if (typeof module === 'object' && module.exports) module.exports = m;
  else (root.WW = root.WW || {}).pilot = m;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const clamp = (x, a, b) => x < a ? a : x > b ? b : x;
  function create(ac) {
    const I = { pitch: 0, yaw: 0, roll: 0, ias: 0 };
    const c = ac.controls, s = ac.state;
    function gainFor(o) { return clamp(9000 / Math.max(800, 0.5 * o.rho * o.V * o.V), 0.12, 3); }
    /* mode: {alt} hold altitude, {ias} hold airspeed with pitch, {pitch} hold attitude; roll: bank angle */
    function fly(dt, mode) {
      const o = ac.out; if (o.V === undefined) return;
      const k = gainFor(o);
      let theta = mode.pitch;
      if (mode.alt !== undefined) {
        const vs = clamp((mode.alt - o.alt) * 0.12, -12, 12), err = clamp((vs - o.climb) / Math.max(o.V, 40), -0.2, 0.2);
        I.pitch = clamp(I.pitch + err * dt * 0.5, -0.3, 0.45); theta = I.pitch + err * 1.1;
      } else if (mode.ias !== undefined) {
        const e = (o.ias - mode.ias) / 60, de = (o.ias - (I.last === undefined ? o.ias : I.last)) / dt; I.last = o.ias;
        I.ias = clamp(I.ias + e * dt * 0.10, -0.6, 0.8); theta = I.ias + e * 0.9 + clamp(de * 0.045, -0.2, 0.2);
      }
      const bank = mode.roll || 0, cr = Math.cos(o.roll);
      const e = clamp(theta - o.pitch, -0.35, 0.35);
      I.elev = clamp((I.elev || 0) + e * dt * 1.2 * k, -0.8, 0.8);
      c.pitch = clamp((e * 2.6 * k + I.elev - s.w[1] * 0.9 * k) * (Math.abs(cr) > 0.3 ? 1 : 0.5), -1, 1);
      let re = bank - o.roll; while (re > Math.PI) re -= 2 * Math.PI; while (re < -Math.PI) re += 2 * Math.PI;
      I.roll = clamp(I.roll + re * dt * 0.4 * k, -0.6, 0.6);
      c.roll = clamp(re * 1.5 * k - s.w[0] * 0.35 * k + I.roll, -1, 1);
      I.yaw = clamp(I.yaw + o.beta * dt * 2.5 * k, -1, 1);
      c.yaw = clamp(I.yaw + o.beta * 2.0 * k - s.w[2] * 0.3 * k * (bank ? 0 : 1), -1, 1);
    }
    return { fly, reset() { for (const k in I) I[k] = 0; delete I.last; }, I };
  }
  return { create };
});
