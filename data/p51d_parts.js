/* What is inside the P-51D, and what a bullet can hit. Inches, as in the manual AN 01-60JE-2 (1945):
 * FS fuselage station, BL right of the centreline, WL above the fuselage reference line.
 *   box  [fs0, fs1, bl0, bl1, wl0, wl1]     lean = how far FS moves for each inch of WL
 *   wing [bl0, bl1, chord0, chord1, t0, t1]  follows the wing: chord 0 to 1, thickness -1 (lower skin) to 1 (upper)
 *   line [[fs, bl, wl], ...], r              pipes, cables and long round things
 * stop  millimetres of armour steel that one metre of the part equals (steel plate = 1000)
 * hp    solid hits before it fails completely
 * at    where the position comes from: a page of the PDF scan, "p409", with "read" for figures measured by eye */
'use strict';
const both = (n, f) => [f(-1, 'l', 'Left', n), f(1, 'r', 'Right', n)];
const gunBL = [79.123, 87.091, 95.076], gunN = ['inboard', 'centre', 'outboard'];
const raw = require('./p51d_cables.json'), cables = Object.fromEntries(Object.entries(raw).filter(([k]) => k !== 'about').map(([k, l]) => [k, s => l.map(([f, b, w]) => [f, b * s, w])]));
const parts = [
  // ---- armour and glass
  { id: 'armour_seat', name: 'Seat armour, 5/16 in', sys: 'armour', box: [143, 143.3125, -9.5, 9.5, -9, 15], lean: 0.10, stop: 1000, hp: 99, at: 'p404, p409 thickness; read' },
  { id: 'armour_head', name: 'Head armour, 7/16 in', sys: 'armour', box: [145.4, 145.8375, -7, 7, 15, 31], lean: 0.10, stop: 1000, hp: 99, at: 'p404, p409 thickness; read' },
  { id: 'glass', name: 'Armoured windscreen, 1 1/2 in', sys: 'glass', box: [97.7, 100.4, -6.2, 6.2, 20.6, 30.8], lean: 1.6, stop: 230, hp: 12, at: 'p410: 1 1/2 in at 32 degrees, p20' },
  { id: 'armour_wind', name: 'Windscreen armour, 1/4 in', sys: 'armour', box: [96.5, 96.75, -15, 15, 12, 20.4], stop: 1000, hp: 99, at: 'p404; read' },
  { id: 'firewall_top', name: 'Firewall armour, 1/4 in', sys: 'armour', box: [89.2, 89.45, -16, 16, 8, 20], lean: 0.25, stop: 1000, hp: 99, at: 'p116: outer rim is armour, p404' },
  ...both('', (s, k, N) => ({ id: 'firewall_' + k, name: N + ' firewall armour, 1/4 in', sys: 'armour', box: [80, 80.25, s < 0 ? -17.2 : 10.5, s < 0 ? -10.5 : 17.2, -30, 8], lean: 0.25, stop: 1000, hp: 99, at: 'p116, p162' })),
  { id: 'armour_header', name: 'Header tank armour, 1/4 in', sys: 'armour', box: [-4.6, -4.35, -11, 11, -4, 12], stop: 1000, hp: 99, at: 'p404, p162' },
  // ---- engine: Packard V-1650-7
  { id: 'prop_gear', name: 'Propeller reduction gear', sys: 'gear', box: [-6, 7, -9, 9, -13, 6], stop: 170, hp: 7, at: 'p162 read' },
  { id: 'block', name: 'Crankcase', sys: 'block', box: [7, 48, -8.5, 8.5, -16, -1], stop: 150, hp: 9, at: 'p162 read' },
  ...both('', (s, k, N) => ({ id: 'bank_' + k, name: N + ' cylinder bank', sys: 'bank', box: [6, 48, s < 0 ? -13.5 : 1.5, s < 0 ? -1.5 : 13.5, -1, 15.5], stop: 130, hp: 6, at: 'p162 read' })),
  { id: 'blower', name: 'Supercharger and aftercooler', sys: 'blower', box: [48, 66, -11, 11, -10, 14], stop: 90, hp: 5, at: 'p162 read' },
  { id: 'carb', name: 'Carburettor and fuel pump', sys: 'carb', box: [52, 66, -7, 7, -22, -10], stop: 90, hp: 2, at: 'p233, p162 read' },
  // the mount: manual figure 165, catalogue figure 9; frame stations 3-7/16 and 48, bolts at the ends of the longerons (stations 80.75 and 75). n: element of the airframe model
  ...both('', (s, k, N) => { const j = +(s > 0), M = (id, name, kind, line, r, stop, hp) => ({ id: id + k, name: `${N} engine mount ${name}`, sys: 'mount', side: s, n: kind * 2 + j, line, r, stop, hp, at: 'p160, p162' }); return [
    M('beam_', 'beam', 0, [[4, s * 12, -14.5], [48, s * 14, -13.5]], 2.2, 45, 5), M('beam2_', 'beam', 1, [[48, s * 14, -13.5], [75, s * 13.3, -25]], 2.0, 45, 5), M('strut_', 'strut', 2, [[52, s * 14.2, -10.5], [80, s * 15.4, 11]], 1.3, 45, 3),
    M('lordf_', 'front bushing', 3, [[6, s * 9.2, -14], [10, s * 9.2, -12]], 1.7, 60, 2), M('lordr_', 'rear bushing', 4, [[44, s * 10.5, -14], [48, s * 10.5, -12]], 1.7, 60, 2), M('boltu_', 'upper bolt', 5, [[80, s * 15.5, 11], [83, s * 15.5, 11]], 0.7, 170, 1.5), M('boltl_', 'lower bolt', 6, [[74, s * 13.3, -25.5], [77, s * 13.3, -25.5]], 0.7, 170, 1.5)]; }).flat(),
  { id: 'duct', name: 'Carburettor air duct', sys: 'duct', box: [-3, 60, -6.5, 6.5, -26, -19.5], stop: 6, hp: 12, at: '102-00009 for the mouth; behind it p160, p218 read' },
  // ---- undercarriage, folded into the wing
  ...both('', (s, k, N) => ({ id: 'leg_' + k, name: N + ' landing gear strut', sys: 'leg', side: s, n: 0, line: [[86, s * 68, -22.7], [86.3, s * 48, -25]], r: 2.1, stop: 150, hp: 4, at: 'p123, p128' })),
  ...both('', (s, k, N) => ({ id: 'fork_' + k, name: N + ' landing gear piston and fork', sys: 'leg', side: s, n: 1, line: [[86.3, s * 48, -25], [86.6, s * 31, -23.5]], r: 1.6, stop: 160, hp: 3, at: 'p123, p128' })),
  ...both('', (s, k, N) => ({ id: 'tyre_' + k, name: N + ' tyre', sys: 'tyre', side: s, box: s < 0 ? [73.3, 98.5, -42, -15, -31, -23] : [73.3, 98.5, 15, 42, -31, -23], stop: 8, hp: 0.5, at: 'p20, p157: 27 in smooth contour' })),
  // ---- cooling
  { id: 'header', name: 'Coolant header tank', sys: 'coolant', box: [-4, 3, -10, 10, -3, 14], stop: 20, hp: 2, leak: 0.030, at: 'p253, p162' },
  { id: 'cool_out', name: 'Coolant pipe to the radiator', sys: 'coolant', line: [[50, -9, 6], [76, -11, -22], [120, -10, -29], [186, -8, -26]], r: 1.1, stop: 40, hp: 1, leak: 0.028, at: 'p253 read' },
  { id: 'cool_back', name: 'Coolant pipe from the radiator', sys: 'coolant', line: [[186, 8, -30], [120, 10, -30], [76, 11, -26], [40, 8, -19]], r: 1.1, stop: 40, hp: 1, leak: 0.028, at: 'p253 read' },
  { id: 'radiator', name: 'Coolant radiator', sys: 'coolant', box: [185, 199, -13, 13, -33.9, -14.4], stop: 45, hp: 4, leak: 0.016, at: 'p253, p256 read' },
  // ---- oil
  { id: 'oil_tank', name: 'Oil tank', sys: 'oil', box: [75, 88, -10, 10, -6, 18], stop: 18, hp: 3, leak: 0.018, at: 'p246, p162' },
  { id: 'oil_lines', name: 'Oil cooler pipes', sys: 'oil', line: [[62, 4, -20], [84, 5, -27], [120, 5, -31], [161, 4, -38]], r: 0.9, stop: 40, hp: 1, leak: 0.022, at: 'p246 read' },
  { id: 'oil_cooler', name: 'Oil cooler', sys: 'oil', box: [161, 170, -9.5, 9.5, -43, -36], stop: 60, hp: 3, leak: 0.014, at: 'p246, p253 read' },
  // ---- fuel. The fuselage tank was used first and is empty in a fight.
  ...both('', (s, k, N) => ({ id: 'tank_' + k, name: N + ' wing fuel tank, 92 gal', sys: 'fuel', side: s, wing: [3, 72, 0.29, 0.59, -0.82, 0.82], stop: 16, hp: 6, leak: 0.35, at: 'p233, p237, p21; rib at station 75 on p116' })),
  { id: 'tank_f', name: 'Fuselage fuel tank, 85 gal (empty)', sys: 'fuel_empty', box: [147, 176, -13, 13, -9, 17], stop: 5, hp: 6, at: 'p233, p235, p21' },
  { id: 'fuel_line', name: 'Fuel pipe to the engine', sys: 'fuel_line', line: [[112, -7, -26], [90, -9, -26], [66, -5, -20]], r: 0.7, stop: 35, hp: 0.5, at: 'p233 read' },
  // ---- pilot
  { id: 'pilot_head', name: 'Pilot', sys: 'pilot', box: [131, 139, -3.8, 3.8, 20, 31], stop: 20, hp: 1, at: 'estimate from p20, eye height p410' },
  { id: 'pilot_body', name: 'Pilot', sys: 'pilot', box: [130, 141, -8.5, 8.5, -4, 20], stop: 18, hp: 2, at: 'estimate' },
  { id: 'pilot_legs', name: 'Pilot', sys: 'pilot', box: [106, 130, -8, 8, -14, -2], stop: 18, hp: 4, at: 'estimate' },
  { id: 'panel', name: 'Instrument panel', sys: 'panel', box: [104, 108, -14, 14, -2, 13], stop: 25, hp: 3, at: 'p20 read' },
  { id: 'sight', name: 'Gunsight', sys: 'sight', box: [104, 110, -2.5, 2.5, 18, 27], stop: 40, hp: 1, at: 'p404, height p410' },
  // ---- controls: every surface has its own cables
  // the elevator has a double set (figure 108, four pulleys at the rear bulkhead); each pedal its own cable and a balance cable forward (figure 111); each aileron its own loop (104); trim cables: 109, 112. Heights read by eye
  ...both('', (s, k, N) => ({ id: 'elev_u' + k, name: N + ' elevator cable, up', sys: 'elevator', n: s < 0 ? 0 : 1, line: cables.elevUp(s), r: 0.35, stop: 90, hp: 0.3, at: 'p110' })),
  ...both('', (s, k, N) => ({ id: 'elev_d' + k, name: N + ' elevator cable, down', sys: 'elevator', n: s < 0 ? 2 : 3, line: cables.elevDown(s), r: 0.35, stop: 90, hp: 0.3, at: 'p110' })),
  ...both('', (s, k, N) => ({ id: 'rud_' + k, name: N + ' rudder cable', sys: 'rudder', n: s < 0 ? 4 : 5, side: s, line: cables.rudder(s), r: 0.35, stop: 90, hp: 0.3, at: 'p113' })),
  ...both('', (s, k, N) => ({ id: 'ail_' + k, name: N + ' aileron cable', sys: 'aileron', n: s < 0 ? 6 : 7, side: s, wing: [6, 166, 0.635, 0.650, -0.10, 0.10], stop: 90, hp: 0.3, at: 'p107: behind the rear spar' })),
  { id: 'trim_e', name: 'Elevator trim cable', sys: 'elevator', n: 8, line: cables.trimE(1), r: 0.35, stop: 90, hp: 0.3, at: 'p111' },
  { id: 'trim_r', name: 'Rudder trim cable', sys: 'rudder', n: 9, line: cables.trimR(1), r: 0.35, stop: 90, hp: 0.3, at: 'p114' },
  { id: 'trim_a', name: 'Aileron trim cable', sys: 'aileron', n: 10, side: -1, wing: [6, 140, 0.655, 0.668, -0.10, 0.10], stop: 90, hp: 0.3, at: 'p109, p101: left aileron only' },
  // ---- guns and ammunition
  ...both('', (s, k, N) => gunBL.map((b, i) => ({ id: `gun_${k}${i}`, name: `${N} ${gunN[i]} gun`, sys: 'gun', side: s, n: (s > 0 ? 3 : 0) + i, wing: [b - 1.9, b + 1.9, 0.02 + i * 0.015, 0.50 + i * 0.015, -0.35, 0.35], stop: 330, hp: 2, at: 'p410 station; p404' }))).flat(),
  ...both('', (s, k, N) => gunBL.map((b, i) => ({ id: `ammo_${k}${i}`, name: `${N} ${gunN[i]} ammunition`, sys: 'ammo', side: s, n: (s > 0 ? 3 : 0) + i, wing: [101, i === 0 ? 136 : 130, 0.31 + i * 0.07, 0.37 + i * 0.07, -0.65, 0.65], stop: 110, hp: 2, at: 'p404' }))).flat(),
  // ---- wing structure
  ...both('', (s, k, N) => ({ id: 'spar_' + k, name: N + ' main spar', sys: 'spar', side: s, wing: [0, 215, 0.245, 0.262, -0.96, 0.96], stop: 40, hp: 1, at: 'p88, p20' })),
  ...both('', (s, k, N) => ({ id: 'spar2_' + k, name: N + ' rear spar', sys: 'spar2', side: s, wing: [0, 200, 0.605, 0.615, -0.9, 0.9], stop: 25, hp: 1, at: 'p88' })),
  // ---- fuselage structure: four longerons
  ...both('', (s, k, N) => ({ id: 'long_u' + k, name: N + ' upper longeron', sys: 'longeron', side: s, line: [[90, s * 15.6, 11], [150, s * 15.4, 12], [200, s * 11, 13], [264, s * 6, 14], [310, s * 3.2, 13]], r: 0.8, stop: 90, hp: 4, at: 'p116' })),
  ...both('', (s, k, N) => ({ id: 'long_l' + k, name: N + ' lower longeron', sys: 'longeron', side: s, line: [[78, s * 13, -27], [150, s * 13.5, -25], [200, s * 10, -20], [264, s * 5, -8], [310, s * 2.4, -4]], r: 0.8, stop: 90, hp: 4, at: 'p116' })),
  // ---- systems
  { id: 'hydraulic', name: 'Hydraulic tank and pump', sys: 'hydraulic', box: [68, 75, -14, -6, -4, 10], stop: 35, hp: 1, at: 'p059 list; position estimate' },
  { id: 'radio', name: 'Radio', sys: 'radio', box: [180, 198, -8, 8, 6, 17], stop: 45, hp: 3, at: 'p371' },
  { id: 'battery', name: 'Battery', sys: 'battery', box: [199, 210, -6, 6, 6, 15], stop: 110, hp: 2, at: 'p350: on the radio shelf, behind the command radio; size estimate' },
  { id: 'generator', name: 'Generator', sys: 'battery', box: [38, 50, -17, -11.5, -9, -3], stop: 120, hp: 2, at: 'p341: left side of the engine; position estimate' },
  { id: 'oxygen', name: 'Oxygen bottles', sys: 'oxygen', box: [204, 228, -8, 8, -6, 6], stop: 50, hp: 1, at: 'p428 read' },
];
module.exports = { schema: 1, parts };
