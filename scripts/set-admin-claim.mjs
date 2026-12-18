// Grants (or revokes) the `admin` custom claim used by firestore.rules, the app, and worker.js.
//
// Usage:
//   npm install firebase-admin
//   GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json \
//     node scripts/set-admin-claim.mjs media@stjulittapearland.org [--revoke]
//
// Never commit the service-account JSON. The user must sign out and back in
// (or wait up to an hour) for the new claim to show up in their ID token.

import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const [email, flag] = process.argv.slice(2);
if (!email) {
  console.error("Usage: node scripts/set-admin-claim.mjs <email> [--revoke]");
  process.exit(1);
}

initializeApp({ credential: applicationDefault() });
const auth = getAuth();

const user = await auth.getUserByEmail(email);
const isAdmin = flag !== "--revoke";
await auth.setCustomUserClaims(user.uid, { ...(user.customClaims ?? {}), admin: isAdmin });
console.log(`${isAdmin ? "Granted" : "Revoked"} admin for ${email} (uid ${user.uid})`);
