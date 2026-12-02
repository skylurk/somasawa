"use client";
// The site's front door: sign in, then on to the app. The app itself (the
// same one educators have on their phones) lives at /app; admins reach the
// admin dashboard from the account menu there, or directly at /admin.
import { useEffect, useState } from "react";
import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  type User,
} from "firebase/auth";
import { doc, getDoc } from "firebase/firestore";
import { auth, db } from "@/lib/firebase";
import { loginEmailFor } from "@/lib/shared";

/** Where this person belongs, or why they cannot come in. */
async function destination(user: User): Promise<{ go?: string; error?: string }> {
  const claims = (await user.getIdTokenResult()).claims;
  const admin = claims.admin === true;
  const mel = claims.mel === true;
  const next = new URLSearchParams(window.location.search).get("next");
  // Everyone may read their own profile, even when inactivated.
  const profile = await getDoc(doc(db, "educators", user.uid));
  if (profile.exists()) {
    if (profile.data().active !== false) {
      return { go: next === "/admin" && admin ? "/admin" : "/home" };
    }
    return {
      error: "This account is inactive. Ask your program coordinator for help.",
    };
  }
  // No educator profile: only an admin has somewhere to go.
  if (admin) return { go: "/admin" };
  if (mel) return { go: "/admin/mel" };
  return { error: "This account has no access yet. Ask an admin for help." };
}

export default function Login() {
  const [ready, setReady] = useState(false);
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [show, setShow] = useState(false);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(
    () =>
      onAuthStateChanged(auth, async (user) => {
        if (!user) return setReady(true);
        try {
          const d = await destination(user);
          if (d.go) return window.location.replace(d.go);
          await signOut(auth);
          setError(d.error ?? "");
        } catch {
          // A saved sign-in that can no longer be checked (offline, or the
          // account is gone) is dropped so the person can sign in afresh.
          await signOut(auth).catch(() => {});
          setError("You need an internet connection to sign in.");
        }
        setBusy(false);
        setReady(true);
      }),
    [],
  );

  // While the person types their password, fetch the app's code in the
  // background so it opens straight away after sign-in.
  useEffect(() => {
    if (!ready) return;
    const chromium = "chrome" in window;
    const files = [
      "/app/flutter_bootstrap.js",
      "/app/main.dart.js",
      `/app/canvaskit/${chromium ? "chromium/" : ""}canvaskit.js`,
      `/app/canvaskit/${chromium ? "chromium/" : ""}canvaskit.wasm`,
      "/app/assets/assets/fonts/Roboto-Regular.ttf",
      "/app/assets/assets/fonts/Roboto-Medium.ttf",
    ];
    const links = files.map((href) => {
      const link = document.createElement("link");
      link.rel = "prefetch";
      link.href = href;
      document.head.appendChild(link);
      return link;
    });
    return () => links.forEach((l) => l.remove());
  }, [ready]);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      // onAuthStateChanged above takes it from here.
      const cred = await signInWithEmailAndPassword(
        auth,
        loginEmailFor(username),
        password,
      );
      // Sign-in history. `keepalive` lets it finish while the page moves on;
      // a failure here must never stop someone getting in.
      cred.user
        .getIdToken()
        .then((token) =>
          fetch("/api/session", {
            method: "POST",
            keepalive: true,
            headers: { Authorization: `Bearer ${token}` },
          }),
        )
        .catch(() => {});
    } catch (err) {
      const code = (err as { code?: string }).code ?? "";
      setError(
        code === "auth/network-request-failed"
          ? "You need an internet connection to sign in."
          : code === "auth/user-disabled"
            ? "This account is inactive. Ask your program coordinator for help."
            : "Username or password is incorrect.",
      );
      setBusy(false);
    }
  }

  return (
    <div className="front">
      <section className="front-brand">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img className="front-logo" src="/logo.png" alt="" width={96} />
        <div>
          <h1>SomaSawa</h1>
          <p>
            Lesson planning, attendance and student progress for Sawa Africa
            educators.
          </p>
        </div>
        <ul>
          <li>Plan each week and each day</li>
          <li>Record attendance and hours</li>
          <li>Follow every student’s progress</li>
        </ul>
      </section>
      <section className="front-form">
        {!ready ? (
          <p className="muted">Loading…</p>
        ) : (
          <form onSubmit={submit}>
            <h2>Sign in</h2>
            <p className="muted">Use your SomaSawa username or email.</p>
            <label className="field">
              <span>Username</span>
              <input
                type="text"
                autoComplete="username"
                autoCapitalize="none"
                autoFocus
                value={username}
                onChange={(e) => setUsername(e.target.value)}
                required
              />
            </label>
            <label className="field">
              <span>Password</span>
              <input
                type={show ? "text" : "password"}
                autoComplete="current-password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
              />
            </label>
            <label className="check">
              <input
                type="checkbox"
                checked={show}
                onChange={(e) => setShow(e.target.checked)}
              />
              Show password
            </label>
            {error && <p className="error">{error}</p>}
            <button className="btn wide" disabled={busy}>
              {busy ? "Signing in…" : "Sign in"}
            </button>
            <p className="muted small" style={{ marginTop: 16 }}>
              Forgot your password? Ask your program coordinator or an admin to
              reset it.
            </p>
          </form>
        )}
      </section>
    </div>
  );
}
