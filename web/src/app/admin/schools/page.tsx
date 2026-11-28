"use client";
import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/firebase";
import type { School } from "@/lib/shared";

const blank: School = { id: "", name: "", tscCode: "", phone: "", zone: "", subCounty: "", county: "", active: true };
const fields: [keyof School, string][] = [
  ["name", "School name"],
  ["tscCode", "TSC code"],
  ["phone", "Phone"],
  ["zone", "Zone"],
  ["subCounty", "Sub-county"],
  ["county", "County"],
];

export default function Schools() {
  const [schools, setSchools] = useState<School[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [note, setNote] = useState("");
  const [draft, setDraft] = useState<School | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      setSchools((await api<{ schools: School[] }>("directory")).schools);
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

  async function save(school: School, done: string) {
    setBusy(true);
    setError("");
    setNote("");
    try {
      await api("saveSchool", { ...school });
      setDraft(null);
      setNote(done);
      await load();
    } catch (e) {
      setError((e as Error).message);
    }
    setBusy(false);
  }

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Schools</h1>
          <p className="muted">
            Schools are inactivated, never deleted, so past records stay readable.
          </p>
        </div>
        <button className="btn" onClick={() => setDraft({ ...blank })}>
          Add a school
        </button>
      </div>
      {error && !draft && <p className="error">{error}</p>}
      {note && <p className="ok">{note}</p>}
      <div className="card table-card">
        <table>
          <thead>
            <tr>
              <th>School</th>
              <th>TSC code</th>
              <th>Phone</th>
              <th>Address</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {schools.map((s) => (
              <tr key={s.id} className={s.active ? "" : "off"}>
                <td>
                  {s.name} {!s.active && <span className="tag off">Inactivated</span>}
                </td>
                <td>{s.tscCode || "–"}</td>
                <td>{s.phone || "–"}</td>
                <td className="small">
                  {[s.zone, s.subCounty, s.county].filter(Boolean).join(", ") || "–"}
                </td>
                <td>
                  <div className="row-actions">
                    <button className="btn ghost sm" onClick={() => setDraft({ ...blank, ...s })}>
                      Edit
                    </button>
                    <button
                      className="btn ghost sm"
                      disabled={busy}
                      onClick={() =>
                        save(
                          { ...s, active: !s.active },
                          s.active ? `${s.name} is inactivated.` : `${s.name} is active again.`,
                        )
                      }
                    >
                      {s.active ? "Inactivate" : "Activate"}
                    </button>
                  </div>
                </td>
              </tr>
            ))}
            {loaded && !schools.length && (
              <tr>
                <td colSpan={5} className="muted">
                  There are no schools yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      {draft && (
        <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && setDraft(null)}>
          <form
            className="dialog"
            onSubmit={(e) => {
              e.preventDefault();
              save(draft, `${draft.name} was saved.`);
            }}
          >
            <h2>{draft.id ? "Edit school" : "Add a school"}</h2>
            {fields.map(([key, label]) => (
              <label className="field" key={key}>
                <span>{label}</span>
                <input
                  type="text"
                  required={key === "name"}
                  value={(draft[key] as string | null) ?? ""}
                  onChange={(e) => setDraft({ ...draft, [key]: e.target.value })}
                />
              </label>
            ))}
            {error && <p className="error">{error}</p>}
            <div className="foot">
              <button type="button" className="btn ghost" onClick={() => setDraft(null)}>
                Cancel
              </button>
              <button className="btn" disabled={busy}>
                {busy ? "Saving…" : "Save school"}
              </button>
            </div>
          </form>
        </div>
      )}
    </>
  );
}
