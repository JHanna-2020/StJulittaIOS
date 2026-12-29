// Cloudflare Worker for the St. Julitta app.
//
// Required secrets / vars (wrangler secret put …):
//   YOUTUBE_KEY, CALENDAR_KEY, DRIVE_KEY   Google API keys, each restricted to one API
//   FIREBASE_API_KEY                       Firebase Web API key (token lookup + Firestore reads)
//   FCM_PROJECT_ID                         Firebase project ID
//   FCM_CLIENT_EMAIL, FCM_PRIVATE_KEY      Service account for FCM sends
//   RESEND_API_KEY                         Resend API key
//
// Also required:
//   FIREBASE_PROJECT_NUMBER   Needed for App Check verification (GCM_SENDER_ID in GoogleService-Info.plist)
//
// Optional:
//   APPCHECK_ENFORCE          App Check is enforced by default once FIREBASE_PROJECT_NUMBER is set;
//                             set to "false" only as a temporary escape hatch
//   ALLOW_LEGACY_EMAIL        "true" to accept unauthenticated confession emails from very old app versions
//                             (off by default — leave it off)
//   NEWCOMER_WEBHOOK_URL      Google Apps Script web-app URL that stores new member forms (keep secret)
//   BOOKING_EMAIL_TO          Recipient of new-booking emails
//   CANCELLATION_EMAIL_TO     Recipient of cancellation emails
//   EMAIL_FROM                Sender address (verify your domain in Resend first)

const GOOGLE_ORIGIN = "https://www.googleapis.com";

// Only these Google API paths may be proxied, so a caller can never point the worker
// (and the API key it appends) at another host or API.
const PROXY_RULES = {
  youtube: {
    key: (env) => env.YOUTUBE_KEY,
    paths: [/^\/youtube\/v3\/playlistItems$/],
  },
  calendar: {
    key: (env) => env.CALENDAR_KEY,
    paths: [/^\/calendar\/v3\/calendars\/admin(@|%40)stjulittapearland\.org\/events$/],
  },
  drive: {
    key: (env) => env.DRIVE_KEY,
    paths: [/^\/drive\/v3\/files$/],
  },
};

const DEFAULT_EMAIL_FROM = "St. Julitta App <onboarding@resend.dev>";
const CHURCH_TIME_ZONE = "America/Chicago";
const MAX_ANNOUNCEMENT_LENGTH = 300;

