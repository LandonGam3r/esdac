/* Bf 109 K-4, DB 605 DB with MW 50, VDM 9-12159 propeller. SI units unless a name says otherwise. `source` as in p51d.js.
 * FIRST STAGE: flight and engine only. Shape, inside, damage and cockpit still have to be made. See docs/10-bf109.md. */
(function (root, factory) {
  const m = factory();
  if (typeof module === 'object' && module.exports) module.exports = m;
  else ((root.WW = root.WW || {}).aircraft = root.WW.aircraft || {}).bf109k4 = m;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const D = Math.PI / 180;
  return {
    schema: 1, id: 'bf109k4', name: 'Bf 109 K-4', cgBelow: 0.10,
    mass: { source: 'Messerschmitt A/IV/294/44 (3,400 kg); report (400 l of fuel)', gross: 3400, fuel: 296 },
    inertia: { source: 'estimate, scaled from the P-51; lighter in roll, for guns and fuel sit in the body', xx: 4400, yy: 7900, zz: 11500, xz: 150 },
    wing: { source: 'K-4 handbook part 5 (incidence 1 deg 42 min, slats ribs 8 to 13, ailerons ribs 9 to 13, flaps ribs 4 to 8); report (span, area, dihedral, 2R1 section 14.2 to 11.35%); A.I.2(g) 2G/GA 113/P (mean chord 5.7 ft, which with the area gives the chords); estimate (foil); measured in the wing drawing of the G parts list, page 208 (where slats, ailerons and flaps begin and end)',
      span: 9.924, area: 16.05, rootChord: 2.34, tipChord: 0.895, x: 0.00, z: 0.42, dihedral: 6.53 * D, incRoot: 1.7 * D, incTip: 1.7 * D, sections: 7, oswald: 0.80,
      foil: { a0: 5.85, alpha0: -1.6 * D, clmax: 1.56, clmin: -0.95, cd0: 0.0078, k: 0.0090, clD: 0.20, cm0: -0.030, leftStall: 0.985, soft: 1.3 * D },
      aileron: { from: 0.584, to: 0.89, eff: 0.33, qRev: 62000, m0: 0.72, m1: 0.79 }, flap: { from: 0.13, to: 0.59, eff: 0.48, dClmax: 0.95, dCd: 0.100, max: 40 * D } },
    htail: { source: 'A.I.2(g) 2G/GA 113/P (span 9.8 ft, tailplane 15.7 and elevator 9.25 sq ft); parts list p.340 (place); handbook (travel of the tailplane)', span: 2.99, area: 2.318, x: -5.20, z: -0.55, inc: 0.75 * D, /* with the trim wheel in the middle; set so that it flies level by itself near 450 km/h (e) */
      foil: { a0: 5.5, alpha0: 0, clmax: 1.1, clmin: -1.1, cd0: 0.0085, k: 0.009, clD: 0, cm0: 0, soft: 1.6 * D }, eff: 0.55, ar: 3.5 },
    vtail: { source: 'A.I.2(g): 13.4 sq ft on the G (1.245 m2); the taller tail of the K adds 12% (estimate)', height: 1.45, area: 1.40, x: -5.55, z: -0.95, inc: 1.2 * D,
      foil: { a0: 5.4, alpha0: 0, clmax: 1.1, clmin: -1.1, cd0: 0.0085, k: 0.011, clD: 0, cm0: 0, soft: 2.2 * D }, eff: 0.60, ar: 1.9 },
    body: { source: 'tuned to 595 km/h at sea level; estimate', cdA: 0.255, sideArea: 4.9, sideCd: 0.75, sideX: -0.30, munkPitch: 2.9, munkYaw: 6.5, yawDamp: 62, gearCdA: 0.50 },
    wave: { source: 'estimate: a thicker, older wing section than the Mustang, so the drag rise comes sooner', m0: 0.55, k1: 0.19, m1: 0.71, k2: 4.6 },
    controls: { source: 'handbook figure 26: ailerons 22 deg 40 min up and 11 deg 20 min down, elevator 27 up and 24 down, rudder 32, all with balance tabs; forces from RAE tests of the Me 109 E, lightened for those tabs (estimate)',
      aileron: 17 * D, elevUp: 27 * D, elevDown: 24 * D, rudder: 32 * D, lbAileron: 62, lbElevator: 200, floats: 0.55, rate: 4.5 },
    engine: { source: 'engine card 9-605 DB: 1,850 PS at 1.8 ata and 2,800 rpm, 1,600 PS at 6,000 m; 1,430 PS at 1.45 ata and 2,600 rpm, 1,285 PS at 6,800 m', name: 'Daimler-Benz DB 605 DB', gear: 0.5935, idleRpm: 700, maxRpm: 2800, milMap: 42.0, wepMap: 52.1,
      low: { k: 30.4, m0: -7.9, pCrit: 47200 }, high: { k: 30.4, m0: -7.9, pCrit: 47200 }, ram: 1.0, altLoss: 0, switchUpHp: 40, frictionHp: 95, exhaustN: 0.45 },
    prop: { source: 'report (VDM 9-12159, three blades, 3.0 m); estimate (losses)', diameter: 3.0, z: -0.02, blades: 3, inertia: 58, profile: 0.865, tipM0: 0.88, tipLoss: 0.70, cpFine: 0.045, jWind: 1.05, tilt: 0 },
    gear: { source: 'handbook (660 x 190 main tyres, 350 x 135 tail tyre); estimate (places, springs)', time: 8,
      wheels: [ { x: 0.78, y: -1.03, z: 1.72, k: 520000, c: 4200, brake: true, air: 5600, stroke: 0.20, room: 0.22 }, { x: 0.78, y: 1.03, z: 1.72, k: 520000, c: 4200, brake: true, air: 5600, stroke: 0.20, room: 0.22 }, { x: -5.27, y: 0, z: 0.45, k: 220000, c: 3200, tail: true, air: 2400, stroke: 0.14, room: 0.16 } ],
      hard: [ [2.5, 0, 0.45], [-5.4, 0, -0.30], [0, -4.9, -0.10], [0, 4.9, -0.10], [0.5, 0, 0.60], [-1.2, 0, 0.55], [-0.8, 0, -1.05], [-5.6, 0, -1.60] ] },
    type: { frame: 1, source: 'report (one lever, fluid coupling, slats, trimming tailplane +1 deg 10 min to -6 deg); estimate (the numbers beside them)', ratedRpm: 2800, inertia: 22.6, coupled: true, drop: 0.135, lever: true, cruiseRpm: 2600, bite: 1.0, thrustTop: 17500, propX: 2.35, exhaustX: 1.9,
      slatFrom: 0.512, slatTo: 0.89, slatLift: 0.36, slatOut: 11.5 * D, tailUp: 6 * D, tailDown: 1.17 * D, lbRudder: 150, ailUp: 1.333, ailDown: 0.667, slow: 0.13, clUse: 1.33, alphaUse: 14.6, gUse: 6.5 },
    limits: { source: 'report', vne: 850 / 3.6, gPos: 6.5, gNeg: -3, flapSpeed: [ [20, 400], [40, 250] ], gearSpeed: 350 / 3.6 }
  };
});
