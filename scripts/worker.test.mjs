// Offline tests for worker.js. Run with: node --test scripts/worker.test.mjs
// Every outside call is faked, so this never touches the live worker or real data.
import { test, beforeEach } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const source = readFileSync(new URL("../worker.js", import.meta.url), "utf8");
const worker = (await import("data:text/javascript;base64," + Buffer.from(source).toString("base64"))).default;

const env = {
  YOUTUBE_KEY: "yt", DRIVE_KEY: "dr", CALENDAR_KEY: "cal", FIREBASE_API_KEY: "fb", FCM_PROJECT_ID: "p",
  NEWCOMER_WEBHOOK_URL: "https://hook.test/", BOOKING_EMAIL_TO: "a@b.test", CANCELLATION_EMAIL_TO: "a@b.test",
};
const channel = "UC" + "a".repeat(22);
const liveSearch = `https://www.googleapis.com/youtube/v3/search?part=snippet&channelId=${channel}&eventType=live&type=video`;

let calls, routes, store;
beforeEach(() => {
  calls = [];
  routes = {};
  store = new Map();
  globalThis.caches = {
    default: {
      match: async (req) => store.get(req.url)?.clone(),
      put: async (req, res) => void store.set(req.url, res),
    },
  };
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), body: init?.body });
    const key = Object.keys(routes).find((k) => String(url).includes(k));
    if (!key) throw new Error("unexpected fetch: " + url);
    const value = routes[key];
    if (value instanceof Response) return value.clone();
    return typeof value === "string" ? new Response(value) : Response.json(value);
  };
});

const post = (body, e = env) =>
  worker.fetch(new Request("https://w.test/", { method: "POST", body: JSON.stringify(body) }), e);
const callsTo = (part) => calls.filter((c) => c.url.includes(part));

test("App Check is enforced once the project number is set", async () => {
  const locked = { ...env, FIREBASE_PROJECT_NUMBER: "1" };
  for (const service of ["youtube", "drive", "notify", "newcomer", "confessionEmail"]) {
    assert.equal((await post({ service }, locked)).status, 401, service);
  }
  assert.equal(calls.length, 0);
});

test("proxy refuses other hosts and paths", async () => {
  for (const endpoint of [
    "https://evil.test/drive/v3/files",
    "https://www.googleapis.com@evil.test/drive/v3/files",
    "https://www.googleapis.com/drive/v3/files/abc",
    "https://www.googleapis.com/drive/v3/files/../about",
  ]) {
    assert.equal((await post({ service: "drive", endpoint })).status, 400, endpoint);
  }
  assert.equal(calls.length, 0);
});

test("notifications need an admin", async () => {
  routes["accounts:lookup"] = { users: [{ localId: "u" }] };
  assert.equal((await post({ service: "notify", token: "t", message: "hi" })).status, 403);
});

test("live check returns the live video, uses no search quota, and is cached", async () => {
  routes["/playlistItems"] = { items: [{ contentDetails: { videoId: "old" } }, { contentDetails: { videoId: "now" } }] };
  routes["/videos"] = { items: [
    { id: "old", snippet: { title: "Old", liveBroadcastContent: "none" } },
    { id: "now", snippet: { title: "Liturgy", liveBroadcastContent: "live" } },
  ] };
  for (let i = 0; i < 3; i++) {
    const json = await (await post({ service: "youtube", endpoint: liveSearch })).json();
    assert.equal(json.items[0].id.videoId, "now");
  }
  assert.equal(calls.length, 2);
  assert.equal(callsTo("/search").length, 0);
});

test("other YouTube searches are refused", async () => {
  const endpoint = "https://www.googleapis.com/youtube/v3/search?q=anything";
  assert.equal((await post({ service: "youtube", endpoint })).status, 400);
  assert.equal(calls.length, 0);
});

