"use client";
import { useState } from "react";
import { signOut } from "firebase/auth";
import { changeOwnPassword, useApp } from "@/components/app-shell";
import { auth } from "@/lib/firebase";
import { patch } from "@/lib/db";
import { isAcceptablePassword, roleLabel } from "@/lib/shared";

export default function Profile() {
  const { user, me, admin, schools } = useApp();
  const [email, setEmail] = useState(me.email ?? "");
  const [phone, setPhone] = useState(me.phone ?? "");
  const [note, setNote] = useState("");
  const [error, setError] = useState("");
  const [current, setCurrent] = useState("");
  const [next, setNext] = useState("");
  const [pwNote, setPwNote] = useState("");
  const [pwError, setPwError] = useState("");
  const [busy, setBusy] = useState(false);

  const school =
    me.role === "programCoordinator"
      ? "All schools"
      : schools.map((s) => s.name).join(", ") || "–";

  return (
    <>
      <div className="card">
        <div className="facts">
          <span>Name</span>
          <b>
            {me.firstName} {me.lastName}
          </b>
          <span>Position</span>
          <b>
            {roleLabel(me.role)} {admin && <span className="tag admin">Admin</span>}
          </b>
          <span>School</span>
          <b>{school}</b>
          <span>Username</span>
          <b>{me.username}</b>
        </div>
      </div>

      <form
        className="card"
        style={{ marginTop: 16 }}
        onSubmit={async (e) => {
          e.preventDefault();
          setBusy(true);
          setNote("");
          setError("");
          try {
            await patch("educators", me.id, {
              email: email.trim() || null,
              phone: phone.trim() || null,
            });
            setNote("Saved.");
          } catch {
            setError("That could not be saved. Check your connection and try again.");
          }
          setBusy(false);
        }}
      >
        <h2>Contact details</h2>
        <div className="two">
          <label className="field">
            <span>Email</span>
            <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} />
          </label>
          <label className="field">
            <span>Phone</span>
            <input type="text" value={phone} onChange={(e) => setPhone(e.target.value)} />
          </label>
        </div>
        {error && <p className="error">{error}</p>}
        {note && <p className="ok">{note}</p>}
        <button className="btn" disabled={busy}>
          Save contact details
        </button>
      </form>

      <form
        className="card"
        style={{ marginTop: 16 }}
        onSubmit={async (e) => {
          e.preventDefault();
          setPwNote("");
          setPwError("");
          if (!isAcceptablePassword(next)) return setPwError("Use at least 8 characters for the new password.");
          setBusy(true);
          try {
            await changeOwnPassword(user, current, next);
            setCurrent("");
            setNext("");
            setPwNote("Your password was changed.");
          } catch {
            setPwError("Your current password is not right.");
          }
          setBusy(false);
        }}
      >
        <h2>Change password</h2>
        <div className="two">
          <label className="field">
            <span>Current password</span>
            <input type="password" autoComplete="current-password" value={current} onChange={(e) => setCurrent(e.target.value)} required />
          </label>
          <label className="field">
            <span>New password</span>
            <input type="password" autoComplete="new-password" value={next} onChange={(e) => setNext(e.target.value)} required />
          </label>
        </div>
        {pwError && <p className="error">{pwError}</p>}
        {pwNote && <p className="ok">{pwNote}</p>}
        <button className="btn ghost" disabled={busy}>
          Change password
        </button>
      </form>

      <p style={{ marginTop: 20 }}>
        <button className="btn ghost" onClick={() => signOut(auth)}>
          Sign out
        </button>
      </p>
    </>
  );
}
