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
    mass: { source: 'report', gross: 9760 * LB, fuel: 180 * 6 * LB },
    inertia: { source: 'estimate', xx: 10900, yy: 12600, zz: 22300, xz: 400 },
    wing: {
      source: 'report (span, area, chords); estimate (rest)',
      span: 11.28, area: 21.65, rootChord: 2.60, tipChord: 1.26,
      x: 0.09, z: 0.45, dihedral: 5 * D, incRoot: 1.0 * D, incTip: -1.0 * D, sections: 7, oswald: 0.84,
      foil: { a0: 5.95, alpha0: -1.1 * D, clmax: 1.60, clmin: -1.05, cd0: 0.0062, k: 0.0045, clD: 0.18, cm0: -0.035, leftStall: 0.98, soft: 1.15 * D },
      aileron: { from: 0.56, to: 0.96, eff: 0.29 },
      flap: { from: 0.10, to: 0.55, eff: 0.52, dClmax: 1.05, dCd: 0.105, max: 50 * D }
    },
    htail: { source: 'report (area, span); estimate (arm)', span: 4.0, area: 4.22, x: -4.95, z: -0.10, inc: -1.0 * D,
      foil: { a0: 5.6, alpha0: 0, clmax: 1.15, clmin: -1.15, cd0: 0.0075, k: 0.008, clD: 0, cm0: 0, soft: 1.6 * D }, eff: 0.52, ar: 3.8 },
    vtail: { source: 'estimate', height: 1.55, area: 1.95, x: -5.15, z: -0.95, inc: 0.35 * D,
      foil: { a0: 5.6, alpha0: 0, clmax: 1.1, clmin: -1.1, cd0: 0.0075, k: 0.01, clD: 0, cm0: 0, soft: 2.2 * D }, eff: 0.58, ar: 2.2 },
    body: { source: 'tuned', cdA: 0.272, sideArea: 5.6, sideCd: 0.75, sideX: -0.35, munkPitch: 4.2, munkYaw: 6.0, yawDamp: 95,
      gearCdA: 0.62, radiatorCdA: 0.0 },
    wave: { source: 'tuned', m0: 0.55, k1: 0.085, m1: 0.72, k2: 3.2 },
    controls: { source: 'estimate', aileron: 15 * D, elevUp: 30 * D, elevDown: 20 * D, rudder: 30 * D,
      /* dynamic pressure above which the pilot's arm can no longer hold full travel */
      qAileron: 10800, qElevator: 5200, qRudder: 4200, rate: 4.5 },
    engine: {
      source: 'report', name: 'Packard Merlin V-1650-7', gear: 0.479, idleRpm: 700, maxRpm: 3000,
      milMap: 61, wepMap: 67,
      /* bhp = k * (MAP - m0) * altitude factor * rpm/3000 */
      low: { k: 26.9, m0: 4, pCrit: 82800 }, high: { k: 21.3, m0: 1, pCrit: 45700 },
      ram: 0.80, altLoss: 0.045, switchUpHp: 40, frictionHp: 95, exhaustN: 0.45
    },
    prop: { source: 'report (type); estimate (losses)', diameter: 3.404, blades: 4, inertia: 95, profile: 0.885,
      tipM0: 0.90, tipLoss: 0.62, cpFine: 0.045, jWind: 1.05 },
    gear: { source: 'estimate', time: 9,
      wheels: [ { x: 0.72, y: -1.80, z: 2.02, k: 190000, c: 17000, brake: true }, { x: 0.72, y: 1.80, z: 2.02, k: 190000, c: 17000, brake: true },
                { x: -4.75, y: 0, z: 0.98, k: 90000, c: 8000, tail: true } ],
      hard: [ [2.9, 0, -0.1], [-5.4, 0, -0.2], [0, -5.6, 0.0], [0, 5.6, 0.0], [0.5, 0, 0.95], [-1.5, 0, 1.0], [-0.8, 0, -1.25], [-5.4, 0, -1.9] ] },
    limits: { source: 'report', vne: 505 * 0.44704, gPos: 8, gNeg: -4, flapSpeed: [ [10, 400], [20, 275], [30, 225], [40, 180], [50, 165] ], gearSpeed: 170 * 0.44704 }
  };
});
