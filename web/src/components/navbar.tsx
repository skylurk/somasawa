"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { useSession } from "./session";

const adminLinks = [
  { href: "/admin", label: "Dashboard" },
  { href: "/admin/educators", label: "People" },
  { href: "/admin/schools", label: "Schools" },
  { href: "/admin/import", label: "Import" },
];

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
  return (
    <nav className="nav">
      <a className="brand" href="/app">
        SomaSawa
      </a>
      <div className="links">
        <a href="/app">App</a>
        {admin &&
          adminLinks.map((l) => (
            <Link
              key={l.href}
              href={l.href}
              className={
                (l.href === "/admin" ? path === l.href : path.startsWith(l.href))
                  ? "on"
                  : ""
              }
            >
              {l.label}
            </Link>
          ))}
      </div>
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
            <button role="menuitem" onClick={signOut}>
              Sign out
            </button>
          </div>
        )}
      </div>
    </nav>
  );
}
