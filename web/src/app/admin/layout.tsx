"use client";
import { useState } from "react";
import { usePathname } from "next/navigation";
import { signInWithEmailAndPassword } from "firebase/auth";
import { auth } from "@/lib/firebase";
import { loginEmailFor } from "@/lib/shared";
import { Navbar } from "@/components/navbar";
import { SessionProvider, useSession } from "@/components/session";

function Login() {
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await signInWithEmailAndPassword(auth, loginEmailFor(username), password);
    } catch (err) {
      const code = (err as { code?: string }).code ?? "";
      setError(
        code === "auth/network-request-failed"
          ? "You need an internet connection to sign in."
          : code === "auth/user-disabled"
            ? "This account is inactive."
            : "Username or password is incorrect.",
      );
      setBusy(false);
    }
  }

  return (
    <div className="center">
      <form className="card login" onSubmit={submit}>
        <div className="mark">S</div>
        <h1>SomaSawa</h1>
        <p className="muted">Sign in with your SomaSawa username or email.</p>
        <label className="field">
          <span>Username</span>
          <input
            type="text"
            autoComplete="username"
            autoCapitalize="none"
            value={username}
            onChange={(e) => setUsername(e.target.value)}
            required
          />
        </label>
        <label className="field">
          <span>Password</span>
          <input
            type="password"
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            required
          />
        </label>
        {error && <p className="error">{error}</p>}
        <button className="btn" disabled={busy} style={{ width: "100%" }}>
          {busy ? "Signing in…" : "Sign in"}
        </button>
      </form>
    </div>
  );
}

function Gate({ children }: { children: React.ReactNode }) {
  const { user, admin } = useSession();
  const path = usePathname();
  if (user === undefined) return <div className="center muted">Loading…</div>;
  if (user === null) return <Login />;
  // Everyone signed in has a profile page; the rest is for admins.
  const allowed = admin || path === "/admin/profile";
  return (
    <>
      <Navbar />
      <main className="wrap">
        {allowed ? (
          children
        ) : (
          <div className="card">
            <h1>No admin access</h1>
            <p className="muted">
              This area is for SomaSawa admins. You can keep using the app.
            </p>
            <a className="btn" href="/app">
              Open the app
            </a>
          </div>
        )}
      </main>
    </>
  );
}

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  return (
    <SessionProvider>
      <Gate>{children}</Gate>
    </SessionProvider>
  );
}