export default {
  async fetch(request, env) {
    try {
      if (request.method === "GET") {
        return new Response("Worker is running ✅", { status: 200 });
      }
      if (request.method !== "POST") {
        return new Response("Method not allowed", { status: 405 });
      }

      let body;
      try {
        body = await request.json();
      } catch {
        return new Response("Bad request", { status: 400 });
      }

      // 📅 WIDGET EVENTS — public, read-only, edge-cached. The home-screen widget can't produce an
      // App Check token, so this one service is exempt. It only returns upcoming event titles,
      // times and locations (already public on the church's calendar) and never touches user data.
      if (body?.service === "widgetEvents") {
        return await handleWidgetEvents(env);
      }

      // App Check: required by default whenever the project number is configured.
      const appCheckToken = request.headers.get("X-Firebase-AppCheck");
      const appCheckValid = appCheckToken ? await verifyAppCheckToken(appCheckToken, env) : false;
      const enforceAppCheck = env.APPCHECK_ENFORCE !== "false" && !!env.FIREBASE_PROJECT_NUMBER;
      if (enforceAppCheck && !appCheckValid) {
        return new Response("Unauthorized", { status: 401 });
      }

      const { service, endpoint, message } = body ?? {};

      // 🔔 SEND NOTIFICATION (admins only)
      if (service === "notify") {
        const user = await lookupFirebaseUser(body.token, env);
        if (!user) {
          return new Response("Unauthorized", { status: 401 });
        }
        if (!isAdminUser(user)) {
          return new Response("Forbidden", { status: 403 });
        }
        if (typeof message !== "string" || !message.trim() || message.length > MAX_ANNOUNCEMENT_LENGTH) {
          return new Response("Bad request", { status: 400 });
        }
        let accessToken;
        try {
          accessToken = await getFCMAccessToken(env);
        } catch (e) {
          console.error("FCM token error", e);
          return new Response("Notification service unavailable", { status: 502 });
        }
        const fcmRes = await fetch(
          `https://fcm.googleapis.com/v1/projects/${env.FCM_PROJECT_ID}/messages:send`,
          {
            method: "POST",
            headers: {
              Authorization: `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                topic: "allUsers",
                notification: { title: "St. Julitta Church", body: message },
                apns: { payload: { aps: { sound: "default" } } },
              },
            }),
          }
        );
        if (!fcmRes.ok) {
          console.error("FCM send failed", fcmRes.status, await fcmRes.text());
          return new Response("Failed to send notification", { status: 502 });
        }
        return jsonResponse({ ok: true });
      }

      // 📧 CONFESSION BOOKING / CANCELLATION EMAILS
      if (service === "confessionEmail" || service === "confessionCancellation") {
        return await handleConfessionEmail(service, body, env);
      }

      // 📝 NEW MEMBER FORM — validated here, then forwarded to the private Apps Script webhook
      if (service === "newcomer") {
        return await handleNewcomer(body, request, env);
      }

      // ⛪ DIOCESE Q&A — Categories
      // catid=1-26 are letter tabs (A-Z); each page lists categories for that letter.
      // Cached on Cloudflare's edge for 24 hours — the 26-fetch scrape only runs once per day.
      if (service === "dioceseQACategories") {
        const cache = caches.default;
        const cacheKey = new Request("https://cache.internal/dioceseQACategories");
        const cached = await cache.match(cacheKey);
        if (cached) return cached;

        const baseURL = "https://qa.suscopts.org/index.php";
        const pages = Array.from({ length: 26 }, (_, i) => i + 1);
        const results = await Promise.all(
          pages.map(async (letterCatid) => {
            const res = await fetch(`${baseURL}?catid=${letterCatid}`);
            if (!res.ok) throw new Error(`Diocese Q&A returned ${res.status}`);
            const html = await res.text();
            const re = /<dt class="cat"><a href="index\.php\?catid=(\d+)"><strong>([^<]+)<\/strong>\s*\((\d+)\)<\/a><\/dt>/g;
            const cats = [];
            let m;
            while ((m = re.exec(html)) !== null) {
              cats.push({ id: m[1], name: decodeEntities(m[2]).trim(), count: parseInt(m[3]) });
            }
            return cats;
          })
        );
        const seen = new Set();
        const allCategories = [];
        for (const batch of results) {
          for (const cat of batch) {
            if (!seen.has(cat.id)) {
              seen.add(cat.id);
              allCategories.push(cat);
            }
          }
        }
        allCategories.sort((a, b) => a.name.localeCompare(b.name));
        const response = new Response(JSON.stringify(allCategories), {
          headers: {
            "Content-Type": "application/json",
            "Access-Control-Allow-Origin": "*",
            "Cache-Control": "max-age=86400",
          },
        });
        // An empty list means the scrape failed; caching it would blank the page for a day.
        if (allCategories.length) await cache.put(cacheKey, response.clone());
        return response;
      }

      // ⛪ DIOCESE Q&A — Question List
      // Category question lists are cached for 24 hours. Search is never cached.
      if (service === "dioceseQAList") {
        const baseURL = "https://qa.suscopts.org/index.php";
        const isSearch = !!body.query;

        if (!isSearch) {
          const catid = String(body.catid ?? "");
          if (!isNumericID(catid)) return new Response("Bad request", { status: 400 });

          const cache = caches.default;
          const cacheKey = new Request(`https://cache.internal/dioceseQAList?catid=${catid}`);
          const cached = await cache.match(cacheKey);
          if (cached) return cached;

          const res = await fetch(`${baseURL}?catid=${catid}`);
          const html = await res.text();
          const re = /<li class="cat"><a href="index\.php\?qid=(\d+)[^"]*" class="cat">([\s\S]*?)<\/a><\/li>/g;
          const questions = [];
          let m;
          while ((m = re.exec(html)) !== null) {
            const title = decodeEntities(m[2].replace(/<[^>]+>/g, "")).replace(/\s+/g, " ").trim();
            if (title) questions.push({ id: m[1], title });
          }
          const response = new Response(JSON.stringify(questions), {
            headers: {
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
              "Cache-Control": "max-age=86400",
            },
          });
          if (res.ok && questions.length) await cache.put(cacheKey, response.clone());
          return response;
        }

        // Search — not cached, always live
        if (typeof body.query !== "string" || body.query.length > 100) {
          return new Response("Bad request", { status: 400 });
        }
        const url = `${baseURL}?runsearch=yes&searchquery=${encodeURIComponent(body.query)}`;
        const res = await fetch(url);
        const html = await res.text();
        const re = /<li><a href="index\.php\?qid=(\d+)">([\s\S]*?)<\/a><\/li>/g;
        const questions = [];
        let m;
        while ((m = re.exec(html)) !== null) {
          const title = decodeEntities(m[2].replace(/<[^>]+>/g, "")).replace(/\s+/g, " ").trim();
          if (title) questions.push({ id: m[1], title });
        }
        return new Response(JSON.stringify(questions), {
          headers: {
            "Content-Type": "application/json",
            "Access-Control-Allow-Origin": "*",
          },
        });
      }

      // ⛪ DIOCESE Q&A — Question Detail
      if (service === "dioceseQADetail") {
        const qid = String(body.qid ?? "");
        if (!isNumericID(qid)) return new Response("Bad request", { status: 400 });

        const res = await fetch(`https://qa.suscopts.org/index.php?qid=${qid}`);
        const html = await res.text();

        let question = "";
        // Fix: use ([\s\S]*?) instead of ([^<]+) — some questions have <br /> inside <strong>
        const qMatch = html.match(/<P[^>]*><strong>([\s\S]*?)<\/strong>/i);
        if (qMatch) question = decodeEntities(qMatch[1].replace(/<[^>]+>/g, "").replace(/\s+/g, " ").trim());

        // Fix: iterate ALL blockquotes (was only capturing the first one)
        const answers = [];
        const blockRe = /<blockquote[^>]*>([\s\S]*?)<\/blockquote>/gi;
        let blockMatch;
        while ((blockMatch = blockRe.exec(html)) !== null) {
          // Fix: replace <p> closing tags with double newlines before stripping tags
          // so paragraphs aren't merged together
          const text = blockMatch[1]
            .replace(/<\/p\s*>/gi, "\n\n")
            .replace(/<p[^>]*>/gi, "")
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<[^>]+>/g, "");
          const paras = text.split(/\n\n+/);
          for (const p of paras) {
            const clean = decodeEntities(p.replace(/\s+/g, " ").trim());
            if (clean.length > 3) answers.push(clean);
          }
        }

        return new Response(
          JSON.stringify({ id: qid, question, answers }),
          {
            headers: {
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            },
          }
        );
      }

      // 🔴 LIVE CHECK — YouTube allows only 100 search calls a day, shared by every user, so the app's
      // live-stream search is answered from cheaper calls and cached for a minute.
      if (service === "youtube" && isYouTubeSearch(endpoint)) {
        return await handleLiveCheck(endpoint, env);
      }

      // 🌐 API Proxy (YouTube, Calendar, Drive)
      const target = buildProxyURL(service, endpoint, env);
      if (!target) {
        return new Response("Bad request", { status: 400 });
      }

      const response = await fetch(target.toString());
      const data = await response.json();

      return new Response(JSON.stringify(data), {
        status: response.status,
        headers: { "Content-Type": "application/json" },
      });
    } catch (err) {
      console.error("Unhandled worker error", err);
      return new Response("Internal error", { status: 500 });
    }
  },
};

