import "server-only";
import { readFileSync } from "node:fs";
import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";

/**
 * The service account key gives full access to the project, so it exists
 * only on the server:
 *  - FIREBASE_SERVICE_ACCOUNT: the key file's JSON, as text or base64
 *    (how it is set on Vercel), or
 *  - FIREBASE_SERVICE_ACCOUNT_FILE: a path to the key file (local use).
 */
function credentials() {
  const inline = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (inline) {
    const text = inline.trim().startsWith("{")
      ? inline
      : Buffer.from(inline, "base64").toString("utf8");
    return JSON.parse(text);
  }
  const file = process.env.FIREBASE_SERVICE_ACCOUNT_FILE;
  if (file) return JSON.parse(readFileSync(file, "utf8"));
  throw new Error(
    "The server has no Firebase service account. Set FIREBASE_SERVICE_ACCOUNT.",
  );
}

function adminApp() {
  return getApps()[0] ?? initializeApp({ credential: cert(credentials()) });
}

export const adminAuth = () => getAuth(adminApp());
export const adminDb = () => getFirestore(adminApp());
