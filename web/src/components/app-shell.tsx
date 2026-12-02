"use client";
// The frame around the educator pages: who is signed in, the sidebar and
// the top bar. The admin area has its own (components/navbar.tsx).
import Link from "next/link";
import { usePathname } from "next/navigation";
import { createContext, useContext, useEffect, useRef, useState } from "react";
import {
  EmailAuthProvider,
  onIdTokenChanged,
  reauthenticateWithCredential,
  signOut,
  updatePassword,
  type User,
} from "firebase/auth";
import { collection, doc, documentId, getDocs, onSnapshot, query, where } from "firebase/firestore";
import { auth, db } from "@/lib/firebase";
import { patch, watch, type Rec } from "@/lib/db";
import { isAcceptablePassword, roleLabel, type RoleId } from "@/lib/shared";

export type Me = {
  id: string;
  username: string;
  firstName: string;
  lastName: string;
  role: RoleId;
  schoolIds: string[];
  email: string | null;
  phone: string | null;
};
type Ctx = {
  user: User;
  me: Me;
  admin: boolean;
  schools: { id: string; name: string }[];
  notifications: Rec[];
};
const AppCtx = createContext<Ctx | null>(null);
export const useApp = () => useContext(AppCtx)!;
export const isSupervisor = (role: string) => role !== "teacher";

/** Pages not rebuilt yet open in the earlier, phone-style version. */
export const classic = (path: string) => `/app#${path}`;

const links = [
  { href: "/home", label: "Home", icon: "M12 3 3 10.5V21h6v-6h6v6h6V10.5z", ready: true },
  { href: "/assessments", label: "Assessments", icon: "M9 2h6a2 2 0 0 1 2 2h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2a2 2 0 0 1 2-2zm0 2v2h6V4zm-1.5 8.5 2 2 4.5-4.5-1.4-1.4-3.1 3.1-.6-.6z", ready: true },
  { href: "/tracker", label: "Tracker", icon: "M4 20h16v2H2V4h2zm3-3V11h3v6zm5 0V6h3v11zm5 0v-8h3v8z", ready: true },
  { href: classic("/agenda"), label: "Agenda", icon: "M4 5h16v2H4zm0 6h16v2H4zm0 6h10v2H4z", ready: false },
  { href: classic("/curriculum"), label: "Curriculum", icon: "M6 3h11a2 2 0 0 1 2 2v16l-4-2-4 2-4-2-3 1.500V5a2 2 0 0 1 2-2zm2 4v2h8V7zm0 4v2h8v-2z", ready: false },
  { href: classic("/student"), label: "Students", icon: "M12 12a4 4 0 1 0-4-4 4 4 0 0 0 4 4zm0 2c-3.3 0-8 1.7-8 5v1h16v-1c0-3.3-4.7-5-8-5z", ready: false },
];

function Icon({ d }: { d: string }) {
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden>
      <path d={d} />
    </svg>
  );
}

function NewPassword({ user }: { user: User }) {
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  return (
    <div className="center">
      <form
        className="card"
        style={{ width: "100%", maxWidth: 400 }}
        onSubmit={async (e) => {
          e.preventDefault();
          if (!isAcceptablePassword(password)) return setError("Use at least 8 characters.");
          setBusy(true);
          try {
            await updatePassword(user, password);
            await patch("educators", user.uid, { mustChangePassword: false });
          } catch {
            setError("That did not work. Sign out, sign in again and retry.");
            setBusy(false);
          }
        }}
      >
        <h1>Set a new password</h1>
        <p className="muted">
          You signed in with a temporary password. Choose your own to continue.
        </p>
        <label className="field">
          <span>New password (at least 8 characters)</span>
          <input type="password" autoComplete="new-password" autoFocus value={password} onChange={(e) => setPassword(e.target.value)} />
        </label>
        {error && <p className="error">{error}</p>}
        <button className="btn wide" disabled={busy}>
          {busy ? "Saving…" : "Save and continue"}
        </button>
        <p style={{ marginTop: 12, marginBottom: 0 }}>
          <button type="button" className="btn ghost sm" onClick={() => signOut(auth)}>
            Sign out
          </button>
        </p>
      </form>
    </div>
  );
}