// MARK: - Google API proxy

/// Parses the client-supplied endpoint and returns a URL with the server key attached,
/// or null if the endpoint isn't an allowed Google API path for that service.
function buildProxyURL(service, endpoint, env) {
  const rule = PROXY_RULES[service];
  if (!rule || typeof endpoint !== "string") return null;

  let url;
  try {
    url = new URL(endpoint);
  } catch {
    return null;
  }
  if (url.origin !== GOOGLE_ORIGIN || url.username || url.password) return null;
  if (!rule.paths.some((re) => re.test(url.pathname))) return null;

  url.searchParams.delete("key");
  url.searchParams.set("key", rule.key(env));
  return url;
}

// MARK: - Live stream check

function isYouTubeSearch(endpoint) {
  try {
    const url = new URL(endpoint);
    return url.origin === GOOGLE_ORIGIN && url.pathname === "/youtube/v3/search";
  } catch {
    return false;
  }
}

/// Answers the app's `search?eventType=live&channelId=…` request in the same JSON shape, using the
/// channel's uploads playlist plus videos.list (2 quota units from the 10,000/day pool).
async function handleLiveCheck(endpoint, env) {
  const params = new URL(endpoint).searchParams;
  const channelId = params.get("channelId") ?? "";
  if (params.get("eventType") !== "live" || !/^UC[A-Za-z0-9_-]{22}$/.test(channelId)) {
    return new Response("Bad request", { status: 400 });
  }

  const cache = caches.default;
  const cacheKey = new Request(`https://cache.internal/live/${channelId}`);
  const cached = await cache.match(cacheKey);
  if (cached) return cached;

  const youtube = async (path, query) => {
    const url = new URL(`${GOOGLE_ORIGIN}/youtube/v3/${path}`);
    for (const [k, v] of Object.entries({ ...query, key: env.YOUTUBE_KEY })) url.searchParams.set(k, v);
    const res = await fetch(url.toString());
    if (!res.ok) throw new Error(`YouTube ${path} returned ${res.status}`);
    return res.json();
  };

  let items = [];
  try {
    // A channel's uploads playlist has the channel's ID with "UU" in place of "UC".
    const uploads = await youtube("playlistItems", {
      part: "contentDetails", playlistId: `UU${channelId.slice(2)}`, maxResults: "15",
    });
    const ids = (uploads.items ?? []).map((i) => i.contentDetails?.videoId).filter(Boolean);
    if (ids.length) {
      const videos = await youtube("videos", { part: "snippet", id: ids.join(",") });
      items = (videos.items ?? [])
        .filter((v) => v.snippet?.liveBroadcastContent === "live")
        .slice(0, 1)
        .map((v) => ({ id: { videoId: v.id }, snippet: { title: v.snippet.title } }));
    }
  } catch (e) {
    console.error("Live check failed", e);
    return new Response("Upstream error", { status: 502 });
  }

  const response = new Response(JSON.stringify({ items }), {
    headers: { "Content-Type": "application/json", "Cache-Control": "max-age=60" },
  });
  await cache.put(cacheKey, response.clone());
  return response;
}

