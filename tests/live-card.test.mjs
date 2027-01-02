import test from "node:test"; import assert from "node:assert"; import { answer } from "../server/live-card.mjs"; import { inflateSync } from "node:zlib";
const get = q => answer("https://x/card.png?" + q);
test("the live picture is a real PNG, whatever the address says", async () => { for (const q of ["", "a=2870&v=131&g=4.8&b=30&p=-10&w=0.9&f=62&k=1.3&n=NORA+FELD&u=m", "a=NaN&v=1e99&b=-1e9&p=zzz&n=%3Cscript%3E&k=../..", "n=" + "A".repeat(5000)]) { const r = await get(q), b = Buffer.from(await r.arrayBuffer()); assert.equal(r.headers.get("content-type"), "image/png"); assert.equal(b.subarray(1, 4).toString(), "PNG"); const i = b.indexOf("IDAT"), n = b.readUInt32BE(i - 4); assert.equal(inflateSync(b.subarray(i + 4, i + 4 + n)).length, 257 * 512); } });
test("other moments give other pictures", async () => { const a = Buffer.from(await (await get("b=0")).arrayBuffer()), b = Buffer.from(await (await get("b=30")).arrayBuffer()); assert.ok(!a.equals(b)); });
test("other addresses and methods are refused", async () => { assert.equal((await answer("https://x/etc")).status, 404); });

test("a clip and its small picture in one upload, and an R2 bucket instead of KV", async () => {
  const { clips, part } = await import("../server/live-card.mjs"); const box = new Map(); let puts = 0;
  const FILM = { get: async k => box.has(k) ? { arrayBuffer: async () => box.get(k), text: async () => String(box.get(k)) } : null, put: async (k, v) => { puts++; box.set(k, v); } };
  const webp = n => { const b = new Uint8Array(n); b.set(new TextEncoder().encode("RIFF")); b.set(new TextEncoder().encode("WEBP"), 8); b[20] = n & 255; return b; }, a = webp(300), b = webp(120), two = new Uint8Array(428); two.set(a); two.set(b, 300); two.set(new TextEncoder().encode("ESD2"), 420); new DataView(two.buffer).setUint32(424, 300, true);
  const url = "https://x/c/0123456789abcdef.webp", H = { authorization: "Bearer " + "a".repeat(48) }; const w = await clips(new Request(url, { method: "PUT", headers: H, body: two }), { FILM }); assert.equal(w.status, 201); assert.equal(w.headers.get("x-film"), "2"); assert.equal(puts, 2); // the owner and the clip
  assert.deepEqual(new Uint8Array(await (await clips(new Request(url), { FILM })).arrayBuffer()), a); assert.deepEqual(new Uint8Array(await (await clips(new Request(url.replace(".webp", ".s.webp")), { FILM })).arrayBuffer()), b);
  two[424] = 255; two[425] = 255; assert.equal(part(two.buffer, true), null); assert.equal(part(a.buffer, true), null); assert.equal((await clips(new Request(url, { method: "PUT", headers: { authorization: "Bearer " + "b".repeat(48) }, body: a }), { FILM })).status, 401);
});
