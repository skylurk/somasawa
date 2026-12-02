"use client";
// The learner tracker (MLE tool T3): what the assessment results mean.
// Every figure and label here comes from lib/tracker.ts, which follows the
// formulas in the tracker workbook.
import { useEffect, useMemo, useState } from "react";
import { collection, getDocs } from "firebase/firestore";
import { useApp } from "@/components/app-shell";
import { db } from "@/lib/firebase";
import { dayIso, patch, watch, type Rec } from "@/lib/db";
import { FOLLOW_UP, MENTOR_DECISIONS, summary, trackerRows, type TrackerRow } from "@/lib/tracker";
import type { Cycle } from "@/lib/shared";

const tone = (st: string) =>
  st === "Progressed"
    ? "good"
    : st === "Regressed" || st === "Persistently stuck" || st === "Low attendance"
      ? "bad"
      : st === "At ceiling"
        ? "top"
        : st.startsWith("Missing") || st.startsWith("Invalid")
          ? "warn"
          : "";
const pct = (v: number | null) => (v === null ? "–" : `${Math.round(v * 100)}%`);

export default function Tracker() {
  const { me, schools } = useApp();
  const [allSchools, setAllSchools] = useState<{ id: string; name: string }[]>([]);
  const [cycles, setCycles] = useState<Cycle[] | null>(null);
  const [cycleId, setCycleId] = useState("");
  const [schoolId, setSchoolId] = useState("");
  const [results, setResults] = useState<Rec[]>([]);
  const [learners, setLearners] = useState<Rec[]>([]);
  const [error, setError] = useState("");
  const [view, setView] = useState<"act" | "data" | "all">("act");

  useEffect(() => {
    getDocs(collection(db, "cycles"))
      .then((snap) =>
        setCycles(
          snap.docs
            .map((d) => ({ id: d.id, startDate: d.data().startDate ?? "", endDate: d.data().endDate ?? "" }))
            .sort((a, b) => a.startDate.localeCompare(b.startDate)),
        ),
      )
      .catch(() => setCycles([]));
    if (me.role === "programCoordinator") {
      getDocs(collection(db, "schools"))
        .then((snap) =>
          setAllSchools(
            snap.docs
              .filter((d) => d.data().active !== false)
              .map((d) => ({ id: d.id, name: d.data().name as string }))
              .sort((a, b) => a.name.localeCompare(b.name)),
          ),
        )
        .catch(() => {});
    }
  }, [me.role]);
  const mySchools = me.role === "programCoordinator" ? allSchools : schools;
  const school = schoolId || mySchools[0]?.id || "";
  const today = dayIso(new Date()).slice(0, 10);
  const cycle =
    cycleId ||
    cycles?.find((c) => c.startDate <= today && today <= c.endDate)?.id ||
    cycles?.[cycles.length - 1]?.id ||
    "";

  // Every cycle's results for the school: "stuck" looks back at earlier cycles.
  useEffect(() => {
    if (!school) return;
    const stops = [
      watch("cycleResults", [["schoolId", "==", school]], setResults, setError),
      watch("students", [["schoolId", "==", school]], setLearners),
    ];
    return () => stops.forEach((s) => s());
  }, [school]);

  const rows = useMemo(
    () => (cycles ? trackerRows(results, cycles.map((c) => c.id), cycle) : []),
    [results, cycles, cycle],
  );
  const nameOf = useMemo(() => {
    const m = new Map(learners.map((l) => [l.id, [l.firstName, l.middleName, l.lastName].filter(Boolean).join(" ")]));
    return (id: string) => m.get(id) ?? "Learner no longer at this school";
  }, [learners]);
  const lit = summary(rows, "lit");
  const num = summary(rows, "num");
  const act = rows.filter((r) => r.actOn);
  const data = rows.filter((r) => r.dataIssues.length);
  const shown = (view === "act" ? act : view === "data" ? data : rows)
    .slice()
    .sort((a, b) => String(a.result.learnerId).localeCompare(String(b.result.learnerId)));

  async function decide(r: TrackerRow, field: "mentorDecision" | "followUpStatus", value: string) {
    setError("");
    try {
      await patch("cycleResults", r.result.id, { [field]: value || null });
    } catch {
      setError("That could not be saved. Check your connection and try again.");
    }
  }

  if (cycles === null) return <p className="muted">Loading…</p>;
  if (!cycles.length) {
    return (
      <div className="card">
        <h1>Learner tracker</h1>
        <p className="muted" style={{ marginBottom: 0 }}>
          No assessment cycle has been set up yet.
        </p>
      </div>
    );
  }

  const lines: [string, (s: ReturnType<typeof summary>) => string][] = [
    ["Learner records", (s) => String(s.records)],
    ["Assessed at both points", (s) => `${s.assessedBoth} (${pct(s.coverage)})`],
    ["Progressed at least one band", (s) => `${s.progressed} (${pct(s.progressedRate)})`],
    ["No movement", (s) => String(s.noMovement)],
    ["Persistently stuck", (s) => String(s.stuck)],
    ["Regressed", (s) => String(s.regressed)],
    ["At ceiling", (s) => String(s.atCeiling)],
  ];

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Learner tracker</h1>
          <p className="muted">
            Who moved, who did not, and who needs someone to act. Worked out
            from the assessments entered for the cycle.
          </p>
        </div>
      </div>
      <div className="head">
        <label className="field" style={{ margin: 0 }}>
          <span>Cycle</span>
          <select value={cycle} onChange={(e) => setCycleId(e.target.value)}>
            {cycles.map((c) => (
              <option key={c.id}>{c.id}</option>
            ))}
          </select>
        </label>
        {mySchools.length > 1 && (
          <label className="field" style={{ margin: 0 }}>
            <span>School</span>
            <select value={school} onChange={(e) => setSchoolId(e.target.value)}>
              {mySchools.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.name}
                </option>
              ))}
            </select>
          </label>
        )}
      </div>
      {error && <p className="error">{error}</p>}

      <div className="card table-card" style={{ marginBottom: 20 }}>
        <table>
          <thead>
            <tr>
              <th>Cycle summary</th>
              <th>Literacy</th>
              <th>Numeracy</th>
            </tr>
          </thead>
          <tbody>
            {lines.map(([label, f]) => (
              <tr key={label}>
                <td>{label}</td>
                <td>{f(lit)}</td>
                <td>{f(num)}</td>
              </tr>
            ))}
            <tr>
              <td>Low attendance (under 50% of sessions)</td>
              <td colSpan={2}>{rows.filter((r) => r.attendanceFlag === "Low attendance").length}</td>
            </tr>
          </tbody>
        </table>
      </div>
      <p className="muted small">
        The progressed rate leaves out learners already at the top band, who
        cannot move up. Read coverage first: if few learners were assessed at
        both points, the other figures say little.
      </p>

      <div className="tabs">
        <button className={view === "act" ? "on" : ""} onClick={() => setView("act")}>
          Needs action ({act.length})
        </button>
        <button className={view === "data" ? "on" : ""} onClick={() => setView("data")}>
          Data to complete ({data.length})
        </button>
        <button className={view === "all" ? "on" : ""} onClick={() => setView("all")}>
          All learners ({rows.length})
        </button>
      </div>
      <div className="card table-card">
        <table className="entry">
          <thead>
            <tr>
              <th>Learner</th>
              <th>Literacy</th>
              <th>Numeracy</th>
              <th>Attendance</th>
              <th>{view === "data" ? "What is missing" : "Recommended action"}</th>
              <th>Mentor decision</th>
              <th>Follow-up</th>
            </tr>
          </thead>
          <tbody>
            {shown.map((r) => (
              <tr key={r.result.id}>
                <td>
                  <b>{nameOf(r.result.studentId)}</b>
                  <div className="muted small">
                    {r.result.learnerId} · {r.result.level}
                    {r.result.stream ? ` · ${r.result.stream}` : ""}
                  </div>
                </td>
                <td>
                  <span className={`st ${tone(r.lit)}`}>{r.lit}</span>
                  <div className="muted small">
                    {r.result.litBase ?? "–"} → {r.result.litEnd ?? "–"}
                  </div>
                </td>
                <td>
                  <span className={`st ${tone(r.num)}`}>{r.num}</span>
                  <div className="muted small">
                    {r.result.numBase ?? "–"} → {r.result.numEnd ?? "–"}
                  </div>
                </td>
                <td>
                  {pct(r.attendancePct)}
                  {r.attendanceFlag !== "OK" && (
                    <div>
                      <span className={`st ${tone(r.attendanceFlag)}`}>{r.attendanceFlag}</span>
                    </div>
                  )}
                </td>
                <td className="small" style={{ maxWidth: 300 }}>
                  {view === "data" ? (
                    r.dataIssues.join("; ")
                  ) : (
                    <>
                      <div>
                        <b>Lit:</b> {r.litAction}
                      </div>
                      <div>
                        <b>Num:</b> {r.numAction}
                      </div>
                    </>
                  )}
                </td>
                <td>
                  <select value={r.result.mentorDecision ?? ""} onChange={(e) => decide(r, "mentorDecision", e.target.value)} aria-label="Mentor decision">
                    <option value="">–</option>
                    {MENTOR_DECISIONS.map((d) => (
                      <option key={d}>{d}</option>
                    ))}
                  </select>
                </td>
                <td>
                  <select value={r.result.followUpStatus ?? ""} onChange={(e) => decide(r, "followUpStatus", e.target.value)} aria-label="Follow-up status">
                    <option value="">–</option>
                    {FOLLOW_UP.map((d) => (
                      <option key={d}>{d}</option>
                    ))}
                  </select>
                </td>
              </tr>
            ))}
            {!shown.length && (
              <tr>
                <td colSpan={7} className="muted">
                  {view === "act"
                    ? "No learner needs action in this cycle."
                    : view === "data"
                      ? "Nothing is missing."
                      : "No assessments have been entered for this cycle."}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </>
  );
}