// MARK: - Widget events

async function handleWidgetEvents(env) {
  const cache = caches.default;
  const cacheKey = new Request("https://cache.internal/widgetEvents");
  const cached = await cache.match(cacheKey);
  if (cached) return cached;

  const url = new URL(`${GOOGLE_ORIGIN}/calendar/v3/calendars/admin%40stjulittapearland.org/events`);
  url.searchParams.set("singleEvents", "true");
  url.searchParams.set("orderBy", "startTime");
  url.searchParams.set("timeMin", new Date().toISOString());
  url.searchParams.set("maxResults", "10");
  url.searchParams.set("fields", "items(summary,location,start)");
  url.searchParams.set("key", env.CALENDAR_KEY);

  const res = await fetch(url.toString());
  if (!res.ok) return new Response("Upstream error", { status: 502 });
  const data = await res.json();
  const events = (data.items ?? [])
    .filter((e) => e.start?.dateTime)
    .map((e) => ({
      summary: clip(e.summary || "Church Event", 120),
      location: e.location ? clip(e.location, 120) : null,
      start: e.start.dateTime,
    }));

  const response = new Response(JSON.stringify({ events }), {
    headers: { "Content-Type": "application/json", "Cache-Control": "max-age=600" },
  });
  await cache.put(cacheKey, response.clone());
  return response;
}

// MARK: - New member form

