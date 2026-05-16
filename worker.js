export default {
  async fetch(request, env) {
    try {
      if (request.method === "GET") {
        return new Response("Worker is running ✅", { status: 200 });
      }

      const body = await request.json();
      const { service, endpoint, message } = body;

      // 🔔 SEND NOTIFICATION
      if (service === "notify") {
        const idToken = body.token;
        if (!idToken) {
          return new Response("No token provided", { status: 401 });
        }
        const verifyRes = await fetch(
          `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${env.FIREBASE_API_KEY}`,
          {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ idToken }),
          }
        );
        const userData = await verifyRes.json();
        if (!userData.users?.[0]) {
          return new Response("Unauthorized", { status: 401 });
        }
        if (userData.users[0].email !== "media@stjulittapearland.org") {
          return new Response("Forbidden", { status: 403 });
        }
        let accessToken;
        try {
          accessToken = await getFCMAccessToken(env);
        } catch (e) {
          return new Response("FCM token error: " + e.message, { status: 500 });
        }
        if (!accessToken) {
          return new Response("FCM token null", { status: 500 });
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
        const result = await fcmRes.json();
        return new Response(JSON.stringify(result), {
          headers: { "Content-Type": "application/json" },
          status: fcmRes.status,
        });
      }

      // 📧 CONFESSION BOOKING EMAIL
      if (service === "confessionEmail") {
        const { name, phone, dateTime } = body;
        const emailRes = await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: {
            Authorization: `Bearer ${env.RESEND_API_KEY}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            from: "St. Julitta App <onboarding@resend.dev>",
            to: "hannagonjohn@gmail.com",
            subject: "New Confession Booking",
            html: `<h2>New Confession Appointment</h2>
              <p>Someone has booked a confession slot:</p>
              <ul>
                <li><strong>Name:</strong> ${escapeHtml(name)}</li>
                <li><strong>Phone:</strong> ${escapeHtml(phone)}</li>
                <li><strong>Time:</strong> ${escapeHtml(dateTime)}</li>
              </ul>`,
          }),
        });
        return new Response(JSON.stringify({ ok: emailRes.ok }), {
          headers: { "Content-Type": "application/json" },
          status: emailRes.status,
        });
      }

      // 📧 CONFESSION CANCELLATION EMAIL
      if (service === "confessionCancellation") {
        const { name, phone, dateTime } = body;
        const emailRes = await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: {
            Authorization: `Bearer ${env.RESEND_API_KEY}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            from: "St. Julitta App <onboarding@resend.dev>",
            to: "frbarnabasmelek@gmail.com",
            subject: "Confession Booking Cancelled",
            html: `<h2>Confession Appointment Cancelled</h2>
              <p>The following confession slot has been cancelled:</p>
              <ul>
                <li><strong>Name:</strong> ${escapeHtml(name)}</li>
                <li><strong>Phone:</strong> ${escapeHtml(phone)}</li>
                <li><strong>Time:</strong> ${escapeHtml(dateTime)}</li>
              </ul>
              <p>The slot is now available for someone else to book.</p>`,
          }),
        });
        return new Response(JSON.stringify({ ok: emailRes.ok }), {
          headers: { "Content-Type": "application/json" },
          status: emailRes.status,
        });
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
            const html = await res.text();
            const re = /<dt class="cat"><a href="index\.php\?catid=(\d+)"><strong>([^<]+)<\/strong>\s*\((\d+)\)<\/a><\/dt>/g;
            const cats = [];
            let m;
            while ((m = re.exec(html)) !== null) {
              cats.push({ id: m[1], name: m[2].trim(), count: parseInt(m[3]) });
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
        await cache.put(cacheKey, response.clone());
        return response;
      }

      // ⛪ DIOCESE Q&A — Question List
      // Category question lists are cached for 24 hours. Search is never cached.
      if (service === "dioceseQAList") {
        const baseURL = "https://qa.suscopts.org/index.php";
        const isSearch = !!body.query;

        if (!isSearch) {
          const cache = caches.default;
          const cacheKey = new Request(`https://cache.internal/dioceseQAList?catid=${body.catid}`);
          const cached = await cache.match(cacheKey);
          if (cached) return cached;

          const res = await fetch(`${baseURL}?catid=${body.catid}`);
          const html = await res.text();
          const re = /<li class="cat"><a href="index\.php\?qid=(\d+)[^"]*" class="cat">([\s\S]*?)<\/a><\/li>/g;
          const questions = [];
          let m;
          while ((m = re.exec(html)) !== null) {
            const title = m[2].replace(/<[^>]+>/g, "").replace(/\s+/g, " ").trim();
            if (title) questions.push({ id: m[1], title });
          }
          const response = new Response(JSON.stringify(questions), {
            headers: {
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
              "Cache-Control": "max-age=86400",
            },
          });
          await cache.put(cacheKey, response.clone());
          return response;
        }

        // Search — not cached, always live
        const url = `${baseURL}?runsearch=yes&searchquery=${encodeURIComponent(body.query)}`;
        const res = await fetch(url);
        const html = await res.text();
        const re = /<li><a href="index\.php\?qid=(\d+)">([\s\S]*?)<\/a><\/li>/g;
        const questions = [];
        let m;
        while ((m = re.exec(html)) !== null) {
          const title = m[2].replace(/<[^>]+>/g, "").replace(/\s+/g, " ").trim();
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
        const decodeEntities = (s) =>
          s
            .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(parseInt(n)))
            .replace(/&rsquo;/gi, "’")
            .replace(/&lsquo;/gi, "‘")
            .replace(/&rdquo;/gi, "”")
            .replace(/&ldquo;/gi, "“")
            .replace(/&amp;/gi, "&")
            .replace(/&nbsp;/gi, " ")
            .replace(//g, "’")
            .replace(/�/g, "’");

        const res = await fetch(`https://qa.suscopts.org/index.php?qid=${body.qid}`);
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
          JSON.stringify({ id: String(body.qid), question, answers }),
          {
            headers: {
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            },
          }
        );
      }

      // 🌐 API Proxy (YouTube, Calendar, Drive)
      let apiKey = "";
      if (service === "youtube") apiKey = env.YOUTUBE_KEY;
      else if (service === "calendar") apiKey = env.CALENDAR_KEY;
      else if (service === "drive") apiKey = env.DRIVE_KEY;
      else return new Response("Unknown service", { status: 400 });

      const url = endpoint.includes("?")
        ? `${endpoint}&key=${apiKey}`
        : `${endpoint}?key=${apiKey}`;

      const response = await fetch(url);
      const data = await response.json();

      return new Response(JSON.stringify(data), {
        headers: { "Content-Type": "application/json" },
      });
    } catch (err) {
      return new Response("Error: " + err.toString(), { status: 500 });
    }
  },
};

function escapeHtml(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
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
