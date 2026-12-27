/* Saved settings. Every shape change gets a new SCHEMA number and one step in MIGRATIONS,
 * so settings from any older version keep working. Never edit an old step. */
(function (root, factory) { const m = factory(); if (typeof module === 'object' && module.exports) module.exports = m; else (root.WW = root.WW || {}).settings = m; })
(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'ww2sim.settings', SCHEMA = 2;
  const defaults = () => ({ schema: SCHEMA, units: 'imperial', source: 'keyboard', help: true, sound: 0.6, quality: 'auto', invertMouse: false,
    stick: { device: null, roll: { axis: 0, invert: false }, pitch: { axis: 1, invert: false }, yaw: { axis: null, invert: false }, throttle: { axis: null, invert: true }, deadzone: 0.04, curve: 0.35 } });
  const MIGRATIONS = { /* from version : change */
    1: s => { s.sound = s.muted ? 0 : 0.6; delete s.muted; return s; } /* early builds stored only on/off */
  };
  const plain = x => x && typeof x === 'object' && !Array.isArray(x);
  function merge(base, extra) { for (const k in base) if (extra && k in extra) { if (plain(base[k])) { if (plain(extra[k])) merge(base[k], extra[k]); } else if (base[k] === null || extra[k] === null || typeof base[k] === typeof extra[k]) base[k] = extra[k]; } return base; }
  function upgrade(raw) {
    if (!plain(raw)) return defaults();
    let s = JSON.parse(JSON.stringify(raw)), v = Number.isInteger(s.schema) ? s.schema : 1;
    if (v > SCHEMA) return merge(defaults(), Object.assign(s, { schema: SCHEMA })); /* saved by a newer version: keep what we understand */
    while (v < SCHEMA) { s = MIGRATIONS[v](s); s.schema = ++v; }
    return merge(defaults(), s);
  }
  function load(store) { try { return upgrade(JSON.parse(store.getItem(KEY))); } catch (e) { return defaults(); } }
  function save(store, s) { try { store.setItem(KEY, JSON.stringify(s)); return true; } catch (e) { return false; } }
  return { KEY, SCHEMA, defaults, upgrade, load, save, MIGRATIONS };
});
