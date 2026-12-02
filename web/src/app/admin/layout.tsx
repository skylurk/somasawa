"use client";
import { useEffect } from "react";
import { usePathname } from "next/navigation";
import { Navbar, Sidebar } from "@/components/navbar";
import { SessionProvider, useSession } from "@/components/session";

function Gate({ children }: { children: React.ReactNode }) {
  const { user, admin, mel } = useSession();
  const path = usePathname();
  // Signed-out visitors use the site's one sign-in page, then come back.
  useEffect(() => {
    if (user === null) window.location.replace("/?next=/admin");
  }, [user]);
  if (!user) return <div className="center muted">Loading…</div>;
  // Everyone signed in has a profile page; the rest is for admins.
  // The M&E dashboard is also open to people with M&E access.
  const allowed = admin || path === "/admin/profile" || (mel && path.startsWith("/admin/mel"));
  return (
    <div className="shell">
      <Sidebar />
      <div className="shell-main">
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
              {mel && (
                <p>
                  <a href="/admin/mel">Open the M&amp;E dashboard</a>
                </p>
              )}
              <a className="btn" href="/home">
                Open the app
              </a>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  return (
    <SessionProvider>
      <Gate>{children}</Gate>
    </SessionProvider>
  );
}
