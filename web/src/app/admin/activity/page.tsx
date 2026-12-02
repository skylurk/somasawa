"use client";
import { useCallback, useEffect, useMemo, useState } from "react";
import { api } from "@/lib/firebase";
import type { ActivityEntry, Person, SignInEntry } from "@/lib/shared";

const THINGS: Record<string, string> = {
  educators: "account",
  schools: "school",
  students: "student",
  classes: "class",
  groups: "group",
  objectives: "weekly objective",
  activities: "activity",
  studentAttendance: "student attendance",
  teacherAttendance: "hours",
  lessonOffRequests: "lesson-off request",
  assessments: "assessment",
  cycleResults: "cycle assessment",
  cycles: "cycle",
  progressNotes: "progress note",
  comments: "comment",
  notifications: "notification",
};
const VERBS: Record<string, string> = {
  create: "Created",
  update: "Changed",
  remove: "Removed",
  import: "Imported",
  register: "Registered",
  allocateId: "Gave a learner ID to",
  activate: "Activated",
  inactivate: "Inactivated",
  makeAdmin: "Gave admin access to",
  removeAdmin: "Removed admin access from",
  makeMel: "Gave M&E access to",
  removeMel: "Removed M&E access from",
  resetPassword: "Reset the password of",
  passwordChanged: "Changed their own password on",
};
const PLATFORMS: Record<string, string> = {
  android: "Android app",
  ios: "iPhone app",
  web: "Website",
  admin: "Admin dashboard",
};

const when = (iso: string | null) =>
  iso
    ? new Date(iso).toLocaleString(undefined, {
        dateStyle: "medium",
        timeStyle: "short",
      })
    : "Not yet synced";

/** Minutes between the phone's clock and the server's, when it is notable. */
function lag(e: ActivityEntry) {
  if (!e.at || !e.deviceAt) return null;
  const minutes = Math.round(
    (new Date(e.at).getTime() - new Date(e.deviceAt).getTime()) / 60000,
  );
  if (Math.abs(minutes) < 5) return null;
  return minutes > 0
    ? `Made on the phone ${when(e.deviceAt)}; reached the server ${minutes} min later.`
    : `The phone's clock was ${-minutes} min ahead of the server.`;
}

