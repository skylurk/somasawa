"use client";
// The learner register (MLE tool T3): every learner once, with an ID that is
// issued here and never changes.
import { useCallback, useEffect, useMemo, useState } from "react";
import { api } from "@/lib/firebase";
import { LEARNER_STATUSES, type Learner, type School } from "@/lib/shared";

type Draft = {
  id?: string;
  learnerId?: string | null;
  schoolId: string;
  firstName: string;
  middleName: string;
  lastName: string;
  sex: string;
  yearFirstEnrolled: string;
  status: string;
  notes: string;
};

export default function Learners() {
  const [learners, setLearners] = useState<Learner[]>([]);
  const [schools, setSchools] = useState<School[]>([]);
  const [schoolId, setSchoolId] = useState("");
  const [q, setQ] = useState("");
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [note, setNote] = useState("");
  const [draft, setDraft] = useState<Draft | null>(null);

  const load = useCallback(async () => {
    try {
      const r = await api<{ learners: Learner[]; schools: School[] }>("learners", { schoolId });
      setLearners(r.learners);
      setSchools(r.schools);
      setError("");
    } catch (e) {
      setError((e as Error).message);
    }
    setLoaded(true);
  }, [schoolId]);
  useEffect(() => {
    // Loads from the server; state is set only after the reply arrives.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load();
  }, [load]);

  const schoolName = useMemo(() => {
    const m = new Map(schools.map((s) => [s.id, s.name]));
    return (id: string | null) => (id ? (m.get(id) ?? "?") : "–");
  }, [schools]);
  const chosen = schools.find((s) => s.id === schoolId);
  const name = (l: Learner) => [l.firstName, l.middleName, l.lastName].filter(Boolean).join(" ");
  const shown = learners.filter(
    (l) => !q || `${name(l)} ${l.learnerId ?? ""}`.toLowerCase().includes(q.toLowerCase()),
  );
  const withoutId = learners.filter((l) => !l.learnerId).length;
  const uncoded = schools.filter((s) => s.active && !s.code).length;

  async function allocate(l: Learner) {
    setError("");
    setNote("");
    try {
      const r = await api<{ learnerId: string }>("allocateLearnerId", { id: l.id });
      setNote(`${name(l)} is now ${r.learnerId}.`);
      await load();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  function download() {
    const cell = (v: unknown) => `"${String(v ?? "").replace(/"/g, '""')}"`;
    const rows = [
      ["Learner ID", "First name", "Middle name", "Family name", "Sex", "Year first enrolled", "Enrolment school", "Current school", "Status"],
      ...shown.map((l) => [l.learnerId, l.firstName, l.middleName, l.lastName, l.sex, l.yearFirstEnrolled, schoolName(l.enrolmentSchoolId), schoolName(l.schoolId), l.status]),
    ];
    const blob = new Blob([rows.map((r) => r.map(cell).join(",")).join("\n")], { type: "text/csv" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = `learner-register${chosen ? "-" + chosen.name.replace(/\W+/g, "-") : ""}.csv`;
    a.click();
    URL.revokeObjectURL(a.href);
  }

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Learner register</h1>
          <p className="muted">
            Each learner is registered once and keeps one ID for good, even
            after changing class or school. IDs are only issued here.
          </p>
        </div>
        <button className="btn ghost" onClick={download} disabled={!shown.length}>
          Download list
        </button>
        <button
          className="btn"
          onClick={() =>
            setDraft({ schoolId, firstName: "", middleName: "", lastName: "", sex: "", yearFirstEnrolled: String(new Date().getFullYear()), status: "Active", notes: "" })
          }
        >
          Register a learner
        </button>
      </div>
      {uncoded > 0 && (
        <p className="warn-box">
          {uncoded} active school{uncoded === 1 ? " has" : "s have"} no school
          code yet, so learners there cannot be given IDs. Add the code numbers
          under Schools.
        </p>
      )}
      <div className="head">
        <select style={{ width: 280 }} value={schoolId} onChange={(e) => setSchoolId(e.target.value)} aria-label="School">
          <option value="">Every school</option>
          {schools.map((s) => (
            <option key={s.id} value={s.id}>
              {s.name} {s.code ? `(${s.code})` : "(no code)"}
            </option>
          ))}
        </select>
        <div className="grow">
          <input type="search" placeholder="Search by name or learner ID" value={q} onChange={(e) => setQ(e.target.value)} />
        </div>
      </div>
      <p className="muted small">
        {learners.length} learner{learners.length === 1 ? "" : "s"}
        {withoutId > 0 && `, ${withoutId} without an ID`}
        {chosen?.code && ` · next free serial at ${chosen.name}: ${String(chosen.nextLearnerSerial ?? 1).padStart(4, "0")}`}
      </p>
      {error && !draft && <p className="error">{error}</p>}
      {note && <p className="ok">{note}</p>}
      <div className="card table-card">
        <table>
          <thead>
            <tr>
              <th>Learner ID</th>
              <th>Name</th>
              <th>Sex</th>
              <th>Enrolled</th>
              <th>Current school</th>
              <th>Status</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {shown.map((l) => (
              <tr key={l.id} className={l.status === "Active" ? "" : "off"}>
                <td style={{ whiteSpace: "nowrap", fontFamily: "ui-monospace, Menlo, monospace", fontSize: 13 }}>
                  {l.learnerId ?? <span className="tag off">No ID yet</span>}
                </td>
                <td>{name(l)}</td>
                <td>{l.sex ?? "–"}</td>
                <td>{l.yearFirstEnrolled ?? "–"}</td>
                <td className="small">
                  {schoolName(l.schoolId)}
                  {l.enrolmentSchoolId && l.enrolmentSchoolId !== l.schoolId && (
                    <div className="muted">first enrolled at {schoolName(l.enrolmentSchoolId)}</div>
                  )}
                </td>
                <td>{l.status}</td>
                <td>
                  <div className="row-actions">
                    {!l.learnerId && (
                      <button className="btn sm" onClick={() => allocate(l)}>
                        Give ID
                      </button>
                    )}
                    <button
                      className="btn ghost sm"
                      onClick={() =>
                        setDraft({ id: l.id, learnerId: l.learnerId, schoolId: l.schoolId, firstName: l.firstName, middleName: l.middleName, lastName: l.lastName, sex: l.sex ?? "", yearFirstEnrolled: l.yearFirstEnrolled ? String(l.yearFirstEnrolled) : "", status: l.status, notes: l.notes })
                      }
                    >
                      Edit
                    </button>
                  </div>
                </td>
              </tr>
            ))}
            {loaded && !shown.length && (
              <tr>
                <td colSpan={7} className="muted">
                  No learners here yet.
                </td>
              </tr>
            )}
            {!loaded && (
              <tr>
                <td colSpan={7} className="muted">
                  Loading…
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      {draft && (
        <LearnerDialog
          draft={draft}
          schools={schools.filter((s) => s.active || s.id === draft.schoolId)}
          onClose={() => setDraft(null)}
          onSaved={async (message) => {
            setDraft(null);
            setNote(message);
            await load();
          }}
        />
      )}
    </>
  );
}

function LearnerDialog({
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
  const [duplicate, setDuplicate] = useState("");
  const [busy, setBusy] = useState(false);
  const editing = Boolean(d.id);
  const set = (patch: Partial<Draft>) => {
    setDuplicate("");
    setD((x) => ({ ...x, ...patch }));
  };

  async function save(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      if (editing) {
        await api("updateLearner", { ...d });
        onSaved(`${d.firstName} ${d.lastName} was saved.`);
      } else {
        const r = await api<{ learnerId?: string; duplicate?: string }>("registerLearner", {
          ...d,
          confirmDuplicate: Boolean(duplicate),
        });
        if (r.duplicate) {
          setDuplicate(r.duplicate);
          setBusy(false);
          return;
        }
        onSaved(`${d.firstName} ${d.lastName} is registered as ${r.learnerId}.`);
      }
    } catch (err) {
      setError((err as Error).message);
      setBusy(false);
    }
  }

  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <form className="dialog" onSubmit={save}>
        <h2>{editing ? "Edit learner" : "Register a learner"}</h2>
        {editing && (
          <p className="muted">
            Learner ID: <b>{d.learnerId ?? "none yet"}</b>. The ID never
            changes, even when the current school does.
          </p>
        )}
        <label className="field">
          <span>{editing ? "Current school" : "Enrolment school"}</span>
          <select value={d.schoolId} required onChange={(e) => set({ schoolId: e.target.value })}>
            <option value="">Choose a school</option>
            {schools.map((s) => (
              <option key={s.id} value={s.id} disabled={!editing && !s.code}>
                {s.name} {s.code ? `(${s.code})` : "(no code yet)"}
              </option>
            ))}
          </select>
        </label>
        <div className="two">
          <label className="field">
            <span>First name</span>
            <input type="text" value={d.firstName} required onChange={(e) => set({ firstName: e.target.value })} />
          </label>
          <label className="field">
            <span>Middle name (optional)</span>
            <input type="text" value={d.middleName} onChange={(e) => set({ middleName: e.target.value })} />
          </label>
        </div>
        <label className="field">
          <span>Family name</span>
          <input type="text" value={d.lastName} required onChange={(e) => set({ lastName: e.target.value })} />
        </label>
        <div className="two">
          <label className="field">
            <span>Sex</span>
            <select value={d.sex} required onChange={(e) => set({ sex: e.target.value })}>
              <option value="">Choose</option>
              <option value="F">F (girl)</option>
              <option value="M">M (boy)</option>
            </select>
          </label>
          <label className="field">
            <span>Year first enrolled</span>
            <input type="text" inputMode="numeric" value={d.yearFirstEnrolled} onChange={(e) => set({ yearFirstEnrolled: e.target.value })} />
          </label>
        </div>
        {editing && (
          <label className="field">
            <span>Status</span>
            <select value={d.status} onChange={(e) => set({ status: e.target.value })}>
              {LEARNER_STATUSES.map((s) => (
                <option key={s}>{s}</option>
              ))}
            </select>
          </label>
        )}
        <label className="field">
          <span>Notes (optional)</span>
          <input type="text" value={d.notes} onChange={(e) => set({ notes: e.target.value })} />
        </label>
        {duplicate && (
          <p className="warn-box">
            {duplicate} If this is a different child, press the button again to
            register them anyway.
          </p>
        )}
        {error && <p className="error">{error}</p>}
        <div className="foot">
          <button type="button" className="btn ghost" onClick={onClose}>
            Cancel
          </button>
          <button className="btn" disabled={busy}>
            {busy ? "Saving…" : editing ? "Save changes" : duplicate ? "Register anyway" : "Register and give ID"}
          </button>
        </div>
      </form>
    </div>
  );
}
