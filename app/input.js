/* Keyboard, mouse, touch and joystick, all turned into the same few numbers. */
(function (root) {
  'use strict';
  const WW = root.WW = root.WW || {}, cl = (x, a, b) => x < a ? a : x > b ? b : x;
  function create(el, cfg, act) {
    const keys = new Set(), st = { roll: 0, pitch: 0, yaw: 0, throttle: 0.7, brake: 0, mx: 0, my: 0, lookX: 0, lookY: 0, dragging: false, padError: null, touch: null };
    const once = { KeyG: 'gear', KeyV: 'flapDown', KeyC: 'flapUp', KeyT: 'wep', KeyH: 'help', KeyL: 'level', KeyP: 'pause', KeyM: 'mute', KeyU: 'units', Digit1: 'view1', Digit2: 'view2', Digit3: 'view3', Tab: 'nextView', Backspace: 'restart', Escape: 'menu', KeyK: 'log' };
    const flying = new Set(['KeyW', 'KeyA', 'KeyS', 'KeyD', 'KeyQ', 'KeyE', 'KeyR', 'KeyF', 'KeyB', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space', 'Comma', 'Period', 'BracketLeft', 'BracketRight', 'Semicolon', 'Quote']);
    addEventListener('keydown', e => { if (e.ctrlKey || e.metaKey || e.altKey || /INPUT|SELECT|TEXTAREA/.test(e.target.tagName)) return; if (!act.active()) { if (e.code === 'Escape') act.on('menu'); return; } if (once[e.code]) { e.preventDefault(); if (!e.repeat) act.on(once[e.code]); } else if (flying.has(e.code)) { e.preventDefault(); keys.add(e.code); } });
    addEventListener('keyup', e => keys.delete(e.code)); addEventListener('blur', () => keys.clear());
    el.addEventListener('pointermove', e => { const r = el.getBoundingClientRect(), k = Math.min(r.width, r.height) * 0.42; if (e.pointerType === 'mouse') { st.mx = cl((e.clientX - r.left - r.width / 2) / k, -1, 1); st.my = cl((e.clientY - r.top - r.height / 2) / k, -1, 1); } if (st.dragging) { st.lookX = cl(st.lookX - e.movementX * 0.005, -2.9, 2.9); st.lookY = cl(st.lookY - e.movementY * 0.005, -1.2, 1.3); } });
    el.addEventListener('pointerdown', e => { if (e.pointerType === 'mouse' && (e.button === 2 || cfg().source !== 'mouse')) { st.dragging = true; try { el.setPointerCapture(e.pointerId); } catch (x) { /* fine */ } } }); addEventListener('pointerup', () => { st.dragging = false; }); el.addEventListener('contextmenu', e => e.preventDefault());
    el.addEventListener('wheel', e => { e.preventDefault(); act.zoom(e.deltaY); }, { passive: false }); el.addEventListener('dblclick', () => { st.lookX = st.lookY = 0; });
    const pads = () => { try { st.padError = null; return [...navigator.getGamepads()].filter(Boolean); } catch (e) { st.padError = 'blocked'; return []; } };
    const shape = v => { const S = cfg().stick, a = Math.abs(v), x = a < S.deadzone ? 0 : (a - S.deadzone) / (1 - S.deadzone); return Math.sign(v) * (x * (1 - S.curve) + x * x * x * S.curve); };
    function axis(p, m) { return m.axis === null || p.axes[m.axis] === undefined ? null : cl(p.axes[m.axis], -1, 1) * (m.invert ? -1 : 1); }
    let lastThr = null, btn = [];
    function update(dt) {
      const C = cfg(), k = c => keys.has(c) ? 1 : 0, go = (cur, tgt, up, down) => { const r = (tgt === 0 || Math.sign(tgt) !== Math.sign(cur) ? down : up) * dt; return cur + cl(tgt - cur, -r, r); };
      let roll = k('KeyD') + k('ArrowRight') - k('KeyA') - k('ArrowLeft'), pitch = k('KeyS') + k('ArrowDown') - k('KeyW') - k('ArrowUp'), yaw = k('KeyE') - k('KeyQ');
      const keyed = roll || pitch; st.yaw = go(st.yaw, cl(yaw, -1, 1), 2.2, 4);
      if (C.source === 'mouse' && !keyed && !st.dragging) { const sh = v => Math.sign(v) * Math.max(0, Math.abs(v) - 0.05) / 0.95; st.roll = sh(st.mx) * (0.5 + 0.5 * Math.abs(st.mx)); st.pitch = sh(st.my) * (0.5 + 0.5 * Math.abs(st.my)) * (C.invertMouse ? -1 : 1); }
      else if (st.touch) { st.roll = st.touch[0]; st.pitch = st.touch[1]; }
      else { st.roll = go(st.roll, cl(roll, -1, 1), 2.6, 5); st.pitch = go(st.pitch, cl(pitch, -1, 1), 1.7, 4); }
      st.throttle = cl(st.throttle + (k('KeyR') - k('KeyF')) * dt * 0.45, 0, 1); st.brake = go(st.brake, k('KeyB') || k('Space') ? 1 : 0, 2, 6);
      st.trimP = k('Semicolon') - k('Quote'); st.trimY = k('Period') - k('Comma'); st.rpm = k('BracketRight') - k('BracketLeft');
      if (C.source === 'stick') { const L = pads(), p = L.find(x => x.id === C.stick.device) || L[0]; if (p) {
        const S = C.stick, r = axis(p, S.roll), q = axis(p, S.pitch), y = axis(p, S.yaw), t = axis(p, S.throttle); if (r !== null && !keyed) st.roll = shape(r); if (q !== null && !keyed) st.pitch = shape(q); if (y !== null && !yaw) st.yaw = shape(y);
        if (t !== null) { if (lastThr === null || Math.abs(t - lastThr) > 0.015) { if (lastThr !== null) st.throttle = (t + 1) / 2; lastThr = t; } }
        const map = ['brake', 'gear', 'flapDown', 'flapUp', 'nextView', 'wep']; p.buttons.forEach((b, i) => { if (b.pressed && !btn[i] && map[i] && i) act.on(map[i]); btn[i] = b.pressed; }); if (p.buttons[0] && p.buttons[0].pressed) st.brake = 1; } }
      return st;
    }
    return { state: st, update, pads, reset() { keys.clear(); st.roll = st.pitch = st.yaw = st.brake = 0; lastThr = null; } };
  }
  WW.input = { create };
})(self);