async function handleNewcomer(body, request, env) {
  if (!env.NEWCOMER_WEBHOOK_URL) {
    console.error("Missing NEWCOMER_WEBHOOK_URL secret");
    return new Response("Form service not configured", { status: 500 });
  }

  // At most 5 submissions per client per hour (best-effort, per Cloudflare location).
  const ip = request.headers.get("CF-Connecting-IP") || "unknown";
  const cache = caches.default;
  const limitKey = new Request(`https://cache.internal/newcomer-rate/${encodeURIComponent(ip)}`);
  const hit = await cache.match(limitKey);
  const count = hit ? parseInt(await hit.text(), 10) || 0 : 0;
  if (count >= 5) return new Response("Too many requests", { status: 429 });
  await cache.put(
    limitKey,
    new Response(String(count + 1), { headers: { "Cache-Control": "max-age=3600" } })
  );

  const form = body.form;
  if (!form || typeof form !== "object" || !clip(form.name, 100).trim()) {
    return new Response("Bad request", { status: 400 });
  }
  const family = Array.isArray(form.family) ? form.family.slice(0, 15) : [];
  const payload = {
    name: sheetText(form.name, 100),
    address: sheetText(form.address, 200),
    phone: sheetText(form.phone, 30),
    email: sheetText(form.email, 120),
    gender: sheetText(form.gender, 20),
    family: family.map((m) => ({
      name: sheetText(m?.name, 100),
      age: sheetText(m?.age, 10),
      role: sheetText(m?.role, 40),
      email: sheetText(m?.email, 120),
      phone: sheetText(m?.phone, 30),
    })),
  };

  const res = await fetch(env.NEWCOMER_WEBHOOK_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
    redirect: "follow",
  });
  if (!res.ok) {
    console.error("Newcomer webhook failed", res.status);
    return new Response("Failed to submit", { status: 502 });
  }
  return jsonResponse({ ok: true });
}

// MARK: - Confession emails

async function handleConfessionEmail(service, body, env) {
  const isBooking = service === "confessionEmail";
  const name = clip(body.name, 100);
  const phone = clip(body.phone, 30);
  let when;
  let markSent = async () => {};

  const user = await lookupFirebaseUser(body.token, env);
  if (user) {
    // Only send if the slot really is in the state this user claims to have put it in.
    const slot = await fetchConfessionSlot(body.slotId, env);
    if (!slot) return new Response("Not found", { status: 404 });
    const ownsChange = isBooking
      ? slot.isBooked && slot.bookedBy === user.localId
      : !slot.isBooked && slot.cancelledBy === user.localId;
    if (!ownsChange) return new Response("Forbidden", { status: 403 });

    // One email per actual change to the slot, so a booking can't be replayed to spam, while booking,
    // cancelling and booking again still sends all three. At most 10 emails per user per hour.
    const cache = caches.default;
    const dedupeKey = new Request(
      `https://cache.internal/${service}/${body.slotId}/${user.localId}/${encodeURIComponent(slot.updateTime)}`
    );
    if (await cache.match(dedupeKey)) return jsonResponse({ ok: true, duplicate: true });
    const limitKey = new Request(`https://cache.internal/confession-rate/${user.localId}`);
    const hit = await cache.match(limitKey);
    const sent = hit ? parseInt(await hit.text(), 10) || 0 : 0;
    if (sent >= 10) return new Response("Too many requests", { status: 429 });
    await cache.put(limitKey, new Response(String(sent + 1), { headers: { "Cache-Control": "max-age=3600" } }));
    markSent = () => cache.put(dedupeKey, new Response("1", { headers: { "Cache-Control": "max-age=3600" } }));

    when = formatSlotTime(slot.dateTime);
  } else if (env.ALLOW_LEGACY_EMAIL === "true") {
    // Transitional path for app versions released before authenticated bookings.
    when = clip(body.dateTime, 80);
  } else {
    return new Response("Unauthorized", { status: 401 });
  }

  const html = isBooking
    ? `<h2>New Confession Appointment</h2>
       <p>Someone has booked a confession slot:</p>
       <ul>
         <li><strong>Name:</strong> ${escapeHtml(name)}</li>
         <li><strong>Phone:</strong> ${escapeHtml(phone)}</li>
         <li><strong>Time:</strong> ${escapeHtml(when)}</li>
       </ul>`
    : `<h2>Confession Appointment Cancelled</h2>
       <p>The following confession slot has been cancelled:</p>
       <ul>
         <li><strong>Name:</strong> ${escapeHtml(name)}</li>
         <li><strong>Phone:</strong> ${escapeHtml(phone)}</li>
         <li><strong>Time:</strong> ${escapeHtml(when)}</li>
       </ul>
       <p>The slot is now available for someone else to book.</p>`;

  const recipient = isBooking ? env.BOOKING_EMAIL_TO : env.CANCELLATION_EMAIL_TO;
  if (!recipient) {
    console.error("Missing BOOKING_EMAIL_TO / CANCELLATION_EMAIL_TO secret");
    return new Response("Email service not configured", { status: 500 });
  }

  const emailRes = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${env.RESEND_API_KEY}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: env.EMAIL_FROM || DEFAULT_EMAIL_FROM,
      to: recipient,
      subject: isBooking ? "New Confession Booking" : "Confession Booking Cancelled",
      html,
    }),
  });
  if (!emailRes.ok) {
    console.error("Resend failed", emailRes.status, await emailRes.text());
  } else {
    // Only after it really went out, so the app can retry a failed one.
    await markSent();
  }
  return jsonResponse({ ok: emailRes.ok }, emailRes.ok ? 200 : 502);
}

