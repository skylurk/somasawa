"use client";
import { getApps, initializeApp } from "firebase/app";
import { getAuth } from "firebase/auth";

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
