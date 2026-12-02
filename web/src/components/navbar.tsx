"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { useSession } from "./session";

const adminLinks = [
  { href: "/admin", label: "Dashboard", icon: "M3 13h8V3H3zm0 8h8v-6H3zm10 0h8V11h-8zm0-18v6h8V3z" },
  { href: "/admin/educators", label: "People", icon: "M12 12a4 4 0 1 0-4-4 4 4 0 0 0 4 4zm0 2c-3.3 0-8 1.7-8 5v1h16v-1c0-3.3-4.7-5-8-5z" },
  { href: "/admin/schools", label: "Schools", icon: "M12 3 2 8v2h20V8zM4 11v7h3v-7zm6.5 0v7h3v-7zM17 11v7h3v-7zM2 20v2h20v-2z" },
  { href: "/admin/learners", label: "Learners", icon: "M12 3 1 9l11 6 9-4.9V17h2V9zM5 13.2v4L12 21l7-3.8v-4L12 17z" },
  { href: "/admin/cycles", label: "Cycles", icon: "M12 4V1L8 5l4 4V6a6 6 0 0 1 5.7 7.9l1.5 1.5A8 8 0 0 0 12 4zm0 14a6 6 0 0 1-5.7-7.9L4.8 8.6A8 8 0 0 0 12 20v3l4-4-4-4z" },
  { href: "/admin/activity", label: "Activity", icon: "M13 3a9 9 0 0 0-9 9H1l4 4 4-4H6a7 7 0 1 1 2 4.9l-1.4 1.4A9 9 0 1 0 13 3zm-1 5v5l4.3 2.5.7-1.2-3.5-2.1V8z" },
  { href: "/admin/import", label: "Import", icon: "M5 20h14v-2H5zM19 9h-4V3H9v6H5l7 7z" },
];
const isOn = (path: string, href: string) =>
  href === "/admin" ? path === href : path.startsWith(href);

function Icon({ d }: { d: string }) {
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden>
      <path d={d} />
    </svg>
  );
}

/** Left-hand menu of the admin area. */
export function Sidebar() {
  const { admin, mel } = useSession();
  const path = usePathname();
  return (
    <aside className="side">
      <a className="side-brand" href="/home" aria-label="SomaSawa, back to the app">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/logo.png" alt="SomaSawa" width={64} />
      </a>
      <nav>
        {(admin || mel) && (
          <Link href="/admin/mel" className={isOn(path, "/admin/mel") ? "on" : ""}>
            <Icon d="M4 20h16v2H2V4h2zm3-3V11h3v6zm5 0V6h3v11zm5 0v-8h3v8z" />
            M&amp;E dashboard
          </Link>
        )}
        {admin &&
          adminLinks.map((l) => (
            <Link key={l.href} href={l.href} className={isOn(path, l.href) ? "on" : ""}>
              <Icon d={l.icon} />
              {l.label}
            </Link>
          ))}
      </nav>
      <a className="side-foot" href="/home">
        <Icon d="M20 11H7.8l5.6-5.6L12 4l-8 8 8 8 1.4-1.4L7.8 13H20z" />
        Back to the app
      </a>
    </aside>
  );
}

/** Top bar: the page's name on the left, the account menu on the right. */
export function Navbar() {
  const { user, admin, signOut } = useSession();
  const path = usePathname();
  const [open, setOpen] = useState(false);
  const wrap = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const close = (e: MouseEvent) => {
      if (!wrap.current?.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener("mousedown", close);
    return () => document.removeEventListener("mousedown", close);
  }, []);

  const name = user?.displayName || user?.email || "";
  const title =
    path === "/admin/profile"
      ? "Profile"
      : path.startsWith("/admin/mel")
        ? "M&E dashboard"
        : (adminLinks.find((l) => isOn(path, l.href))?.label ?? "Admin");
  return (
    <header className="top">
      <div className="top-title">{title}</div>
      <div className="menu-wrap" ref={wrap}>
        <button
          className="avatar"
          aria-label="Account menu"
          aria-expanded={open}
          onClick={() => setOpen((o) => !o)}
        >
          {(name[0] ?? "?").toUpperCase()}
        </button>
        {open && (
          <div className="menu" role="menu">
            <div className="who">
              <div>{user?.displayName || "Signed in"}</div>
              <div className="muted small">{user?.email}</div>
            </div>
            <Link href="/admin/profile" role="menuitem" onClick={() => setOpen(false)}>
              Profile
            </Link>
            {admin && (
              <Link href="/admin" role="menuitem" onClick={() => setOpen(false)}>
                Admin dashboard
              </Link>
            )}
            <a href="/home" role="menuitem">
              Open the app
            </a>
            <button role="menuitem" onClick={signOut}>
              Sign out
            </button>
          </div>
        )}
      </div>
    </header>
  );
}
