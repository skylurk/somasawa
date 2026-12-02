"use client";
import { getApps, initializeApp } from "firebase/app";
import { connectAuthEmulator, getAuth } from "firebase/auth";
import { connectFirestoreEmulator, getFirestore } from "firebase/firestore";

// The same web settings the browser version of the app uses
// (new_app/lib/firebase_options.dart). They identify the project and are not
// secrets. Sharing them, on the same site, means one sign-in covers both.
const config = {
  apiKey: "AIzaSyDS_Iw0hkyTa_O8gF2t3qX_ZbII46XNWdg",
  authDomain: "somasawa.firebaseapp.com",
  projectId: "somasawa",
  storageBucket: "somasawa.firebasestorage.app",
  messagingSenderId: "484315227354",
  appId: "1:484315227354:web:af9504a06cc5df4112b1e3",
};

export const app = getApps()[0] ?? initializeApp(config);
export const auth = getAuth(app);
export const db = getFirestore(app);

// Local testing only: `NEXT_PUBLIC_EMULATORS=1 npm run dev` points the
// browser at the Firebase emulators on this computer instead of live data.
export const usingEmulators = process.env.NEXT_PUBLIC_EMULATORS === "1";
if (usingEmulators && typeof window !== "undefined") {
  const w = window as unknown as { __emu?: boolean };
  if (!w.__emu) {
    w.__emu = true;
    connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
    connectFirestoreEmulator(db, "127.0.0.1", 8080);
  }
}

/** Calls the admin server with the signed-in person's token. */
export async function api<T>(
  action: string,
  body: Record<string, unknown> = {},
): Promise<T> {
  const user = auth.currentUser;
  if (!user) throw new Error("You are signed out.");
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${await user.getIdToken()}`,
    },
    body: JSON.stringify({ action, ...body }),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error ?? "Something went wrong.");
  return data as T;
}
