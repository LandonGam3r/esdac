import test from "node:test"; import assert from "node:assert"; import server, { join } from "../server/live-card.mjs";
test("the join page shows the technical document before the way in", async () => {
  const r = await server.fetch(new Request("https://x.dev/join/7kq2m9xa"), {}), t = await r.text(); assert.equal(r.status, 200); assert.ok(t.indexOf("docs/TECHNICAL.md") > 0 && t.indexOf("docs/TECHNICAL.md") < t.indexOf("esdac://join/7KQ2M9XA")); assert.match(r.headers.get("content-security-policy"), /default-src 'none'/); assert.ok(!/<script/i.test(t)); });
test("anything but a code is refused", () => { for (const c of ["", "7KQ2M9X", "7KQ2M9XAA", "7KQ2M9X0", "7KQ2M9XI", "%3Cscript", "7KQ2M9X%22", "../c/a", "7KQ2M9X\"", "٧KQ2M9XA"]) assert.equal(join("https://x.dev/join/" + c).status, 404, c); });
test("only for reading", async () => assert.equal((await server.fetch(new Request("https://x.dev/join/7KQ2M9XA", { method: "POST" }), {})).status, 405));
