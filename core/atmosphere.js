/* International Standard Atmosphere, 0-20 km. SI units. No dependencies. */
(function (root, factory) {
  const m = factory();
  if (typeof module === 'object' && module.exports) module.exports = m;
  else (root.WW = root.WW || {}).atmosphere = m;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const G = 9.80665, R = 287.053, GAMMA = 1.4, T0 = 288.15, P0 = 101325, RHO0 = 1.225, LAPSE = 0.0065;
  function at(h, out) {
    out = out || {};
    let T, p;
    if (h < 11000) { T = T0 - LAPSE * h; p = P0 * Math.pow(T / T0, G / (R * LAPSE)); }
    else { T = 216.65; p = 22632.06 * Math.exp(-G * (h - 11000) / (R * T)); }
    out.T = T; out.p = p; out.rho = p / (R * T); out.a = Math.sqrt(GAMMA * R * T);
    return out;
  }
  /* Impact pressure (what a pitot tube feels), compressible. */
  const impact = (p, M) => p * (Math.pow(1 + 0.2 * M * M, 3.5) - 1);
  /* Calibrated airspeed from impact pressure: this is what the airspeed dial shows. */
  const cas = qc => 340.294 * Math.sqrt(5 * (Math.pow(qc / P0 + 1, 2 / 7) - 1));
  /* True airspeed that gives a calibrated airspeed at an altitude. */
  function tasFromCas(vc, h) {
    const s = at(h), qc = impact(P0, vc / 340.294);
    return s.a * Math.sqrt(5 * (Math.pow(qc / s.p + 1, 2 / 7) - 1));
  }
  return { at, impact, cas, tasFromCas, G, RHO0, P0 };
});
