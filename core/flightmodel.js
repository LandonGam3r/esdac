/* Six-degree-of-freedom flight model built from separate surface sections.
 * Pure physics: no drawing, input or timing code, so it can move to another engine.
 * World axes: north, east, down. Body axes: forward, right, down. SI units.
 * Every section makes its own lift and drag, so removing one (milestone 3) changes how
 * the aircraft flies without any special case. */
(function (root, factory) {
  const m = factory(typeof require === 'function' && typeof module === 'object' ? require('./atmosphere.js') : root.WW.atmosphere);
  if (typeof module === 'object' && module.exports) module.exports = m;
  else (root.WW = root.WW || {}).flight = m;
})(typeof self !== 'undefined' ? self : this, function (atmo) {
  'use strict';
  const { G } = atmo, HP = 745.7, LBF = 4.44822;
  const clamp = (x, a, b) => x < a ? a : x > b ? b : x;
  const lerp = (a, b, t) => a + (b - a) * t;

  function buildSections(d) {
    const S = [], w = d.wing, half = w.span / 2, n = w.sections;
    for (const side of [-1, 1]) for (let i = 0; i < n; i++) {
      const y0 = i / n, y1 = (i + 1) / n, ym = (y0 + y1) / 2;
      const chord = lerp(w.rootChord, w.tipChord, ym);
      const cover = (a, b) => clamp((Math.min(y1, b) - Math.max(y0, a)) / (y1 - y0), 0, 1);
      const cd = Math.cos(w.dihedral), sd = Math.sin(w.dihedral), y = ym * half;
      S.push({ kind: 'wing', name: (side < 0 ? 'left' : 'right') + ' wing ' + (i + 1), side, health: 1,
        r: [w.x, side * y * cd, w.z - y * sd], down: [0, side * sd, cd],
        area: chord * half / n, chord, inc: lerp(w.incRoot, w.incTip, ym), foil: w.foil,
        ail: cover(w.aileron.from, w.aileron.to), flap: cover(w.flap.from, w.flap.to), wash: clamp((1.75 - y0 * half) / (half / n), 0, 1) * 0.55, att: 1 });
    }
    const k = (w.area / 2) / S.slice(0, n).reduce((a, s) => a + s.area, 0);
    S.forEach(s => { s.area *= k; });
    const h = d.htail;
    for (const side of [-1, 1]) for (let i = 0; i < 2; i++)
      S.push({ kind: 'htail', name: (side < 0 ? 'left' : 'right') + ' tailplane ' + (i + 1), side, health: 1,
        r: [h.x, side * h.span / 2 * (i + 0.5) / 2, h.z], down: [0, 0, 1], area: h.area / 4 * (i ? 0.88 : 1.12), chord: h.area / h.span,
        inc: h.inc, foil: h.foil, wash: i ? 0.35 : 0.9, att: 1 });
    const v = d.vtail;
    for (let i = 0; i < 2; i++)
      S.push({ kind: 'vtail', name: 'fin ' + (i + 1), side: 0, health: 1, r: [v.x, 0, v.z - (i - 0.5) * v.height / 2], down: [0, 1, 0],
        area: v.area * (i ? 0.42 : 0.58), chord: v.area / v.height, inc: v.inc, foil: v.foil, wash: i ? 0.4 : 0.85, att: 1 });
    return S;
  }

  function create(data, opts) {
    opts = opts || {};
    const S = buildSections(data), E = data.engine, P = data.prop, C = data.controls;
    const propA = Math.PI * P.diameter * P.diameter / 4;
    const ground = opts.ground || (() => 0);
    const s = {
      pos: [0, 0, -1000], vel: [100, 0, 0], q: [1, 0, 0, 0], w: [0, 0, 0],
      mass: data.mass.gross, fuel: data.mass.fuel, burnFuel: true, time: 0,
      rpm: 2700, gear: 0, flap: 0, defl: [0, 0, 0], alphaI: 0, blower: 'low',
      crashed: null, onGround: false
    };
    /* stick: roll right +, pitch up +, yaw right +. All -1..1 */
    const ctl = { roll: 0, pitch: 0, yaw: 0, throttle: 0.7, rpm: 3000, wep: false, flap: 0, gearDown: false, brake: 0, trimPitch: 0, trimYaw: 0, trimRoll: 0 };
    const out = { sections: S }, air = {}, F = [0, 0, 0], M = [0, 0, 0], R = new Float64Array(9);

    function rot() {
      const [a, b, c, d] = s.q;
      R[0] = 1 - 2 * (c * c + d * d); R[1] = 2 * (b * c - a * d); R[2] = 2 * (b * d + a * c);
      R[3] = 2 * (b * c + a * d); R[4] = 1 - 2 * (b * b + d * d); R[5] = 2 * (c * d - a * b);
      R[6] = 2 * (b * d - a * c); R[7] = 2 * (c * d + a * b); R[8] = 1 - 2 * (b * b + c * c);
    }
    const push = (x, y, z, rx, ry, rz) => {
      F[0] += x; F[1] += y; F[2] += z;
      M[0] += ry * z - rz * y; M[1] += rz * x - rx * z; M[2] += rx * y - ry * x;
    };

    /* ---- engine: manifold pressure and power from intake pressure, blower gear, rpm ---- */
    function engine(dt, V, Mach) {
      const intake = air.p + E.ram * atmo.impact(air.p, Mach);
      const want = ctl.throttle <= 0 ? 0 : (ctl.wep ? E.wepMap : lerp(12, E.milMap, ctl.throttle));
      const rr = s.rpm / 3000;
      const gearPower = b => {
        const map = Math.max(8, Math.min(want || 9, Math.max(28 * intake / atmo.P0, E.wepMap * intake / b.pCrit * Math.pow(rr, 1.6))));
        const alt = 1 - E.altLoss * clamp((intake - b.pCrit) / 30000, 0, 1);
        return { map, hp: b.k * (map - b.m0) * alt * rr };
      };
      const lo = gearPower(E.low), hi = gearPower(E.high);
      if (s.blower === 'low' && hi.hp > lo.hp + E.switchUpHp) s.blower = 'high';
      else if (s.blower === 'high' && lo.hp > hi.hp) s.blower = 'low';
      const g = s.blower === 'low' ? lo : hi;
      let hp = g.hp - E.frictionHp * (1 - clamp((g.map - 9) / 12, 0, 1)) * (0.3 + rr * rr);
      if (s.fuel <= 0) hp = -E.frictionHp * rr;
      /* propeller governor holds rpm until the blades reach their fine-pitch stop */
      const nP = Math.cbrt(Math.max(hp, 0) * HP / (P.cpFine * air.rho * Math.pow(P.diameter, 5))) * 60 / E.gear;
      const nW = V / (P.jWind * P.diameter) * 60 / E.gear;
      const target = clamp(Math.min(ctl.rpm, Math.max(nP, nW, E.idleRpm)), 0, E.maxRpm);
      s.rpm += (target - s.rpm) * Math.min(1, dt * 2.2);
      if (s.burnFuel) { const f = Math.max(hp, 60) * 0.62 * 0.45359 / 3600 * dt; const b = Math.min(f, s.fuel); s.fuel -= b; s.mass -= b; }
      out.map = g.map; out.hp = hp; out.map_in = intake;
      return hp;
    }

    /* ---- propeller: momentum theory plus blade losses ---- */
    function propeller(hp, V, dens) {
      const n = s.rpm * E.gear / 60, tip = Math.hypot(Math.PI * n * P.diameter, V) / air.a;
      const eff = P.profile * (1 - P.tipLoss * Math.pow(Math.max(0, tip - P.tipM0), 1.5));
      let T = 0, vi = 0;
      if (hp > 0) {
        const pw = hp * HP * eff, k = 2 * dens * propA;
        /* solve k*vi*(V+vi)^2 = power for the added airspeed vi */
        vi = Math.cbrt(pw / k); if (V > 5) vi = Math.min(vi, pw / (k * V * V));
        for (let i = 0; i < 12; i++) { const a = V + vi, f = k * vi * a * a - pw; const d = f / (k * (a * a + 2 * vi * a)); vi -= d; if (Math.abs(d) < 1e-5) break; }
        T = k * vi * (V + vi);
        const ts = 21500 * Math.pow(dens / 1.225, 0.4); T = T / Math.pow(1 + Math.pow(T / ts, 6), 1 / 6); /* blades stall near standstill */
      } else T = 1.25 * hp * HP / Math.max(V, 25);
      out.thrust = T; out.vi = vi; out.propEff = hp > 1 ? T * V / (hp * HP) : 0;
      return T;
    }

    function section(sec, u, wd, delta, dClmax, extraCd, aInd, Mach, dt) {
      const f = sec.foil, beta = Math.sqrt(Math.max(0.40, 1 - Mach * Mach));
      const flow = Math.atan2(wd, u) - aInd, al = flow + sec.inc;
      const slope = f.a0 / beta, lin = slope * (al - f.alpha0 + delta);
      const mf = 1 - 0.42 * clamp((Mach - 0.28) / 0.42, 0, 1);
      const amax = (f.clmax * mf * (sec.side < 0 && f.leftStall ? f.leftStall : 1) + dClmax) / slope + f.alpha0 - delta;
      const amin = (f.clmin * mf + Math.min(0, delta) * 1.2) / slope + f.alpha0 - Math.max(0, delta);
      const x = Math.max(al - amax, amin - al) / f.soft;
      const want = 1 / (1 + Math.exp(clamp(x * 1.6, -30, 30)));
      sec.att = dt > 0 ? sec.att + (want - sec.att) * Math.min(1, dt * (want < sec.att ? 16 : 9)) : want;
      const at = sec.att, s2 = Math.sin(2 * al), s1 = Math.sin(al);
      const cl = at * clamp(lin, -3, 3) + (1 - at) * (1.25 * s2 * (1 - 0.25 * s1 * s1) + delta * 0.5);
      let cd = f.cd0 + f.k * (cl - f.clD) * (cl - f.clD) * at + (1 - at) * (0.02 + 1.75 * s1 * s1) + extraCd + waveDrag(Mach);
      const cm = f.cm0 - (1 - at) * 0.20 * s1 * 1.8 - delta * 0.55 * at;
      const area = sec.area * sec.health, q = 0.5 * out.rhoNow * (u * u + wd * wd) * area;
      const L = q * cl, Dg = q * cd, c = Math.cos(flow), sn = Math.sin(flow);
      const fx = L * sn - Dg * c, fd = -L * c - Dg * sn;
      push(fx, fd * sec.down[1], fd * sec.down[2], sec.r[0], sec.r[1], sec.r[2]);
      const m = q * cm * sec.chord; /* nose-up moment about the section's own span axis */
      M[1] += m * sec.down[2]; M[2] -= m * sec.down[1];
      sec.cl = cl; sec.alpha = al; return L;
    }
    const waveDrag = m => { const W = data.wave; return (m > W.m0 ? W.k1 * (m - W.m0) * (m - W.m0) : 0) + (m > W.m1 ? W.k2 * Math.pow(m - W.m1, 2) : 0); };

    function step(dt) {
      if (s.crashed) return out;
      rot();
      const h = -s.pos[2]; atmo.at(h, air); out.rhoNow = air.rho;
      const vb = [R[0] * s.vel[0] + R[3] * s.vel[1] + R[6] * s.vel[2], R[1] * s.vel[0] + R[4] * s.vel[1] + R[7] * s.vel[2], R[2] * s.vel[0] + R[5] * s.vel[1] + R[8] * s.vel[2]];
      const [p, q, r] = s.w, V = Math.hypot(vb[0], vb[1], vb[2]), Mach = V / air.a, qbar = 0.5 * air.rho * V * V;
      F[0] = F[1] = F[2] = M[0] = M[1] = M[2] = 0;

      /* flaps, gear and control surfaces move at a finite rate */
      s.flap += clamp(ctl.flap - s.flap, -dt * 0.12, dt * 0.12);
      s.gear += clamp((ctl.gearDown ? 1 : 0) - s.gear, -dt / data.gear.time, dt / data.gear.time);
      const lim = (v, qr) => Math.min(1, qr / Math.max(qbar, 1)) * v;
      const wantD = [lim(clamp(ctl.roll, -1, 1), C.qAileron) + ctl.trimRoll * 0.2, lim(clamp(ctl.pitch, -1, 1), C.qElevator) + ctl.trimPitch * 0.35, lim(clamp(ctl.yaw, -1, 1), C.qRudder) + ctl.trimYaw * 0.35];
      for (let i = 0; i < 3; i++) s.defl[i] += clamp(clamp(wantD[i], -1, 1) - s.defl[i], -C.rate * dt, C.rate * dt);
      const dA = s.defl[0] * C.aileron, dE = s.defl[1] * (s.defl[1] > 0 ? C.elevUp : C.elevDown), dR = s.defl[2] * C.rudder;

      /* power */
      const hp = engine(dt, Math.max(0, vb[0]), Mach), T = propeller(hp, Math.max(0, vb[0]), air.rho);
      const jet = hp > 0 ? E.exhaustN * hp * Math.pow(1.225 / air.rho, 0.25) * clamp(s.rpm / 3000, 0, 1) : 0;
      push(T * Math.cos(P.tilt), 0, T * Math.sin(P.tilt), 2.97, 0, P.z); push(jet, 0, 0, 2.6, 0, P.z);
      const om = Math.max(s.rpm, 100) * E.gear * 2 * Math.PI / 60, tq = hp * HP / om;
      M[0] -= tq;                                             /* propeller turns right, airframe rolls left */
      const H = P.inertia * om; M[1] -= r * H; M[2] += q * H; /* gyroscopic reaction */
      const aProp = clamp(Math.atan2(vb[2], Math.max(20, vb[0])), -0.5, 0.5), bProp = clamp(Math.atan2(vb[1], Math.max(20, vb[0])), -0.5, 0.5);
      const pf = Math.max(0, T) * P.diameter * 0.16; M[2] -= pf * aProp; M[1] += pf * bProp * -1; /* uneven blade loading */
      const vi = out.vi || 0, swirl = hp > 0 ? 0.42 * tq / (air.rho * propA * Math.max(25, vb[0] + vi) * 1.1) : 0;

      /* lifting sections */
      let lift = 0, wingArea = 0, minAtt = 1; const W = data.wing, fl = s.flap * W.flap.max, sf = Math.sin(fl);
      const agl = Math.max(0.5, h - ground(s.pos[0], s.pos[1])), hb = agl / W.span, ge = 1 / (1 + 0.065 / (hb * hb));
      const ailEff = W.aileron.eff * Math.max(0.1, 1 - qbar / W.aileron.qRev) * (1 - 0.5 * clamp((Mach - W.aileron.m0) / (W.aileron.m1 - W.aileron.m0), 0, 1.4));
      const aI = s.alphaI, downwash = 1.62 * aI;
      for (const sec of S) {
        const [x, y, z] = sec.r, wash = sec.wash * vi * (sec.kind === 'wing' ? 1.3 : 1.7);
        const u = vb[0] + q * z - r * y + wash, v = vb[1] + r * x - p * z, w = vb[2] + p * y - q * x;
        if (sec.kind === 'wing') {
          const dl = sec.ail * -sec.side * dA, d = dl * ailEff + sec.flap * W.flap.eff * Math.sin(Math.min(fl, 0.55)) * 0.95;
          lift += section(sec, u, v * sec.down[1] + w * sec.down[2], d, sec.flap * W.flap.dClmax * Math.min(1, sf / 0.72) + sec.flap * W.flap.eff * 0, sec.flap * W.flap.dCd * sf * sf + sec.ail * 0.012 * Math.abs(dl), aI, Mach, dt);
          wingArea += sec.area; if (sec.att < minAtt) minAtt = sec.att;
        } else if (sec.kind === 'htail') {
          const EASE = 0.25, a3 = sec.ind = (sec.ind || 0) + ((sec.cl || 0) / (Math.PI * data.htail.ar * 0.85) - (sec.ind || 0)) * EASE; // eased: it must not flutter from step to step
          section(sec, u, w, -dE * data.htail.eff, 0.25 * Math.abs(dE), 0.01 * dE * dE, downwash * ge + a3, Mach, dt);
        } else {
          const EASE = 0.25, a3 = sec.ind = (sec.ind || 0) + ((sec.cl || 0) / (Math.PI * data.vtail.ar * 0.85) - (sec.ind || 0)) * EASE; // eased: it must not flutter from step to step
          section(sec, u, v - swirl * sec.wash, dR * data.vtail.eff, 0.25 * Math.abs(dR), 0.01 * dR * dR, a3, Mach, dt);
        }
      }
      const CL = lift / Math.max(1, qbar * wingArea);
      const aiT = clamp(CL, -2.5, 2.5) / (Math.PI * W.span * W.span / wingArea * W.oswald) * ge;
      s.alphaI += (aiT - s.alphaI) * Math.min(1, dt * 25);

      /* fuselage, radiator, undercarriage */
      const B = data.body, qs = 0.5 * air.rho * V;
      const cda = B.cdA * (1 + waveDrag(Mach) / 0.012) + B.gearCdA * s.gear;
      push(-qs * vb[0] * cda, 0, 0, 0, 0, 0.1 + 0.9 * s.gear * B.gearCdA / cda);
      push(0, -0.5 * air.rho * Math.abs(vb[1]) * vb[1] * B.sideArea * B.sideCd - qbar * 0.55 * (V > 1 ? vb[1] / V : 0), -0.5 * air.rho * Math.abs(vb[2]) * vb[2] * 3.2, B.sideX, 0, 0);
      if (V > 1) { M[1] += qbar * B.munkPitch * vb[2] * vb[0] / (V * V); M[2] -= qbar * B.munkYaw * vb[1] * vb[0] / (V * V) + qbar * B.yawDamp * r / Math.max(V, 20); }

      out.aeroG = -(F[2]) / (s.mass * G);
      contact(h);
      out.gLoad = -F[2] / (s.mass * G); out.gSide = F[1] / (s.mass * G); out.gLong = F[0] / (s.mass * G);

      /* rigid-body motion */
      const im = 1 / s.mass;
      s.vel[0] += (R[0] * F[0] + R[1] * F[1] + R[2] * F[2]) * im * dt;
      s.vel[1] += (R[3] * F[0] + R[4] * F[1] + R[5] * F[2]) * im * dt;
      s.vel[2] += ((R[6] * F[0] + R[7] * F[1] + R[8] * F[2]) * im + G) * dt;
      for (let i = 0; i < 3; i++) s.pos[i] += s.vel[i] * dt;
      const I = data.inertia;
      const Lx = M[0] - (I.zz - I.yy) * q * r + I.xz * p * q, Ly = M[1] - (I.xx - I.zz) * p * r - I.xz * (p * p - r * r), Lz = M[2] - (I.yy - I.xx) * p * q - I.xz * q * r;
      const det = I.xx * I.zz - I.xz * I.xz;
      s.w[0] += (I.zz * Lx + I.xz * Lz) / det * dt; s.w[1] += Ly / I.yy * dt; s.w[2] += (I.xz * Lx + I.xx * Lz) / det * dt;
      const [a, b, c, d] = s.q, [wp, wq, wr] = s.w, k = dt / 2;
      s.q[0] = a + k * (-b * wp - c * wq - d * wr); s.q[1] = b + k * (a * wp + c * wr - d * wq);
      s.q[2] = c + k * (a * wq - b * wr + d * wp); s.q[3] = d + k * (a * wr + b * wq - c * wp);
      const nn = 1 / Math.hypot(s.q[0], s.q[1], s.q[2], s.q[3]); for (let i = 0; i < 4; i++) s.q[i] *= nn;
      s.time += dt;

      out.V = V; out.mach = Mach; out.ias = atmo.cas(atmo.impact(air.p, Mach)); out.alt = h; out.agl = agl; out.CL = CL;
      out.alpha = Math.atan2(vb[2], Math.max(1, vb[0])); out.beta = V > 5 ? Math.asin(clamp(vb[1] / V, -1, 1)) : 0;
      out.climb = -s.vel[2]; out.buffet = V > 25 ? clamp((0.86 - minAtt) / 0.5, 0, 1) : 0; out.rho = air.rho;
      out.pitch = Math.asin(clamp(-R[6], -1, 1)); out.roll = Math.atan2(R[7], R[8]); out.heading = Math.atan2(R[3], R[0]);
      if (!isFinite(s.pos[0] + s.w[0] + V)) s.crashed = 'numerical';
      return out;
    }

    /* ---- wheels and airframe against the ground ---- */
    function contact(h) {
      s.onGround = false;
      if (h - ground(s.pos[0], s.pos[1]) > 12) return;
      const world = r => [s.pos[0] + R[0] * r[0] + R[1] * r[1] + R[2] * r[2], s.pos[1] + R[3] * r[0] + R[4] * r[1] + R[5] * r[2], s.pos[2] + R[6] * r[0] + R[7] * r[1] + R[8] * r[2]];
      if (s.gear > 0.95) for (const g of data.gear.wheels) {
        const r = [g.x, g.y, g.z], w = world(r), pen = w[2] + ground(w[0], w[1]);
        if (pen <= 0) continue;
        s.onGround = true;
        const [p, q, rr] = s.w, vx = q * r[2] - rr * r[1], vy = rr * r[0] - p * r[2], vz = p * r[1] - q * r[0];
        const vn = s.vel[0] + R[0] * vx + R[1] * vy + R[2] * vz, ve = s.vel[1] + R[3] * vx + R[4] * vy + R[5] * vz, vd = s.vel[2] + R[6] * vx + R[7] * vy + R[8] * vz;
        if (vd > 6.5 && !g.tail) { s.crashed = 'Hit the ground too hard'; return; }
        const N = Math.max(0, g.k * pen + g.c * vd);
        /* wheel heading; the tail wheel is steered by the rudder pedals */
        const hd = Math.atan2(R[3], R[0]) - (g.tail ? ctl.yaw * 0.30 * (Math.hypot(vn, ve) < 30 ? 1 : 0.35) : 0), ch = Math.cos(hd), sh = Math.sin(hd);
        const vl = vn * ch + ve * sh, vs = -vn * sh + ve * ch;
        const mu = 0.022 + (g.brake ? 0.42 * ctl.brake : 0);
        const fl = -N * mu * clamp(vl / 0.4, -1, 1), fs = -N * (g.tail ? 0.6 : 0.75) * clamp(vs / 1.6, -1, 1);
        const wn = fl * ch - fs * sh, we = fl * sh + fs * ch;
        push(R[0] * wn + R[3] * we - R[6] * N, R[1] * wn + R[4] * we - R[7] * N, R[2] * wn + R[5] * we - R[8] * N, r[0], r[1], r[2]);
      }
      for (const r of data.gear.hard) { const w = world(r); if (w[2] + ground(w[0], w[1]) > 0) { s.crashed = r[0] > 2 ? 'Nose hit the ground' : Math.abs(r[1]) > 5 ? 'Wing hit the ground' : 'Hit the ground'; return; } }
    }

    function place(o) {
      const { alt = 1000, tas = 120, heading = 0, pitch = 0, roll = 0, north = 0, east = 0 } = o;
      s.pos = [north, east, -alt]; s.vel = [tas * Math.cos(heading), tas * Math.sin(heading), 0]; s.w = [0, 0, 0];
      const c = [Math.cos(roll / 2), Math.cos(pitch / 2), Math.cos(heading / 2)], n = [Math.sin(roll / 2), Math.sin(pitch / 2), Math.sin(heading / 2)];
      s.q = [c[0] * c[1] * c[2] + n[0] * n[1] * n[2], n[0] * c[1] * c[2] - c[0] * n[1] * n[2], c[0] * n[1] * c[2] + n[0] * c[1] * n[2], c[0] * c[1] * n[2] - n[0] * n[1] * c[2]];
      s.crashed = null; s.alphaI = 0; s.defl = [0, 0, 0]; S.forEach(x => { x.att = 1; x.cl = 0; });
    }
    return { data, state: s, controls: ctl, out, step, place, sections: S, rotation: R };
  }
  return { create, buildSections, clamp, lerp, version: '0.1.0' };
});
