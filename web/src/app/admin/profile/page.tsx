"use client";
import { useSession } from "@/components/session";

export default function Profile() {
  const { user, admin } = useSession();
  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Profile</h1>
        </div>
      </div>
      <div className="card" style={{ maxWidth: 520 }}>
        <p>
          <span className="muted small">Name</span>
          <br />
          {user?.displayName || "–"}
        </p>
        <p>
          <span className="muted small">Login</span>
          <br />
          {user?.email}
        </p>
        <p>
          <span className="muted small">Access</span>
          <br />
          {admin ? <span className="tag admin">Admin</span> : "No admin access"}
        </p>
        <p className="muted small" style={{ marginBottom: 0 }}>
          Your position, schools, contact details and password are managed in
          the app, under your profile there.
        </p>
      </div>
    </>
  );
}
