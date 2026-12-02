"use client";
import { useCallback, useEffect, useMemo, useState } from "react";
import { api, auth } from "@/lib/firebase";
import { useSession } from "@/components/session";
import {
  ROLES,
  roleLabel,
  schoolAssignmentError,
  type Person,
  type RoleOrNone,
  type School,
} from "@/lib/shared";

type Draft = {
  id?: string;
  firstName: string;
  lastName: string;
  username: string;
  password: string;
  email: string;
  phone: string;
  role: RoleOrNone;
  schoolIds: string[];
  admin: boolean;
};
const blank: Draft = {
  firstName: "",
  lastName: "",
  username: "",
  password: "",
  email: "",
  phone: "",
  role: "teacher",
  schoolIds: [],
  admin: false,
};

export default function People() {
  const { refresh } = useSession();
  const [people, setPeople] = useState<Person[]>([]);
  const [schools, setSchools] = useState<School[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [note, setNote] = useState("");
  const [q, setQ] = useState("");
  const [filter, setFilter] = useState("all");
  const [draft, setDraft] = useState<Draft | null>(null);
  const [reset, setReset] = useState<Person | null>(null);
  const me = auth.currentUser?.uid;

  const load = useCallback(async () => {
    try {
      const r = await api<{ people: Person[]; schools: School[] }>("directory");
      setPeople(r.people);
      setSchools(r.schools);
      setError("");
    } catch (e) {
      setError((e as Error).message);
    }
    setLoaded(true);
  }, []);
  useEffect(() => {
    // Loads from the server; state is set only after the reply arrives.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load();
  }, [load]);

  const schoolName = useMemo(() => {
    const m = new Map(schools.map((s) => [s.id, s.name]));
    return (ids: string[]) => ids.map((i) => m.get(i) ?? "?").join(", ");
  }, [schools]);

  const shown = people.filter((p) => {
    const text = `${p.firstName} ${p.lastName} ${p.username} ${schoolName(p.schoolIds)}`;
    if (q && !text.toLowerCase().includes(q.toLowerCase())) return false;
    if (filter === "admin") return p.admin;
    if (filter === "inactive") return !p.active;
    if (filter !== "all") return p.role === filter;
    return true;
  });

  async function act(action: string, body: Record<string, unknown>, done: string) {
    setError("");
    setNote("");
    try {
      await api(action, body);
      // If my own access changed, fetch a token that carries the change.
      if (body.id === me) await refresh();
      setNote(done);
      await load();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>People</h1>
          <p className="muted">
            Position and admin access are separate. Someone can be a program
            coordinator, an admin, both or neither.
          </p>
        </div>
        <button className="btn" onClick={() => setDraft({ ...blank })}>
          Create account
        </button>
      </div>
      <div className="head">
        <div className="grow">
          <input
            type="search"
            placeholder="Search by name, username or school"
            value={q}
            onChange={(e) => setQ(e.target.value)}
          />
        </div>
        <select
          style={{ width: 220 }}
          value={filter}
          onChange={(e) => setFilter(e.target.value)}
          aria-label="Filter"
        >
          <option value="all">Everyone</option>
          <option value="admin">Admins</option>
          {ROLES.map((r) => (
            <option key={r.id} value={r.id}>
              {r.label}s
            </option>
          ))}
          <option value="inactive">Inactivated</option>
        </select>
      </div>
      {error && <p className="error">{error}</p>}
      {note && <p className="ok">{note}</p>}
      <div className="card table-card">
        <table>
          <thead>
            <tr>
              <th>Name</th>
              <th>Login</th>
              <th>Access</th>
              <th>Schools</th>
              <th>Last sign-in</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {shown.map((p) => (
              <tr key={p.id} className={p.active ? "" : "off"}>
                <td>
                  {p.firstName} {p.lastName}
                  {p.id === me && <span className="muted small"> (you)</span>}
                </td>
                <td className="small">{p.username}</td>
                <td>
                  {p.role !== "none" && <span className="tag">{roleLabel(p.role)}</span>}
                  {p.admin && <span className="tag admin">Admin</span>}
                  {p.mel && <span className="tag admin">M&amp;E</span>}
                  {!p.active && <span className="tag off">Inactivated</span>}
                </td>
                <td className="small">{schoolName(p.schoolIds) || "–"}</td>
                <td className="small" style={{ whiteSpace: "nowrap" }}>
                  {p.lastSignIn
                    ? new Date(p.lastSignIn).toLocaleDateString(undefined, { dateStyle: "medium" })
                    : "Never"}
                </td>
                <td>
                  <div className="row-actions">
                    <button
                      className="btn ghost sm"
                      onClick={() =>
                        setDraft({
                          id: p.id,
                          firstName: p.firstName,
                          lastName: p.lastName,
                          username: p.username,
                          password: "",
                          email: p.email ?? "",
                          phone: p.phone ?? "",
                          role: p.role,
                          schoolIds: p.schoolIds,
                          admin: p.admin,
                        })
                      }
                    >
                      Edit
                    </button>
                    <button
                      className="btn ghost sm"
                      disabled={p.id === me && p.admin}
                      onClick={() =>
                        act(
                          "setAdmin",
                          { id: p.id, admin: !p.admin },
                          p.admin
                            ? `${p.firstName} is no longer an admin.`
                            : `${p.firstName} is now an admin.`,
                        )
                      }
                    >
                      {p.admin ? "Remove admin" : "Make admin"}
                    </button>
                    <button
                      className="btn ghost sm"
                      onClick={() =>
                        act(
                          "setMel",
                          { id: p.id, mel: !p.mel },
                          p.mel
                            ? `${p.firstName} no longer has M&E access.`
                            : `${p.firstName} now has M&E access. They see it after signing in again.`,
                        )
                      }
                    >
                      {p.mel ? "Remove M&E" : "Give M&E"}
                    </button>
                    <button className="btn ghost sm" onClick={() => setReset(p)}>
                      Reset password
                    </button>
                    <button
                      className="btn ghost sm"
                      disabled={p.id === me}
                      onClick={() =>
                        act(
                          "setActive",
                          { id: p.id, active: !p.active },
                          p.active
                            ? `${p.firstName}'s account is inactivated.`
                            : `${p.firstName}'s account is active again.`,
                        )
                      }
                    >
                      {p.active ? "Inactivate" : "Activate"}
                    </button>
                  </div>
                </td>
              </tr>
            ))}
            {loaded && !shown.length && (
              <tr>
                <td colSpan={6} className="muted">
                  Nobody matches.
                </td>
              </tr>
            )}
            {!loaded && (
              <tr>
                <td colSpan={6} className="muted">
                  Loading…
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      {draft && (
        <PersonDialog
          draft={draft}
          schools={schools.filter(
            (s) => s.active || draft.schoolIds.includes(s.id),
          )}
          onClose={() => setDraft(null)}
          onSaved={async (message) => {
            setDraft(null);
            setNote(message);
            await load();
          }}
        />
      )}
      {reset && (
        <ResetDialog
          person={reset}
          onClose={() => setReset(null)}
          onDone={(message) => {
            setReset(null);
            setNote(message);
            load();
          }}
        />
      )}
    </>
  );
}

function PersonDialog({
  draft,
  schools,
  onClose,
  onSaved,
}: {
  draft: Draft;
  schools: School[];
  onClose: () => void;
  onSaved: (message: string) => void;
}) {
  const [d, setD] = useState(draft);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const editing = Boolean(d.id);
  const set = (patch: Partial<Draft>) => setD((x) => ({ ...x, ...patch }));
  const needsSchools = d.role !== "programCoordinator" && d.role !== "none";
  const single = d.role === "teacher" || d.role === "leadTeacher";

  async function save(e: React.FormEvent) {
    e.preventDefault();
    const problem = needsSchools ? schoolAssignmentError(d.role, d.schoolIds) : null;
    if (problem) return setError(problem);
    setBusy(true);
    setError("");
    try {
      if (editing) {
        await api("updatePerson", { ...d });
        onSaved(`${d.firstName} ${d.lastName} was saved.`);
      } else {
        await api("createPerson", { ...d, admin: d.admin || d.role === "none" });
        onSaved(
          `Account created. ${d.firstName} logs in as "${d.username.toLowerCase()}" and will be asked to choose a new password.`,
        );
      }
    } catch (err) {
      setError((err as Error).message);
      setBusy(false);
    }
  }

  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <form className="dialog" onSubmit={save}>
        <h2>{editing ? "Edit account" : "Create account"}</h2>
        <div className="two">
          <label className="field">
            <span>First name</span>
            <input type="text" value={d.firstName} required onChange={(e) => set({ firstName: e.target.value })} />
          </label>
          <label className="field">
            <span>Last name</span>
            <input type="text" value={d.lastName} required onChange={(e) => set({ lastName: e.target.value })} />
          </label>
        </div>
        {!editing && (
          <div className="two">
            <label className="field">
              <span>Username (to log in)</span>
              <input type="text" value={d.username} required autoCapitalize="none" onChange={(e) => set({ username: e.target.value })} />
            </label>
            <label className="field">
              <span>Temporary password</span>
              <input type="text" value={d.password} required minLength={8} autoComplete="off" onChange={(e) => set({ password: e.target.value })} />
            </label>
          </div>
        )}
        <div className="two">
          <label className="field">
            <span>Email (optional)</span>
            <input type="email" value={d.email} onChange={(e) => set({ email: e.target.value })} />
          </label>
          <label className="field">
            <span>Phone (optional)</span>
            <input type="text" value={d.phone} onChange={(e) => set({ phone: e.target.value })} />
          </label>
        </div>
        <label className="field">
          <span>Position</span>
          <select
            value={d.role}
            onChange={(e) => {
              const role = e.target.value as RoleOrNone;
              // Someone with no position can only be an admin, so choosing
              // it gives admin access; there is nothing else they could be.
              set({ role, schoolIds: [], ...(role === "none" ? { admin: true } : {}) });
            }}
          >
            {ROLES.map((r) => (
              <option key={r.id} value={r.id}>
                {r.label}
              </option>
            ))}
            <option value="none">No position (admin only)</option>
          </select>
        </label>
        {needsSchools && (
          <div className="field-block" style={{ marginBottom: 14 }}>
            <div className="small" style={{ fontWeight: 500, marginBottom: 4 }}>
              {single ? "School" : "Charge schools"}
            </div>
            <div className="checks">
              {schools.map((s) => (
                <label key={s.id}>
                  <input
                    type={single ? "radio" : "checkbox"}
                    name="school"
                    checked={d.schoolIds.includes(s.id)}
                    onChange={(e) =>
                      set({
                        schoolIds: single
                          ? [s.id]
                          : e.target.checked
                            ? [...d.schoolIds, s.id]
                            : d.schoolIds.filter((x) => x !== s.id),
                      })
                    }
                  />
                  {s.name}
                </label>
              ))}
              {!schools.length && (
                <label className="muted">There are no schools yet. Add one first.</label>
              )}
            </div>
          </div>
        )}
        {!editing && (
          <label className="field" style={{ display: "flex", gap: 10, alignItems: "center" }}>
            <input
              type="checkbox"
              checked={d.admin || d.role === "none"}
              disabled={d.role === "none"}
              onChange={(e) => set({ admin: e.target.checked })}
            />
            {d.role === "none"
              ? "Admin access (always on for someone with no position)"
              : "Also give admin access (can manage coordinators and admins)"}
          </label>
        )}
        {editing && (
          <p className="muted small">
            Admin access is changed with the Make admin and Remove admin buttons
            in the list.
          </p>
        )}
        {error && <p className="error">{error}</p>}
        <div className="foot">
          <button type="button" className="btn ghost" onClick={onClose}>
            Cancel
          </button>
          <button className="btn" disabled={busy}>
            {busy ? "Saving…" : editing ? "Save changes" : "Create account"}
          </button>
        </div>
      </form>
    </div>
  );
}

function ResetDialog({
  person,
  onClose,
  onDone,
}: {
  person: Person;
  onClose: () => void;
  onDone: (message: string) => void;
}) {
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <form
        className="dialog"
        onSubmit={async (e) => {
          e.preventDefault();
          setBusy(true);
          try {
            await api("resetPassword", { id: person.id, password });
            onDone(
              `Password reset. ${person.firstName} is signed out and must choose a new password at next login.`,
            );
          } catch (err) {
            setError((err as Error).message);
            setBusy(false);
          }
        }}
      >
        <h2>
          Reset password for {person.firstName} {person.lastName}
        </h2>
        <p className="muted">
          Set a temporary password and give it to them. They are signed out
          everywhere and asked to choose their own the next time they log in.
        </p>
        <label className="field">
          <span>Temporary password (at least 8 characters)</span>
          <input type="text" value={password} required minLength={8} autoComplete="off" onChange={(e) => setPassword(e.target.value)} />
        </label>
        {error && <p className="error">{error}</p>}
        <div className="foot">
          <button type="button" className="btn ghost" onClick={onClose}>
            Cancel
          </button>
          <button className="btn" disabled={busy}>
            {busy ? "Saving…" : "Reset password"}
          </button>
        </div>
      </form>
    </div>
  );
}