export function AppShell({ children }: { children: React.ReactNode }) {
  const path = usePathname();
  const [user, setUser] = useState<User | null | undefined>(undefined);
  const [admin, setAdmin] = useState(false);
  const [mel, setMel] = useState(false);
  const [profile, setProfile] = useState<Rec | null | undefined>(undefined);
  const [schools, setSchools] = useState<{ id: string; name: string }[]>([]);
  const [notifications, setNotifications] = useState<Rec[]>([]);
  const [open, setOpen] = useState(false);
  const wrap = useRef<HTMLDivElement>(null);

  useEffect(
    () =>
      onIdTokenChanged(auth, async (u) => {
        if (!u) return setUser(null);
        const claims = (await u.getIdTokenResult()).claims;
        setAdmin(claims.admin === true);
        setMel(claims.mel === true);
        setUser(u);
      }),
    [],
  );
  // Signed out: the site has one sign-in page.
  useEffect(() => {
    if (user === null) window.location.replace("/");
  }, [user]);
  useEffect(() => {
    if (!user) return;
    const stopProfile = onSnapshot(
      doc(db, "educators", user.uid),
      (snap) => setProfile(snap.exists() ? { ...snap.data(), id: snap.id } : null),
      () => setProfile(null),
    );
    const stopNotes = watch("notifications", [["recipientId", "==", user.uid]], (rows) =>
      setNotifications(rows.sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))),
    );
    return () => {
      stopProfile();
      stopNotes();
    };
  }, [user]);
  const schoolIds = (profile?.schoolIds as string[] | undefined)?.join(",") ?? "";
  useEffect(() => {
    if (!schoolIds) return;
    let live = true;
    getDocs(query(collection(db, "schools"), where(documentId(), "in", schoolIds.split(",").slice(0, 30))))
      .then((snap) => live && setSchools(snap.docs.map((d) => ({ id: d.id, name: d.data().name as string }))))
      .catch(() => {});
    return () => {
      live = false;
    };
  }, [schoolIds]);
  // No profile: an admin-only login belongs in the admin area; anyone else,
  // or an inactivated account, is signed out.
  useEffect(() => {
    if (!user || profile === undefined) return;
    if (profile === null) {
      if (admin) window.location.replace("/admin");
      else if (mel) window.location.replace("/admin/mel");
      else signOut(auth);
    } else if (profile.active === false) signOut(auth);
  }, [user, profile, admin, mel]);
  useEffect(() => {
    const close = (e: MouseEvent) => {
      if (!wrap.current?.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener("mousedown", close);
    return () => document.removeEventListener("mousedown", close);
  }, []);

  if (!user || !profile || profile.active === false) {
    return <div className="center muted">Loading…</div>;
  }
  if (profile.mustChangePassword === true) return <NewPassword user={user} />;

  const me: Me = {
    id: user.uid,
    username: profile.username ?? "",
    firstName: profile.firstName ?? "",
    lastName: profile.lastName ?? "",
    role: profile.role ?? "teacher",
    schoolIds: profile.schoolIds ?? [],
    email: profile.email ?? null,
    phone: profile.phone ?? null,
  };
  const unread = notifications.filter((n) => !n.read).length;
  const title =
    path === "/notifications"
      ? "Notifications"
      : path === "/profile"
        ? "Profile"
        : path === "/assessments"
          ? "Assessments"
          : path === "/tracker"
            ? "Learner tracker"
            : "Home";

  return (
    <AppCtx.Provider value={{ user, me, admin, schools, notifications }}>
      <div className="shell">
        <aside className="side">
          <Link className="side-brand" href="/home" aria-label="SomaSawa home">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/logo.png" alt="SomaSawa" width={64} />
          </Link>
          <nav>
            {links.map((l) =>
              l.ready ? (
                <Link key={l.label} href={l.href} className={path === l.href ? "on" : ""}>
                  <Icon d={l.icon} />
                  {l.label}
                </Link>
              ) : (
                <a key={l.label} href={l.href}>
                  <Icon d={l.icon} />
                  {l.label}
                </a>
              ),
            )}
            {isSupervisor(me.role) && (
              <a href={classic("/home/admin")}>
                <Icon d="M12 3 2 8v2h20V8zM4 11v7h3v-7zm6.5 0v7h3v-7zM17 11v7h3v-7zM2 20v2h20v-2z" />
                {roleLabel(me.role)} menu
              </a>
            )}
          </nav>
        </aside>
        <div className="shell-main">
          <header className="top">
            <div className="top-title">{title}</div>
            <Link href="/notifications" className="bell" aria-label={`Notifications, ${unread} unread`}>
              <Icon d="M12 22a2 2 0 0 0 2-2h-4a2 2 0 0 0 2 2zm6-6v-5a6 6 0 0 0-4.5-5.8V4.5a1.5 1.5 0 0 0-3 0v.7A6 6 0 0 0 6 11v5l-2 2v1h16v-1z" />
              {unread > 0 && <span>{unread}</span>}
            </Link>
            <div className="menu-wrap" ref={wrap}>
              <button className="avatar" aria-label="Account menu" aria-expanded={open} onClick={() => setOpen((o) => !o)}>
                {(me.firstName[0] ?? "?").toUpperCase()}
              </button>
              {open && (
                <div className="menu" role="menu">
                  <div className="who">
                    <div>
                      {me.firstName} {me.lastName}
                    </div>
                    <div className="muted small">{roleLabel(me.role)}</div>
                  </div>
                  <Link href="/profile" role="menuitem" onClick={() => setOpen(false)}>
                    Profile
                  </Link>
                  {(admin || mel) && (
                    <Link href="/admin/mel" role="menuitem">
                      M&amp;E dashboard
                    </Link>
                  )}
                  {admin && (
                    <Link href="/admin" role="menuitem">
                      Admin dashboard
                    </Link>
                  )}
                  <button role="menuitem" onClick={() => signOut(auth)}>
                    Sign out
                  </button>
                </div>
              )}
            </div>
          </header>
          <main className={path === "/assessments" || path === "/tracker" ? "wrap wide" : "wrap narrow"}>{children}</main>
        </div>
      </div>
    </AppCtx.Provider>
  );
}

/** Changing your own password needs your current one first. */
export async function changeOwnPassword(user: User, current: string, next: string) {
  await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email!, current));
  await updatePassword(user, next);
}
