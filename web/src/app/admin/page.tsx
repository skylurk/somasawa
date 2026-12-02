"use client";
import Link from "next/link";
import { useEffect, useState } from "react";
import { api } from "@/lib/firebase";
import type { Overview } from "@/lib/shared";

export default function Dashboard() {
  const [o, setO] = useState<Overview | null>(null);
  const [error, setError] = useState("");
  useEffect(() => {
    api<{ overview: Overview }>("overview")
      .then((r) => setO(r.overview))
      .catch((e) => setError(e.message));
  }, []);

  const stats: [string, number | undefined][] = [
    ["Active schools", o?.schools],
    ["Active educators", o?.educators],
    ["Program coordinators", o?.coordinators],
    ["Admins", o?.admins],
    ["Students", o?.students],
    ["Inactivated accounts", o?.inactive],
  ];
  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Admin dashboard</h1>
          <p className="muted">Manage who can use SomaSawa and what they can do.</p>
        </div>
      </div>
      {error && <p className="error">{error}</p>}
      <div className="grid">
        {stats.map(([label, n]) => (
          <div className="card stat" key={label}>
            <b>{n ?? "–"}</b>
            <span className="muted">{label}</span>
          </div>
        ))}
      </div>
      <div className="card" style={{ marginTop: 20 }}>
        <h2>What you can do here</h2>
        <p>
          <Link href="/admin/educators">People</Link>: create accounts, give or
          remove the program coordinator position and admin access, reset a
          password, inactivate or reactivate an account.
        </p>
        <p>
          <Link href="/admin/schools">Schools</Link>: add, edit, inactivate and
          reactivate schools.
        </p>
        <p>
          <Link href="/admin/learners">Learners</Link>: the learner register.
          Register learners and issue their permanent IDs.
        </p>
        <p style={{ marginBottom: 0 }}>
          <Link href="/admin/import">Import</Link>: add many schools, educators
          or students at once from a spreadsheet.
        </p>
      </div>
    </>
  );
}
