/* What is inside the Bf 109 K-4 and what a bullet can hit. Metres: s behind the firewall, y right of the middle, z below the centre of gravity (so up is negative).
 *   box [s0, s1, y0, y1, z0, z1], lean: how far s grows for each metre upwards
 *   wing [y0, y1, chord0, chord1, t0, t1] follows the wing, as in p51d_parts.js; line [[s, y, z], ...], r
 * stop, hp, leak, side, n, at: as in p51d_parts.js. Sources: HB = handbook K-4 (Werkschrift 2109, page of the scan), PL = parts list G (page), DB = Daimler-Benz teaching charts, AI = A.I.2(g) 2G/GA 113/P; read = measured by eye, (e) = estimate */
'use strict';
const both = f => [f(-1, 'l', 'Left'), f(1, 'r', 'Right')].flat();
const P = [
  // ---- armour
  { id: 'armour_seat', name: 'Seat back armour, 8 mm', sys: 'armour', box: [1.36, 1.368, -0.24, 0.24, -0.42, 0.18], lean: 0.10, stop: 1000, hp: 99, at: '(e)' },
  { id: 'armour_head', name: 'Head armour, 10 mm', sys: 'armour', box: [1.44, 1.45, -0.17, 0.17, -0.82, -0.44], lean: 0.10, stop: 1000, hp: 99, at: 'HB p22 read' },
  { id: 'armour_tank', name: 'Light metal plate behind the tank, 28 mm', sys: 'armour', box: [1.49, 1.518, -0.33, 0.33, -0.38, 0.44], stop: 260, hp: 99, at: 'PL p14 read; thickness (e)' },
  { id: 'glass', name: 'Armoured windscreen, 60 mm', sys: 'glass', box: [0.36, 0.42, -0.15, 0.15, -0.78, -0.47], lean: 1.3, stop: 230, hp: 12, at: 'HB p10 read; thickness (e)' },
  // ---- engine: DB 605 DB, hanging cylinders
  { id: 'prop_gear', name: 'Propeller reduction gear', sys: 'gear', box: [-2.02, -1.72, -0.20, 0.20, -0.22, 0.18], stop: 170, hp: 7, at: 'DB chart 6321 read' },
  { id: 'block', name: 'Crankcase', sys: 'block', box: [-1.72, -0.46, -0.20, 0.20, -0.42, -0.10], stop: 150, hp: 9, at: 'DB chart 6309 read' },
  ...both((g, k, N) => ({ id: 'bank_' + k, name: N + ' cylinder bank', sys: 'bank', side: g, box: [-1.70, -0.50, g < 0 ? -0.37 : 0.05, g < 0 ? -0.05 : 0.37, -0.10, 0.36], stop: 130, hp: 6, at: 'DB chart 6312 read' })),
  { id: 'blower', name: 'Supercharger and its fluid coupling', sys: 'blower', box: [-0.44, -0.06, -0.44, -0.04, -0.26, 0.14], stop: 90, hp: 5, at: 'DB chart 6314: on the left behind the engine' },
  { id: 'injection', name: 'Fuel injection pump', sys: 'carb', box: [-1.25, -0.60, -0.055, 0.055, 0.02, 0.18], stop: 110, hp: 2, at: 'DB chart 6313: between the cylinder rows' },
  ...both((g, k, N) => { const j = +(g > 0), M = (id, name, kind, line, r, stop, hp) => ({ id: id + k, name: `${N} engine bearer ${name}`, sys: 'mount', side: g, n: kind * 2 + j, line, r, stop, hp, at: 'PL p294 read' }); return [
    M('beam_', 'front part', 0, [[-1.55, g * 0.33, -0.06], [-0.70, g * 0.35, -0.08]], 0.045, 45, 5), M('beam2_', 'rear part', 1, [[-0.70, g * 0.35, -0.08], [0, g * 0.38, -0.20]], 0.045, 45, 5), M('strut_', 'strut', 2, [[-0.70, g * 0.35, -0.08], [0, g * 0.35, 0.36]], 0.022, 90, 3),
    M('lordf_', 'front rubber', 3, [[-1.48, g * 0.28, -0.10], [-1.38, g * 0.28, -0.10]], 0.04, 60, 2), M('lordr_', 'rear rubber', 4, [[-0.78, g * 0.28, -0.10], [-0.68, g * 0.28, -0.10]], 0.04, 60, 2), M('boltu_', 'upper fitting', 5, [[0, g * 0.38, -0.20], [0.06, g * 0.38, -0.20]], 0.02, 170, 1), M('boltl_', 'lower fitting', 6, [[0, g * 0.35, 0.36], [0.06, g * 0.35, 0.36]], 0.02, 170, 1)]; }),
  { id: 'duct', name: 'Supercharger air intake', sys: 'duct', box: [-0.55, -0.10, -0.62, -0.42, -0.24, 0.02], stop: 6, hp: 10, at: 'PL p288 read' },
  // ---- cooling
  ...both((g, k, N) => ({ id: 'rad_' + k, name: N + ' coolant radiator', sys: 'coolant', side: g, wing: [0.56, 1.42, 0.56, 0.76, -1.15, -0.25], stop: 20, hp: 4, leak: 0.034, at: 'HB p129: behind the spar between body and flaps; 18 dm2 each' })),
  ...both((g, k, N) => ({ id: 'header_' + k, name: N + ' coolant header tank', sys: 'coolant', side: g, box: [-1.62, -1.15, g < 0 ? -0.40 : 0.28, g < 0 ? -0.28 : 0.40, -0.34, -0.12], stop: 12, hp: 1.5, leak: 0.03, at: 'AI: two of 1.1 gal; place (e)' })),
  ...both((g, k, N) => ({ id: 'cool_' + k, name: N + ' coolant pipes', sys: 'coolant', side: g, line: [[-1.2, g * 0.38, 0.05], [0.05, g * 0.40, 0.34], [0.60, g * 0.50, 0.44], [1.15, g * 0.75, 0.44]], r: 0.026, stop: 40, hp: 1, leak: 0.028, at: 'PL p300 read' })),
  { id: 'oil_tank', name: 'Oil tank', sys: 'oil', box: [-2.22, -1.98, -0.30, 0.30, -0.36, -0.10], stop: 15, hp: 2, at: 'HB, PL p308: ring behind the propeller; 37 l (AI)' },
  { id: 'oil_cooler', name: 'Oil cooler', sys: 'oil', box: [-1.42, -1.16, -0.22, 0.22, 0.42, 0.58], stop: 20, hp: 2, at: 'PL p290: under the engine; 8.5 dm2' },
  { id: 'oil_line', name: 'Oil pipes', sys: 'oil', line: [[-2.0, 0.10, -0.12], [-1.3, 0.16, 0.38], [-0.5, 0.14, 0.38]], r: 0.016, stop: 40, hp: 1, at: '(e)' },
  // ---- fuel and water-methanol
  { id: 'tank_top', name: 'Main tank behind the seat', sys: 'fuel', side: -1, box: [1.06, 1.48, -0.32, 0.32, -0.30, 0.20], lean: 0.25, stop: 14, hp: 7, at: 'PL p28; 400 l in all (AI)' },
  { id: 'tank_low', name: 'Main tank under the seat', sys: 'fuel', side: 1, box: [0.62, 1.46, -0.32, 0.32, 0.20, 0.44], stop: 14, hp: 7, at: 'PL p28' },
  { id: 'fuel_line', name: 'Fuel pipe to the engine', sys: 'fuel_line', line: [[0.70, -0.10, 0.36], [0.05, -0.12, 0.30], [-0.58, -0.04, 0.16]], r: 0.012, stop: 40, hp: 1, at: '(e)' },
  { id: 'mw_tank', name: 'MW 50 tank', sys: 'mw', box: [1.62, 2.10, -0.20, 0.20, -0.30, 0.02], stop: 12, hp: 3, leak: 0.03, at: 'G-14 card: filled behind the cabin on the right; 75 l; place (e)' },
  // ---- pilot and cockpit
  { id: 'pilot_head', name: 'Pilot, head', sys: 'pilot', box: [1.16, 1.36, -0.09, 0.09, -0.80, -0.56], stop: 20, hp: 1, at: '(e)' },
  { id: 'pilot_body', name: 'Pilot, body', sys: 'pilot', box: [1.06, 1.34, -0.21, 0.21, -0.56, 0.04], stop: 12, hp: 1, at: '(e)' },
  { id: 'pilot_legs', name: 'Pilot, legs', sys: 'pilot', box: [0.18, 1.06, -0.20, 0.20, -0.12, 0.14], stop: 12, hp: 1, at: '(e)' },
  { id: 'panel', name: 'Instrument panel', sys: 'panel', box: [0.30, 0.34, -0.28, 0.28, -0.44, -0.12], stop: 40, hp: 5, at: 'HB part 9A, figure 1' },
  { id: 'sight', name: 'Revi 16 gun sight', sys: 'sight', box: [0.44, 0.58, 0.02, 0.14, -0.66, -0.48], stop: 40, hp: 1, at: '(e)' },
  // ---- controls: push rods to elevator and ailerons, cables to the rudder. n: what stops working, as for the P-51
  { id: 'rod_e', name: 'Elevator push rod', sys: 'elevator', n: 0, line: [[0.75, 0, 0.18], [1.55, 0, 0.36], [3.2, 0, 0.10], [5.0, 0, -0.30]], r: 0.016, stop: 60, hp: 1.6, at: 'HB p113' },
  ...both((g, k, N) => ({ id: 'rud_' + k, name: N + ' rudder cable', sys: 'rudder', n: g < 0 ? 4 : 5, side: g, line: [[0.25, g * 0.16, 0.16], [1.5, g * 0.34, 0.10], [3.3, g * 0.20, -0.14], [5.1, g * 0.07, -0.34]], r: 0.005, stop: 90, hp: 0.3, at: 'HB p123, figure 24' })),
  ...both((g, k, N) => ({ id: 'ail_' + k, name: N + ' aileron push rod', sys: 'aileron', n: g < 0 ? 6 : 7, side: g, wing: [0.5, 3.0, 0.47, 0.495, -0.3, 0.1], stop: 60, hp: 1.6, at: 'HB p125, figure 25' })),
  { id: 'trim_wheel', name: 'Tailplane trim cables', sys: 'elevator', n: 8, line: [[1.0, -0.33, -0.02], [3.2, -0.14, -0.22], [5.0, -0.05, -0.46]], r: 0.005, stop: 90, hp: 0.3, at: 'HB p119' },
  // ---- guns
  { id: 'mk108', name: 'MK 108, 30 mm', sys: 'gun', n: 0, box: [-0.30, 0.52, -0.07, 0.07, -0.10, 0.06], stop: 180, hp: 3, at: 'PL p16; length 1.05 m (e)' },
  { id: 'mk_barrel', name: 'Blast tube through the engine', sys: 'gear', line: [[-2.5, 0, -0.02], [-0.3, 0, -0.02]], r: 0.03, stop: 60, hp: 9, at: 'DB chart 6321' },
  { id: 'mk_ammo', name: '30 mm shells', sys: 'ammo30', n: 0, box: [0.10, 0.56, -0.36, -0.10, 0.10, 0.36], stop: 60, hp: 2, at: '(e): 65 rounds' },
  ...both((g, k, N) => ({ id: 'mg_' + k, name: N + ' MG 131, 13 mm', sys: 'gun', n: g < 0 ? 1 : 2, side: g, box: [-0.62, 0.30, g < 0 ? -0.20 : 0.10, g < 0 ? -0.10 : 0.20, -0.54, -0.44], stop: 150, hp: 2, at: 'HB p10, PL p16' })),
  ...both((g, k, N) => ({ id: 'mg_ammo_' + k, name: N + ' 13 mm belt', sys: 'ammo', n: g < 0 ? 1 : 2, side: g, box: [0.02, 0.20, g < 0 ? -0.40 : 0.06, g < 0 ? -0.06 : 0.40, -0.40, -0.14], stop: 70, hp: 2, at: '(e): 300 rounds each' })),
  // ---- structure
  ...both((g, k, N) => ({ id: 'spar_' + k, name: N + ' main spar', sys: 'spar', side: g, wing: [0.50, 4.45, 0.435, 0.465, -1, 1], stop: 120, hp: 9, at: 'PL p208; HB p129' })),
  ...both((g, k, N) => ({ id: 'aux_' + k, name: N + ' auxiliary spar', sys: 'spar2', side: g, wing: [1.45, 4.45, 0.733, 0.747, -1, 1], stop: 40, hp: 9, at: 'PL p208' })),
  ...both((g, k, N) => ({ id: 'long_u' + k, name: N + ' upper longeron', sys: 'longeron', side: g, line: [[1.515, g * 0.34, -0.40], [3.3, g * 0.20, -0.44], [5.0, g * 0.09, -0.46]], r: 0.014, stop: 90, hp: 4, at: 'HB p10' })),
  ...both((g, k, N) => ({ id: 'long_l' + k, name: N + ' lower longeron', sys: 'longeron', side: g, line: [[1.515, g * 0.26, 0.36], [3.3, g * 0.15, 0.14], [5.0, g * 0.07, -0.10]], r: 0.014, stop: 90, hp: 4, at: 'HB p10' })),
  // ---- undercarriage, folded outwards into the wing
  ...both((g, k, N) => ({ id: 'leg_' + k, name: N + ' landing gear strut', sys: 'leg', side: g, n: 0, wing: [0.55, 1.35, 0.26, 0.31, -0.8, 0], stop: 150, hp: 4, at: 'HB p35, PL p178' })),
  ...both((g, k, N) => ({ id: 'fork_' + k, name: N + ' landing gear piston and axle', sys: 'leg', side: g, n: 1, wing: [1.35, 1.62, 0.27, 0.31, -0.8, 0], stop: 160, hp: 3, at: 'PL p178' })),
  ...both((g, k, N) => ({ id: 'tyre_' + k, name: N + ' tyre', sys: 'tyre', side: g, wing: [1.20, 1.86, 0.10, 0.43, -1.0, -0.1], stop: 8, hp: 0.5, at: 'PL p208: wheel well between ribs 3 and 6; 660 mm' })),
  // ---- the rest
  { id: 'hydraulic', name: 'Hydraulic tank and pump', sys: 'hydraulic', box: [-0.30, -0.08, 0.08, 0.26, -0.20, 0.06], stop: 50, hp: 1, at: 'PL p96 read' },
  { id: 'generator', name: 'Generator', sys: 'battery', box: [-0.62, -0.44, 0.10, 0.28, -0.08, 0.10], stop: 90, hp: 2, at: 'DB chart 6310 read' },
  { id: 'battery', name: 'Battery', sys: 'battery', box: [2.45, 2.75, -0.14, 0.14, 0.00, 0.20], stop: 60, hp: 2, at: '(e)' },
  { id: 'radio', name: 'Radio FuG 16 ZY', sys: 'radio', box: [2.20, 2.60, -0.18, 0.18, -0.36, -0.10], stop: 60, hp: 3, at: 'PL p332 read' },
  { id: 'oxygen', name: 'Oxygen bottles', sys: 'oxygen', side: 1, wing: [3.0, 3.9, 0.52, 0.66, -0.5, 0.5], stop: 60, hp: 2, at: 'HB p129: right wing, ribs 9 to 12' },
];
module.exports = { schema: 1, parts: P };
