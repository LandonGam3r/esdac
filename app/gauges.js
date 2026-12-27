/* The instrument panel, drawn on a canvas and shown in the cockpit. */
(function (root) {
  'use strict';
  const WW = root.WW = root.WW || {}, D = Math.PI / 180, MPH = 0.44704, FT = 0.3048;
  function create() {
    const c = document.createElement('canvas'); c.width = 1024; c.height = 512; const x = c.getContext('2d'), R = 112, at = i => [132 + (i % 4) * 253, 134 + (i / 4 | 0) * 246], INK = '#e9e6d2', Y = '#ffc52e';
    const bg = document.createElement('canvas'); bg.width = 1024; bg.height = 512; const b = bg.getContext('2d');
    b.fillStyle = '#1b1d1b'; b.fillRect(0, 0, 1024, 512); for (let i = 0; i < 5200; i++) { b.fillStyle = i % 2 ? 'rgba(255,255,255,.022)' : 'rgba(0,0,0,.10)'; b.fillRect(Math.random() * 1024, Math.random() * 512, 2, 2); }
    const p = (i, a, r) => { const [X, Yy] = at(i); return [X + Math.sin(a) * r, Yy - Math.cos(a) * r]; };
    function face(i, name, unit, marks) { const [X, Yy] = at(i), g = b.createRadialGradient(X - 30, Yy - 40, 10, X, Yy, R + 14); g.addColorStop(0, '#3a3d3a'); g.addColorStop(1, '#0c0d0c'); b.fillStyle = g; b.beginPath(); b.arc(X, Yy, R + 11, 0, 7); b.fill(); b.fillStyle = '#060706'; b.beginPath(); b.arc(X, Yy, R, 0, 7); b.fill();
      for (const s of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) { b.fillStyle = '#4b4e49'; b.beginPath(); b.arc(X + s[0] * 95, Yy + s[1] * 95, 6, 0, 7); b.fill(); }
      b.strokeStyle = b.fillStyle = INK; b.textAlign = 'center'; b.textBaseline = 'middle'; for (const m of marks) { b.lineWidth = m.big ? 4 : 2; b.strokeStyle = m.col || INK; b.beginPath(); b.moveTo(...p(i, m.a, R - 4)); b.lineTo(...p(i, m.a, R - (m.big ? 22 : 14))); b.stroke(); if (m.t !== undefined) { b.font = '600 23px "Barlow Semi Condensed",Arial Narrow,Arial'; b.fillText(m.t, ...p(i, m.a, R - 40)); } }
      b.font = '600 14px "Barlow Semi Condensed",Arial Narrow,Arial'; b.fillStyle = '#b9b7a4'; if (name) b.fillText(name, X, Yy + 38); if (unit) b.fillText(unit, X, Yy + 54); }
    const A = { asi: v => -160 * D + Math.min(v, 620) / 600 * 320 * D, map: v => -140 * D + (Math.max(10, Math.min(75, v)) - 10) / 65 * 280 * D, rpm: v => -150 * D + Math.min(v, 4500) / 4500 * 300 * D, vsi: v => -90 * D + Math.max(-6, Math.min(6, v)) / 6 * 165 * D };
    const range = (a, z, s) => { const o = []; for (let v = a; v <= z + 1e-9; v += s) o.push(v); return o; };
    face(0, 'AIRSPEED', 'MPH', [...range(0, 600, 20).map(v => ({ a: A.asi(v), big: v % 100 === 0, t: v % 100 === 0 ? v / 1 : undefined })), { a: A.asi(505), big: 1, col: '#e2402c' }]);
    face(1, 'ALTITUDE', '1000 FT', range(0, 9.8, .2).map(v => ({ a: v / 10 * 360 * D, big: Math.abs(v - Math.round(v)) < .01, t: Math.abs(v - Math.round(v)) < .01 ? Math.round(v) : undefined })));
    face(2, '', '', []); face(3, '', '', []);
    face(4, 'CLIMB', '1000 FT/MIN', range(-6, 6, .5).map(v => ({ a: A.vsi(v), big: v % 2 === 0, t: v % 2 === 0 ? Math.abs(v) : undefined })));
    face(5, '', '', [-1, 0, 1].map(v => ({ a: v * 24 * D, big: 1 })));
    face(6, 'MANIFOLD', 'IN. HG', [...range(10, 75, 5).map(v => ({ a: A.map(v), big: v % 10 === 0, t: v % 10 === 0 ? v : undefined })), { a: A.map(61), big: 1, col: '#e2402c' }, { a: A.map(67), big: 1, col: '#e2402c' }]);
    face(7, 'ENGINE', 'RPM × 100', [...range(0, 4500, 250).map(v => ({ a: A.rpm(v), big: v % 500 === 0, t: v % 1000 === 0 ? v / 100 : undefined })), { a: A.rpm(3000), big: 1, col: '#e2402c' }]);
    function hand(i, a, len, w, col) { const [X, Yy] = at(i); x.save(); x.translate(X, Yy); x.rotate(a); x.fillStyle = col || INK; x.beginPath(); x.moveTo(-w, 18); x.lineTo(-w, 0); x.lineTo(0, -len); x.lineTo(w, 0); x.lineTo(w, 18); x.fill(); x.fillStyle = '#222'; x.beginPath(); x.arc(0, 0, 8, 0, 7); x.fill(); x.restore(); }
    const clip = (i, f) => { const [X, Yy] = at(i); x.save(); x.beginPath(); x.arc(X, Yy, R - 2, 0, 7); x.clip(); x.translate(X, Yy); f(); x.restore(); };
    function draw(o, s) {
      x.drawImage(bg, 0, 0); hand(0, A.asi(o.ias / MPH), 88, 5); const ft = Math.max(0, o.alt / FT); hand(1, ft / 10000 * 2 * Math.PI, 54, 8); hand(1, ft / 1000 * 2 * Math.PI, 92, 4);
      clip(2, () => { x.save(); x.rotate(-o.roll); const y = o.pitch / D * 2.6; x.fillStyle = '#4f7ea8'; x.fillRect(-150, -300 + y, 300, 300); x.fillStyle = '#5d4a2f'; x.fillRect(-150, y, 300, 300); x.strokeStyle = '#fff'; x.lineWidth = 3; x.beginPath(); x.moveTo(-150, y); x.lineTo(150, y); x.stroke(); x.lineWidth = 2; for (const a of [-30, -20, -10, 10, 20, 30]) { x.beginPath(); x.moveTo(-22, y - a * 2.6); x.lineTo(22, y - a * 2.6); x.stroke(); } x.restore(); x.strokeStyle = Y; x.lineWidth = 6; x.beginPath(); x.moveTo(-64, 0); x.lineTo(-22, 0); x.lineTo(0, 13); x.lineTo(22, 0); x.lineTo(64, 0); x.stroke(); });
      clip(3, () => { const h = o.heading; x.save(); x.rotate(-h); x.fillStyle = x.strokeStyle = INK; x.textAlign = 'center'; x.textBaseline = 'middle'; x.font = '600 25px "Barlow Semi Condensed",Arial Narrow,Arial'; for (let a = 0; a < 360; a += 10) { x.save(); x.rotate(a * D); x.lineWidth = a % 30 ? 2 : 4; x.beginPath(); x.moveTo(0, -R + 6); x.lineTo(0, -R + (a % 30 ? 17 : 24)); x.stroke(); if (a % 30 === 0) x.fillText({ 0: 'N', 90: 'E', 180: 'S', 270: 'W' }[a] || a / 10, 0, -R + 42); x.restore(); } x.restore(); x.fillStyle = Y; x.beginPath(); x.moveTo(0, -62); x.lineTo(9, -40); x.lineTo(4, -40); x.lineTo(4, -4); x.lineTo(34, 10); x.lineTo(34, 19); x.lineTo(4, 14); x.lineTo(3, 34); x.lineTo(13, 42); x.lineTo(-13, 42); x.lineTo(-3, 34); x.lineTo(-4, 14); x.lineTo(-34, 19); x.lineTo(-34, 10); x.lineTo(-4, -4); x.lineTo(-4, -40); x.lineTo(-9, -40); x.fill(); });
      hand(4, A.vsi(o.climb / FT * 60 / 1000), 88, 5);
      const turn = o.V > 20 ? 9.81 * Math.tan(Math.max(-1.3, Math.min(1.3, o.roll))) / o.V : 0; hand(5, Math.max(-50, Math.min(50, turn / D * 8)) * D, 88, 5);
      clip(5, () => { x.strokeStyle = '#8b8a7a'; x.lineWidth = 27; x.lineCap = 'round'; x.beginPath(); x.arc(0, -70, 128, 63 * D, 117 * D); x.stroke(); const a = 90 * D + Math.max(-26, Math.min(26, (o.gSide || 0) / Math.max(.3, Math.abs(o.gLoad || 1)) / D * 1.6)) * D; x.fillStyle = '#0a0a0a'; x.beginPath(); x.arc(128 * Math.cos(a), -70 + 128 * Math.sin(a), 12, 0, 7); x.fill(); x.lineCap = 'butt'; });
      hand(6, A.map(o.map || 10), 88, 5); hand(7, A.rpm(s.rpm), 88, 5); x.textAlign = 'center'; x.textBaseline = 'middle';
      return c;
    }
    return { canvas: c, draw };
  }
  WW.gauges = { create };
})(self);