test("new member values can't run as spreadsheet formulas", async () => {
  routes["hook.test"] = { ok: true };
  const form = { name: '=IMPORTXML("x")', phone: "(832) 555-0100", family: [{ name: " +1", role: "Son" }] };
  assert.equal((await post({ service: "newcomer", form })).status, 200);
  const sent = JSON.parse(calls[0].body);
  assert.equal(sent.name, `'=IMPORTXML("x")`);
  assert.equal(sent.phone, "(832) 555-0100");
  assert.equal(sent.family[0].name, "'+1");
});

test("booking again after cancelling still emails, but a replay does not", async () => {
  routes["accounts:lookup"] = { users: [{ localId: "u" }] };
  routes["api.resend.com"] = { id: "1" };
  const slot = (updateTime) => ({ updateTime, fields: { isBooked: { booleanValue: true }, bookedBy: { stringValue: "u" } } });
  const book = () => post({ service: "confessionEmail", token: "t", slotId: "s1", name: "A", phone: "1" });
  routes["firestore.googleapis.com"] = slot("2026-01-01T00:00:00Z");
  await book();
  await book();
  assert.equal(callsTo("resend").length, 1);
  routes["firestore.googleapis.com"] = slot("2026-01-01T00:05:00Z");
  await book();
  assert.equal(callsTo("resend").length, 2);
});

test("a booking email that failed can be sent again", async () => {
  routes["accounts:lookup"] = { users: [{ localId: "u" }] };
  routes["firestore.googleapis.com"] = { updateTime: "t", fields: { isBooked: { booleanValue: true }, bookedBy: { stringValue: "u" } } };
  const book = () => post({ service: "confessionEmail", token: "t", slotId: "s1", name: "A", phone: "1" });
  routes["api.resend.com"] = new Response("down", { status: 500 });
  assert.equal((await book()).status, 502);
  routes["api.resend.com"] = { id: "1" };
  assert.deepEqual(await (await book()).json(), { ok: true });
  assert.equal(callsTo("resend").length, 2);
});

test("an error from Google's App Check key server is not kept", async () => {
  const pair = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" }, true, ["sign", "verify"]);
  const jwk = { ...(await crypto.subtle.exportKey("jwk", pair.publicKey)), kid: "k" };
  const encode = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
  const head = encode({ alg: "RS256", typ: "JWT", kid: "k" }) + "." + encode({
    iss: "https://firebaseappcheck.googleapis.com/1", aud: ["projects/1"], exp: Date.now() / 1000 + 3600 });
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", pair.privateKey, new TextEncoder().encode(head));
  const token = head + "." + Buffer.from(signature).toString("base64url");
  // "other" isn't a real service, so 400 means the request got past App Check.
  const send = async () => (await worker.fetch(new Request("https://w.test/", {
    method: "POST", body: JSON.stringify({ service: "other" }), headers: { "X-Firebase-AppCheck": token },
  }), { ...env, FIREBASE_PROJECT_NUMBER: "1" })).status;
  routes["jwks"] = Response.json({ error: { code: 503 } }, { status: 503 });
  assert.equal(await send(), 401);
  routes["jwks"] = { keys: [jwk] };
  assert.equal(await send(), 400);
});

test("someone else's booking can't trigger an email", async () => {
  routes["accounts:lookup"] = { users: [{ localId: "attacker" }] };
  routes["firestore.googleapis.com"] = { fields: { isBooked: { booleanValue: true }, bookedBy: { stringValue: "u" } } };
  assert.equal((await post({ service: "confessionEmail", token: "t", slotId: "s1" })).status, 403);
});

test("a failed Q&A scrape is not cached", async () => {
  routes["qa.suscopts.org"] = "<html>maintenance</html>";
  assert.deepEqual(await (await post({ service: "dioceseQACategories" })).json(), []);
  assert.equal(store.size, 0);
  routes["qa.suscopts.org"] =
    '<dt class="cat"><a href="index.php?catid=7"><strong>Church &amp; State</strong> (3)</a></dt>';
  assert.equal((await (await post({ service: "dioceseQACategories" })).json())[0].name, "Church & State");
  assert.equal(store.size, 1);
});
