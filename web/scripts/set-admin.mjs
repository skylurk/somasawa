// Gives or removes admin access by login email, from this computer.
// For the very first admin, or if every admin is locked out. Day to day,
// admins do this on the People page.
//
//   node scripts/set-admin.mjs someone@example.com        # make admin
//   node scripts/set-admin.mjs someone@example.com off    # remove
import { readFileSync } from "node:fs";
import { cert, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const [email, off] = process.argv.slice(2);
const file = process.env.FIREBASE_SERVICE_ACCOUNT_FILE ?? "secrets/somasawa-service-account.json";
if (!email) {
  console.error("usage: node scripts/set-admin.mjs <login email> [off]");
  process.exit(1);
}
initializeApp({ credential: cert(JSON.parse(readFileSync(file, "utf8"))) });
const user = await getAuth().getUserByEmail(email);
await getAuth().setCustomUserClaims(user.uid, {
  ...user.customClaims,
  admin: off === "off" ? null : true,
});
console.log(`${off === "off" ? "removed admin from" : "admin set for"} uid ${user.uid}`);
