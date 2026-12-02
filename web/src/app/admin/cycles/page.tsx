"use client";
// Assessment cycles: the 8-week periods learners are assessed in (baseline in
// week 1, endline in week 8). Listed in the order they run.
import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/firebase";
import type { Cycle } from "@/lib/shared";

export default function Cycles() {
  const [cycles, setCycles] = useState<Cycle[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [note, setNote] = useState("");
  const [draft, setDraft] = useState<(Cycle & { isNew: boolean }) | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      setCycles((await api<{ cycles: Cycle[] }>("cycles")).cycles);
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

  const day = (iso: string) =>
    iso ? new Date(iso + "T00:00:00").toLocaleDateString(undefined, { dateStyle: "medium" }) : "–";

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Cycles</h1>
          <p className="muted">
            Learners are assessed at the start and end of each cycle. Add each
            cycle before its baseline assessments are entered.
          </p>
        </div>
        <button className="btn" onClick={() => setDraft({ id: "", startDate: "", endDate: "", isNew: true })}>
          Add a cycle
        </button>
      </div>
      {error && !draft && <p className="error">{error}</p>}
      {note && <p className="ok">{note}</p>}
      <div className="card table-card">
        <table>
          <thead>
            <tr>
              <th>Cycle</th>
              <th>Starts</th>
              <th>Ends</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {cycles.map((c) => (
              <tr key={c.id}>
                <td>
                  <b>{c.id}</b>
                </td>
                <td>{day(c.startDate)}</td>
                <td>{day(c.endDate)}</td>
                <td>
                  <button className="btn ghost sm" onClick={() => setDraft({ ...c, isNew: false })}>
                    Change dates
                  </button>
                </td>
              </tr>
            ))}
            {loaded && !cycles.length && (
              <tr>
                <td colSpan={4} className="muted">
                  No cycles yet. Assessments cannot be entered until one exists.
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
            onSubmit={async (e) => {
              e.preventDefault();
              setBusy(true);
              setError("");
              try {
                await api("saveCycle", { ...draft });
                setNote(`Cycle ${draft.id.toUpperCase()} was saved.`);
                setDraft(null);
                await load();
              } catch (err) {
                setError((err as Error).message);
              }
              setBusy(false);
            }}
          >
            <h2>{draft.isNew ? "Add a cycle" : `Cycle ${draft.id}`}</h2>
            {draft.isNew && (
              <label className="field">
                <span>Cycle code (year, dash, C, number)</span>
                <input type="text" placeholder="2027-C1" value={draft.id} required onChange={(e) => setDraft({ ...draft, id: e.target.value })} />
              </label>
            )}
            <div className="two">
              <label className="field">
                <span>Start date</span>
                <input type="date" value={draft.startDate} required onChange={(e) => setDraft({ ...draft, startDate: e.target.value })} />
              </label>
              <label className="field">
                <span>End date</span>
                <input type="date" value={draft.endDate} required onChange={(e) => setDraft({ ...draft, endDate: e.target.value })} />
              </label>
            </div>
            {error && <p className="error">{error}</p>}
            <div className="foot">
              <button type="button" className="btn ghost" onClick={() => setDraft(null)}>
                Cancel
              </button>
              <button className="btn" disabled={busy}>
                {busy ? "Saving…" : "Save cycle"}
              </button>
            </div>
          </form>
        </div>
      )}
    </>
  );
}
