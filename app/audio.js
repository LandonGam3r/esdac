/* Engine, wind and stall buffet, made from oscillators and noise. No sound files. */
(function (root) {
  'use strict';
  const WW = root.WW = root.WW || {};
  function create() {
    let X = null, n = {};
    function start() {
      if (X) { X.resume(); return; } const A = root.AudioContext || root.webkitAudioContext; if (!A) return; X = new A(); n.out = X.createGain(); n.out.gain.value = 0; const comp = X.createDynamicsCompressor(); n.out.connect(comp).connect(X.destination);
      const len = X.sampleRate * 2, nb = X.createBuffer(1, len, X.sampleRate), d = nb.getChannelData(0); for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
      const noise = (type, f, q) => { const s = X.createBufferSource(); s.buffer = nb; s.loop = true; const b = X.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; const g = X.createGain(); g.gain.value = 0; s.connect(b).connect(g).connect(n.out); s.start(); return { b, g }; };
      /* a V-12 fires six times a turn; the lower orders give it its throb */
      const re = new Float32Array(26), im = new Float32Array(26); [[1, .34], [2, .22], [3, .75], [4, .18], [5, .16], [6, 1], [7, .14], [9, .42], [12, .5], [15, .18], [18, .24], [24, .12]].forEach(([k, a]) => { im[k] = a * Math.cos(k * 1.7); re[k] = a * Math.sin(k * 1.7); });
      const w = X.createPeriodicWave(re, im); n.eng = [0, 7].map(det => { const o = X.createOscillator(); o.setPeriodicWave(w); o.detune.value = det; o.start(); return o; }); n.lp = X.createBiquadFilter(); n.lp.type = 'lowpass'; n.lp.Q.value = .7; const sh = X.createWaveShaper(), cv = new Float32Array(257); for (let i = 0; i < 257; i++) { const v = i / 128 - 1; cv[i] = Math.tanh(v * 2.2); } sh.curve = cv; n.eg = X.createGain(); n.eng.forEach(o => o.connect(sh)); sh.connect(n.lp).connect(n.eg).connect(n.out);
      n.prop = noise('bandpass', 180, 1.1); n.wind = noise('bandpass', 900, .5); n.buf = noise('lowpass', 75, 1.5); n.exh = noise('bandpass', 420, .8);
    }
    function update(ac, vol, on, inside) {
      if (!X) return; const t = X.currentTime, s = ac.state, o = ac.out, set = (p, v) => p.setTargetAtTime(v, t, .05), load = Math.max(0, Math.min(1, ((o.map || 10) - 10) / 55)), r = s.crashed ? 0 : s.rpm / 60;
      set(n.out.gain, on ? vol * (inside ? .75 : 1) : 0); n.eng.forEach(e => set(e.frequency, Math.max(4, r))); set(n.lp.frequency, (inside ? 380 : 620) + load * (inside ? 700 : 1900)); set(n.eg.gain, r > 3 ? .13 + .24 * load : 0);
      set(n.prop.g.gain, r > 3 ? .10 + .22 * load : 0); set(n.prop.b.frequency, 60 + r * 3); set(n.exh.g.gain, r > 3 ? .05 + .10 * load : 0); const v = o.V || 0; set(n.wind.g.gain, Math.min(.5, (v / 190) ** 2 * (inside ? .20 : .32) + .06 * s.gear * v / 90)); set(n.wind.b.frequency, 450 + v * 6); set(n.buf.g.gain, (o.buffet || 0) * 1.3 + (s.onGround ? Math.min(.6, v / 60) : 0));
    }
    return { start, update };
  }
  WW.audio = { create };
})(self);
