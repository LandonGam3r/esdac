/* P-51D-15, V-1650-7. SI units unless a name says otherwise. Bump `schema` when the
 * shape of this file changes. `source` marks each block: "report" = published figure,
 * "estimate" = engineering estimate, "tuned" = adjusted until the test bench matched. */
(function (root, factory) {
  const m = factory();
  if (typeof module === 'object' && module.exports) module.exports = m;
  else ((root.WW = root.WW || {}).aircraft = root.WW.aircraft || {}).p51d = m;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const LB = 0.45359237, D = Math.PI / 180;
  return {
    schema: 1, id: 'p51d', name: 'P-51D Mustang',
    /* Heights below are measured from the centre of gravity, which sits cgBelow metres under the fuselage reference line.
       Estimate from the main weights: engine and propeller near the line, wing, gear, guns and wing fuel 24 in below it. */
    cgBelow: 0.356,
    mass: { source: 'report', gross: 9760 * LB, fuel: 180 * 6 * LB },
    inertia: { source: 'estimate', xx: 10900, yy: 12600, zz: 22300, xz: 400 },
    wing: {
      source: 'manual AN 01-60JE-2 figures 1 and 2, p.1 (span, area, chords, height, dihedral, flap and aileron extent); estimate (foil)',
      span: 11.286, area: 22.30, rootChord: 2.642, tipChord: 1.256,
      x: 0.09, z: 0.317, dihedral: 5 * D, incRoot: 1.0 * D, incTip: -1.0 * D, sections: 7, oswald: 0.91,
      foil: { a0: 5.95, alpha0: -1.1 * D, clmax: 1.60, clmin: -1.05, cd0: 0.0062, k: 0.0030, clD: 0.25, cm0: -0.035, leftStall: 0.98, soft: 1.15 * D },
      aileron: { from: 0.61, to: 0.976, eff: 0.375, qRev: 52000, m0: 0.71, m1: 0.78 }, /* eff: roll helix 0.0048 per degree (NACA ACR on the XP-51), 90% of the wing model in R&M 2359; loss above Mach 0.71: R&M 2359 figure 4; qRev, where wing twist cancels the aileron: estimate */
      flap: { from: 0.10, to: 0.60, eff: 0.52, dClmax: 1.05, dCd: 0.105, max: 47 * D }
    },
    htail: { source: 'manual p.1 and figure 2 (area, span, place); tuned (incidence)', span: 4.016, area: 3.81, x: -4.78, z: -0.699, inc: -1.0 * D,
      foil: { a0: 5.6, alpha0: 0, clmax: 1.15, clmin: -1.15, cd0: 0.0075, k: 0.008, clD: 0, cm0: 0, soft: 1.6 * D }, eff: 0.52, ar: 3.8 },
    vtail: { source: 'manual p.1 and figure 2 (area, place)', height: 1.50, area: 1.86, x: -5.28, z: -1.286, inc: 0.35 * D,
      foil: { a0: 5.6, alpha0: 0, clmax: 1.1, clmin: -1.1, cd0: 0.0075, k: 0.01, clD: 0, cm0: 0, soft: 2.2 * D }, eff: 0.64 /* rudder and munkYaw below fitted to R&M 2317 figure 12: 0.65 to 0.9 degrees of rudder for a degree of sideslip with a 9% larger fin */, ar: 2.2 },
    body: { source: 'tuned; munkYaw from R&M 2317', cdA: 0.207, sideArea: 5.6, sideCd: 0.75, sideX: -0.35, munkPitch: 4.2, munkYaw: 13.5, yawDamp: 95,
      gearCdA: 0.62, radiatorCdA: 0.0 },
    wave: { source: 'tuned', m0: 0.55, k1: 0.15, m1: 0.72, k2: 4.0 },
    controls: { source: 'manual p.100 to 113 (travel); aileron force: full travel needs about 50 lb near 300 mph (NACA roll curves of the P-51B); elevator: estimate that gives 6 to 9 lb for each g at speed, with the limit of 8 in the P-51H report as a check', aileron: 15 * D, elevUp: 30 * D, elevDown: 20 * D, rudder: 30 * D,
      lbAileron: 46, lbElevator: 154, floats: 0.72, rate: 4.5,
      qAileron: 10800, qElevator: 5200, qRudder: 4200 }, /* these three are read only by the first version in the browser (core/flightmodel.js) */
    engine: {
      source: 'report', name: 'Packard Merlin V-1650-7', gear: 0.479, idleRpm: 700, maxRpm: 3000,
      milMap: 61, wepMap: 67,
      /* bhp = k * (MAP - m0) * altitude factor * rpm/3000 */
      low: { k: 26.9, m0: 4, pCrit: 82800 }, high: { k: 21.3, m0: 1, pCrit: 45700 },
      ram: 0.80, altLoss: 0.045, switchUpHp: 40, frictionHp: 95, exhaustN: 0.45
    },
    prop: { source: 'report (type); estimate (losses)', diameter: 3.404, z: -0.321, blades: 4, inertia: 95, profile: 0.885,
      tipM0: 0.90, tipLoss: 0.62, cpFine: 0.045, jWind: 1.05, tilt: 1.75 * D /* thrust line 1 deg 45 min nose down: NAA drawing 102-00001, sheet HG 470 */ },
    gear: { source: 'manual figure 1 (places), p.129 (3 1/4 in of piston showing when loaded), p.157 (45 lb/sq in in the tyres); estimate (air spring, oil, tyre stiffness)', time: 9,
      wheels: [ { x: 0.72, y: -1.803, z: 1.695, k: 640000, c: 5200, brake: true, air: 7400, stroke: 0.200, room: 0.220 }, { x: 0.72, y: 1.803, z: 1.695, k: 640000, c: 5200, brake: true, air: 7400, stroke: 0.200, room: 0.220 },
                { x: -4.40, y: 0, z: 0.475, k: 260000, c: 4000, tail: true, air: 3000, stroke: 0.150, room: 0.170 } ],
      hard: [ [2.9, 0, -0.46], [-5.4, 0, -0.56], [0, -5.6, -0.18], [0, 5.6, -0.18], [0.5, 0, 0.52], [-1.2, 0, 0.77], [-0.8, 0, -1.27], [-5.9, 0, -2.12] ] },
    limits: { source: 'report', vne: 505 * 0.44704, gPos: 8, gNeg: -4, flapSpeed: [ [10, 400], [20, 275], [30, 225], [40, 180], [50, 165] ], gearSpeed: 170 * 0.44704 }
  };
});