/// Reads a confession slot through the Firestore REST API (slots are publicly readable).
async function fetchConfessionSlot(slotId, env) {
  if (typeof slotId !== "string" || !/^[A-Za-z0-9]{1,40}$/.test(slotId)) return null;
  const res = await fetch(
    `https://firestore.googleapis.com/v1/projects/${env.FCM_PROJECT_ID}/databases/(default)/documents/confession_slots/${slotId}?key=${env.FIREBASE_API_KEY}`
  );
  if (!res.ok) return null;
  const doc = await res.json();
  const f = doc.fields ?? {};
  return {
    isBooked: f.isBooked?.booleanValue === true,
    bookedBy: f.bookedBy?.stringValue ?? null,
    cancelledBy: f.cancelledBy?.stringValue ?? null,
    dateTime: f.dateTime?.timestampValue ?? null,
    updateTime: doc.updateTime ?? "",
  };
}

function formatSlotTime(timestamp) {
  if (!timestamp) return "";
  return new Date(timestamp).toLocaleString("en-US", {
    timeZone: CHURCH_TIME_ZONE,
    dateStyle: "full",
    timeStyle: "short",
  });
}

// MARK: - Firebase Auth

/// Validates a Firebase ID token and returns the user record, or null if the token is invalid.
async function lookupFirebaseUser(idToken, env) {
  if (typeof idToken !== "string" || !idToken) return null;
  const res = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${env.FIREBASE_API_KEY}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ idToken }),
    }
  );
  if (!res.ok) return null;
  const data = await res.json();
  return data.users?.[0] ?? null;
}

/// Admins are marked with the `admin: true` custom claim (see scripts/set-admin-claim.mjs).
function isAdminUser(user) {
  try {
    return JSON.parse(user.customAttributes || "{}").admin === true;
  } catch {
    return false;
  }
}

// MARK: - App Check

let appCheckJWKS = null;
let appCheckJWKSFetchedAt = 0;

async function getAppCheckJWKS() {
  // Google recommends caching the JWKS for no more than 6 hours.
  if (appCheckJWKS && Date.now() - appCheckJWKSFetchedAt < 6 * 3600 * 1000) return appCheckJWKS;
  const res = await fetch("https://firebaseappcheck.googleapis.com/v1/jwks");
  // Never keep an error answer: it would refuse every request until the cache expires.
  if (!res.ok) throw new Error(`App Check keys returned ${res.status}`);
  appCheckJWKS = await res.json();
  appCheckJWKSFetchedAt = Date.now();
  return appCheckJWKS;
}

