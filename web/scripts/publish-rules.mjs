// Publishes new_app/firebase/firestore.rules to the live project and reads
// it back to confirm. Run the rule tests first: `cd ../new_app/firebase && npm test`.
//
//   node scripts/publish-rules.mjs
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { cert, initializeApp } from "firebase-admin/app";
import { getSecurityRules } from "firebase-admin/security-rules";

const file = process.env.FIREBASE_SERVICE_ACCOUNT_FILE ?? "secrets/somasawa-service-account.json";
const source = readFileSync("../new_app/firebase/firestore.rules", "utf8");
const sha = (s) => createHash("sha256").update(s).digest("hex").slice(0, 16);
initializeApp({ credential: cert(JSON.parse(readFileSync(file, "utf8"))) });
await getSecurityRules().releaseFirestoreRulesetFromSource(source);
const live = await getSecurityRules().getFirestoreRuleset();
const liveSource = live.source[0].content;
console.log(`local ${sha(source)}  live ${sha(liveSource)}  ${liveSource === source ? "MATCH" : "DIFFERENT"}`);
console.log(`ruleset ${live.name} created ${live.createTime}`);
