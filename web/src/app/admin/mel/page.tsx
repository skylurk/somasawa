"use client";
// The M&E dashboard: the whole programme for one cycle, school by school.
// Read-only. Figures follow the learner tracker workbook and the tools
// package's practice standard.
import { useCallback, useEffect, useState } from "react";
import { auth } from "@/lib/firebase";
import type { Dashboard, SchoolFigures } from "@/lib/mel";

const pct = (v: number | null) => (v === null ? "–" : `${Math.round(v * 100)}%`);
const share = (part: number, whole: number) => (whole ? `${Math.round((part * 100) / whole)}%` : "–");

function download(name: string, rows: Record<string, unknown>[]) {
  if (!rows.length) return;
  const cols = Object.keys(rows[0]);
  const cell = (v: unknown) => `"${String(v ?? "").replace(/"/g, '""')}"`;
  const text = [cols.map(cell).join(","), ...rows.map((r) => cols.map((c) => cell(r[c])).join(","))].join("\n");
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([text], { type: "text/csv" }));
  a.download = name;
  a.click();
  URL.revokeObjectURL(a.href);
}

export default function Mel() {
  const [data, setData] = useState<Dashboard | null>(null);
  const [cycle, setCycle] = useState("");
  const [error, setError] = useState("");
  const [open, setOpen] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      const res = await fetch("/api/mel", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${await auth.currentUser?.getIdToken()}`,
        },
        body: JSON.stringify({ cycle }),
      });
      const body = await res.json();
      if (!res.ok) throw new Error(body.error ?? "Something went wrong.");
      setData(body as Dashboard);
      setError("");
    } catch (e) {
      setError((e as Error).message);
    }
  }, [cycle]);
  useEffect(() => {
    // Loads from the server; state is set only after the reply arrives.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load();
  }, [load]);

  if (error && !data) return <p className="error">{error}</p>;
  if (!data) return <p className="muted">Working out the figures…</p>;
  if (!data.cycles.length) {
    return (
      <div className="card">
        <h1>M&amp;E dashboard</h1>
        <p className="muted" style={{ marginBottom: 0 }}>
          No assessment cycle has been set up yet, so there is nothing to
          report. An admin adds cycles under Cycles.
        </p>
      </div>
    );
  }
  const t = data.total;
  const scoredObs = t.meets + t.notYet;
  const stats: [string, string, string][] = [
    ["Learners registered", String(t.learners), t.withoutId ? `${t.withoutId} more have no ID yet` : "all have IDs"],
    ["Assessed at both points", pct(t.lit.coverage), `${t.lit.assessedBoth} of ${t.lit.records} learner records (literacy)`],
    ["Progressed in literacy", pct(t.lit.progressedRate), `${t.lit.progressed} learner${t.lit.progressed === 1 ? "" : "s"} moved up a band`],
    ["Progressed in numeracy", pct(t.num.progressedRate), `${t.num.progressed} learner${t.num.progressed === 1 ? "" : "s"} moved up a band`],
    ["Learners needing action", String(t.needAction), "regressed, persistently stuck or low attendance"],
    ["Lessons meeting the standard", share(t.meets, scoredObs), `${t.meets} of ${scoredObs} scored observations`],
    ["Teachers observed", share(t.teachersObserved, t.teachers), `${t.teachersObserved} of ${t.teachers} teachers this cycle`],
    ["Records with data to complete", String(t.dataIssues), "missing an assessment or attendance"],
  ];
  const row = (s: SchoolFigures) => (
    <>
      <td>{s.learners}</td>
      <td>{pct(s.lit.coverage)}</td>
      <td>{pct(s.lit.progressedRate)}</td>
      <td>{pct(s.num.progressedRate)}</td>
      <td>{s.lit.regressed + s.num.regressed}</td>
      <td>{s.lit.stuck + s.num.stuck}</td>
      <td>{s.lowAttendance}</td>
      <td>
        <b>{s.needAction}</b>
      </td>
      <td>{s.dataIssues}</td>
      <td>
        {s.teachersObserved}/{s.teachers}
      </td>
      <td>{share(s.meets, s.meets + s.notYet)}</td>
    </>
  );

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>M&amp;E dashboard</h1>
          <p className="muted">
            The whole programme for one cycle. Read coverage first: where few
            learners were assessed at both points, the other figures say little.
          </p>
        </div>
        <label className="field" style={{ margin: 0 }}>
          <span>Cycle</span>
          <select value={data.cycle} onChange={(e) => setCycle(e.target.value)}>
            {data.cycles.map((c) => (
              <option key={c.id}>{c.id}</option>
            ))}
          </select>
        </label>
      </div>
      {error && <p className="error">{error}</p>}

      <div className="grid" style={{ gridTemplateColumns: "repeat(auto-fill, minmax(230px, 1fr))" }}>
        {stats.map(([label, value, note]) => (
          <div className="card stat" key={label}>
            <span className="muted small">{label}</span>
            <b>{value}</b>
            <span className="muted small">{note}</span>
          </div>
        ))}
      </div>

      <div className="head" style={{ marginTop: 28 }}>
        <h2 className="grow" style={{ margin: 0 }}>
          Schools
        </h2>
        <span className="muted small">Those with most learners needing action come first.</span>
      </div>
      <div className="card table-card">
        <table>
          <thead>
            <tr>
              <th>School</th>
              <th>Learners</th>
              <th>Coverage</th>
              <th>Lit. progressed</th>
              <th>Num. progressed</th>
              <th>Regressed</th>
              <th>Stuck</th>
              <th>Low attend.</th>
              <th>Need action</th>
              <th>Data gaps</th>
              <th>Observed</th>
              <th>Meet standard</th>
            </tr>
          </thead>
          <tbody>
            {data.schools.map((s) => (
              <tr key={s.id} onClick={() => setOpen(open === s.name ? null : s.name)} style={{ cursor: "pointer" }}>
                <td>
                  <b>{s.name}</b>
                  <div className="muted small">{s.code ?? "no code"}</div>
                </td>
                {row(s)}
              </tr>
            ))}
            <tr style={{ background: "var(--page)" }}>
              <td>
                <b>All schools</b>
              </td>
              {row(t)}
            </tr>
          </tbody>
        </table>
      </div>
      <p className="muted small" style={{ marginTop: 8 }}>
        Regressed and stuck count literacy and numeracy together. Click a
        school to list its learners needing action below.
      </p>

      {open && (
        <div className="card table-card" style={{ marginTop: 12 }}>
          <table>
            <thead>
              <tr>
                <th>{open}: learners needing action</th>
                <th>Literacy</th>
                <th>Numeracy</th>
                <th>Attendance</th>
                <th>Mentor decision</th>
                <th>Follow-up</th>
              </tr>
            </thead>
            <tbody>
              {data.learners
                .filter((l) => l.school === open && l.needsAction)
                .map((l) => (
                  <tr key={l.learnerId}>
                    <td>
                      {l.name}
                      <div className="muted small">
                        {l.learnerId} · {l.level}
                      </div>
                    </td>
                    <td>{l.litStatus}</td>
                    <td>{l.numStatus}</td>
                    <td>
                      {l.attendance || "–"} {l.attendanceFlag !== "OK" ? `(${l.attendanceFlag})` : ""}
                    </td>
                    <td>{l.mentorDecision || <span className="muted">not recorded</span>}</td>
                    <td>{l.followUp || "–"}</td>
                  </tr>
                ))}
              {!data.learners.some((l) => l.school === open && l.needsAction) && (
                <tr>
                  <td colSpan={6} className="muted">
                    No learner at {open} needs action in this cycle.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      <h2 style={{ marginTop: 28 }}>Downloads</h2>
      <div className="card row-actions">
        <button className="btn ghost" disabled={!data.learners.length} onClick={() => download(`learner-results-${data.cycle}.csv`, data.learners)}>
          Learner results ({data.learners.length})
        </button>
        <button className="btn ghost" disabled={!data.observations.length} onClick={() => download(`observations-${data.cycle}.csv`, data.observations)}>
          Observations ({data.observations.length})
        </button>
        <button
          className="btn ghost"
          onClick={() =>
            download(
              `schools-${data.cycle}.csv`,
              [...data.schools, t].map((s) => ({
                school: s.name,
                code: s.code ?? "",
                learnersRegistered: s.learners,
                learnersWithoutId: s.withoutId,
                learnerRecords: s.records,
                litAssessedBoth: s.lit.assessedBoth,
                litProgressed: s.lit.progressed,
                litNoMovement: s.lit.noMovement,
                litStuck: s.lit.stuck,
                litRegressed: s.lit.regressed,
                litAtCeiling: s.lit.atCeiling,
                numAssessedBoth: s.num.assessedBoth,
                numProgressed: s.num.progressed,
                numNoMovement: s.num.noMovement,
                numStuck: s.num.stuck,
                numRegressed: s.num.regressed,
                numAtCeiling: s.num.atCeiling,
                lowAttendance: s.lowAttendance,
                learnersNeedingAction: s.needAction,
                recordsWithDataGaps: s.dataIssues,
                teachers: s.teachers,
                teachersObserved: s.teachersObserved,
                observations: s.observations,
                meetStandard: s.meets,
                notYetMeeting: s.notYet,
                insufficientEvidence: s.insufficient,
              })),
            )
          }
        >
          School summary
        </button>
      </div>
      <p className="muted small" style={{ marginTop: 8 }}>
        These files hold learners&apos; names and results. Keep them as carefully
        as the paper records.
      </p>
    </>
  );
}