async function verifyAppCheckToken(token, env) {
  try {
    const projectNumber = env.FIREBASE_PROJECT_NUMBER;
    if (!projectNumber) return false;
    const [headerB64, payloadB64, signatureB64] = token.split(".");
    if (!signatureB64) return false;

    const header = JSON.parse(base64UrlToText(headerB64));
    if (header.alg !== "RS256" || header.typ !== "JWT") return false;

    const jwks = await getAppCheckJWKS();
    const jwk = jwks.keys?.find((k) => k.kid === header.kid);
    if (!jwk) return false;

    const key = await crypto.subtle.importKey(
      "jwk",
      jwk,
      { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
      false,
      ["verify"]
    );
    const signatureValid = await crypto.subtle.verify(
      "RSASSA-PKCS1-v1_5",
      key,
      base64UrlToBytes(signatureB64),
      new TextEncoder().encode(`${headerB64}.${payloadB64}`)
    );
    if (!signatureValid) return false;

    const claims = JSON.parse(base64UrlToText(payloadB64));
    const audiences = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
    return (
      claims.iss === `https://firebaseappcheck.googleapis.com/${projectNumber}` &&
      audiences.includes(`projects/${projectNumber}`) &&
      typeof claims.exp === "number" &&
      claims.exp > Date.now() / 1000
    );
  } catch {
    return false;
  }
}

function base64UrlToBytes(s) {
  const b64 = s.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(s.length / 4) * 4, "=");
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function base64UrlToText(s) {
  return new TextDecoder().decode(base64UrlToBytes(s));
}

// MARK: - Helpers

function jsonResponse(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function isNumericID(s) {
  return /^\d{1,6}$/.test(s);
}

function clip(value, max) {
  return String(value ?? "").slice(0, max);
}

/// Clips a form value bound for the Google Sheet. A leading = + - @ would be run as a formula there
/// (which could leak other members' details), so such values are marked as plain text.
function sheetText(value, max) {
  const text = clip(value, max).trim();
  return /^[=+\-@]/.test(text) ? `'${text}` : text;
}

function decodeEntities(s) {
  return s
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(parseInt(n)))
    .replace(/&rsquo;/gi, "’")
    .replace(/&lsquo;/gi, "‘")
    .replace(/&rdquo;/gi, "”")
    .replace(/&ldquo;/gi, "“")
    .replace(/&amp;/gi, "&")
    .replace(/&nbsp;/gi, " ")
    .replace(/\u0092/g, "’")
    .replace(/\uFFFD/g, "’");
}

function escapeHtml(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

async function getFCMAccessToken(env) {
  const clientEmail = env.FCM_CLIENT_EMAIL;
  const privateKey = env.FCM_PRIVATE_KEY.replace(/\\n/g, "\n");
  const now = Math.floor(Date.now() / 1000);
  const payload = {
    iss: clientEmail,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    exp: now + 3600,
    iat: now,
  };
  const jwt = await createJWT(payload, privateKey);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${jwt}`,
  });
  const tokenData = await response.json();
  if (!tokenData.access_token) {
    throw new Error(JSON.stringify(tokenData));
  }
  return tokenData.access_token;
}

async function createJWT(payload, privateKeyPem) {
  const header = { alg: "RS256", typ: "JWT" };
  const encode = (obj) =>
    btoa(JSON.stringify(obj))
      .replace(/=/g, "")
      .replace(/\+/g, "-")
      .replace(/\//g, "_");
  const signingInput = `${encode(header)}.${encode(payload)}`;
  const keyData = pemToArrayBuffer(privateKeyPem);
  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    keyData,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(signingInput)
  );
  const bytes = new Uint8Array(signature);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  const encodedSig = btoa(binary)
    .replace(/=/g, "")
    .replace(/\+/g, "-")
    .replace(/\//g, "_");
  return `${signingInput}.${encodedSig}`;
}

function pemToArrayBuffer(pem) {
  const base64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s/g, "");
  const binary = atob(base64);
  const buffer = new ArrayBuffer(binary.length);
  const view = new Uint8Array(buffer);
  for (let i = 0; i < binary.length; i++) {
    view[i] = binary.charCodeAt(i);
  }
  return buffer;
}