export default function Activity() {
  const [tab, setTab] = useState<"changes" | "signins">("changes");
  const [entries, setEntries] = useState<ActivityEntry[]>([]);
  const [signIns, setSignIns] = useState<SignInEntry[]>([]);
  const [people, setPeople] = useState<Person[]>([]);
  const [by, setBy] = useState("");
  const [collection, setCollection] = useState("");
  const [open, setOpen] = useState<string | null>(null);
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    try {
      const [a, s, d] = await Promise.all([
        api<{ entries: ActivityEntry[] }>("activity", { by, collection }),
        api<{ signIns: SignInEntry[] }>("signIns"),
        api<{ people: Person[] }>("directory"),
      ]);
      setEntries(a.entries);
      setSignIns(s.signIns);
      setPeople(d.people);
      setError("");
    } catch (e) {
      setError((e as Error).message);
    }
    setLoaded(true);
  }, [by, collection]);
  useEffect(() => {
    // Loads from the server; state is set only after the reply arrives.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load();
  }, [load]);

  const name = useMemo(() => {
    const m = new Map(people.map((p) => [p.id, `${p.firstName} ${p.lastName}`.trim()]));
    return (id: string | null) => (id ? (m.get(id) ?? "Unknown account") : "Unknown");
  }, [people]);

  function describe(e: ActivityEntry) {
    const verb = VERBS[e.action] ?? e.action;
    const thing = THINGS[e.collection] ?? e.collection;
    const d = e.data ?? {};
    const label =
      e.collection === "educators"
        ? name(e.docId) !== "Unknown account"
          ? name(e.docId)
          : [d.firstName, d.lastName].filter(Boolean).join(" ")
        : ((d.name as string) ??
          [d.firstName, d.lastName].filter(Boolean).join(" ") ??
          "");
    return `${verb} ${e.collection === "educators" ? "" : `a ${thing}`}${label ? ` ${label}` : ""}`
      .replace(/\s+/g, " ")
      .trim();
  }

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Activity</h1>
          <p className="muted">
            Every change made in the app and here, and every sign-in. Times are
            the server&apos;s. Entries cannot be edited or deleted.
          </p>
        </div>
        <button className="btn ghost" onClick={load}>
          Refresh
        </button>
      </div>
      <div className="tabs">
        <button className={tab === "changes" ? "on" : ""} onClick={() => setTab("changes")}>
          Changes
        </button>
        <button className={tab === "signins" ? "on" : ""} onClick={() => setTab("signins")}>
          Sign-ins
        </button>
      </div>
      {error && <p className="error">{error}</p>}

      {tab === "changes" && (
        <>
          <div className="head">
            <select style={{ width: 240 }} value={by} onChange={(e) => setBy(e.target.value)} aria-label="Person">
              <option value="">Everyone</option>
              {people.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.firstName} {p.lastName}
                </option>
              ))}
            </select>
            <select style={{ width: 240 }} value={collection} onChange={(e) => setCollection(e.target.value)} aria-label="Kind of record">
              <option value="">Every kind of record</option>
              {Object.entries(THINGS).map(([id, label]) => (
                <option key={id} value={id}>
                  {label[0].toUpperCase() + label.slice(1)}
                </option>
              ))}
            </select>
          </div>
          <div className="card table-card">
            <table>
              <thead>
                <tr>
                  <th>When</th>
                  <th>Who</th>
                  <th>What</th>
                  <th>Where</th>
                  <th></th>
                </tr>
              </thead>
              <tbody>
                {entries.map((e) => (
                  <FragmentRow
                    key={e.id}
                    e={e}
                    who={name(e.by)}
                    what={describe(e)}
                    note={lag(e)}
                    open={open === e.id}
                    toggle={() => setOpen(open === e.id ? null : e.id)}
                  />
                ))}
                {loaded && !entries.length && (
                  <tr>
                    <td colSpan={5} className="muted">
                      Nothing has been recorded yet. Changes made with app
                      versions before 1.0.1 are not logged.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </>
      )}

      {tab === "signins" && (
        <div className="card table-card">
          <table>
            <thead>
              <tr>
                <th>When</th>
                <th>Who</th>
                <th>Where</th>
              </tr>
            </thead>
            <tbody>
              {signIns.map((s) => (
                <tr key={s.id}>
                  <td>{when(s.at)}</td>
                  <td>{name(s.uid)}</td>
                  <td>{PLATFORMS[s.platform] ?? s.platform}</td>
                </tr>
              ))}
              {loaded && !signIns.length && (
                <tr>
                  <td colSpan={3} className="muted">
                    No sign-ins recorded yet. Each person&apos;s most recent
                    sign-in is also shown on the People page.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}

function FragmentRow({
  e,
  who,
  what,
  note,
  open,
  toggle,
}: {
  e: ActivityEntry;
  who: string;
  what: string;
  note: string | null;
  open: boolean;
  toggle: () => void;
}) {
  return (
    <>
      <tr>
        <td style={{ whiteSpace: "nowrap" }}>{when(e.at)}</td>
        <td>{who}</td>
        <td>
          {what}
          {note && <div className="muted small">{note}</div>}
        </td>
        <td className="small">{PLATFORMS[e.platform] ?? e.platform}</td>
        <td>
          {e.data && (
            <button className="btn ghost sm" onClick={toggle}>
              {open ? "Hide" : "Details"}
            </button>
          )}
        </td>
      </tr>
      {open && e.data && (
        <tr>
          <td colSpan={5}>
            <div className="muted small" style={{ marginBottom: 6 }}>
              The record as it was saved. Record ID: {e.docId}
            </div>
            <pre className="detail">{JSON.stringify(e.data, null, 2)}</pre>
          </td>
        </tr>
      )}
    </>
  );
}
