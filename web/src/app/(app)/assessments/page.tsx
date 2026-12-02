"use client";
// Learner assessment (MLE tool T2): one row per learner per cycle, with the
// highest band reached at baseline and at endline. Entered here from the
// paper sheet, a class at a time.
import { useEffect, useMemo, useState } from "react";
import { useApp } from "@/components/app-shell";
import { db } from "@/lib/firebase";
import { collection, getDocs } from "firebase/firestore";
import { dayIso, save, watch, type Rec } from "@/lib/db";
import {
  BANDS,
  LEVELS,
  NOT_ASSESSED,
  asksComprehension,
  movement,
  type Cycle,
  type Level,
} from "@/lib/shared";

type Point = "Base" | "End";
type Row = {
  level: string;
  stream: string;
  age: string;
  difficulty: string;
  lit: string;
  num: string;
  notAssessed: string;
  q1: string;
  q2: string;
  /** Sessions the learner attended in the cycle; entered with the endline. */
  attended: string;
};
const blank: Row = { level: "", stream: "", age: "", difficulty: "", lit: "", num: "", notAssessed: "", q1: "", q2: "", attended: "" };

/** What the form shows for a learner, from their saved result (if any). */
function rowFrom(result: Rec | undefined, point: Point): Row {
  if (!result) return { ...blank };
  return {
    level: result.level ?? "",
    stream: result.stream ?? "",
    age: result.age == null ? "" : String(result.age),
    difficulty: result.difficulty ?? "",
    lit: result[`lit${point}`] ?? "",
    num: result[`num${point}`] ?? "",
    notAssessed: result[`notAssessed${point}`] ?? "",
    q1: result[`compQ1${point}`] ?? "",
    q2: result[`compQ2${point}`] ?? "",
    attended: result.sessionsAttended == null ? "" : String(result.sessionsAttended),
  };
}

/** A problem that stops a row being saved, or null. A blank row is skipped. */
function problem(r: Row, held: string): string | null {
  const touched = r.lit || r.num || r.notAssessed;
  if (!touched) return null;
  if (r.attended) {
    if (!held) return "Enter the sessions held in the cycle, above the table.";
    if (Number(r.attended) > Number(held)) return "Attended cannot be more than sessions held.";
  }
  if (!r.level) return "Choose the level.";
  if (r.notAssessed) return r.lit || r.num ? "Give a band or a reason, not both." : null;
  if (!r.lit || !r.num) return "Give both bands, or a reason the learner was not assessed.";
  const age = Number(r.age);
  if (!r.age || !Number.isInteger(age) || age < 3 || age > 16) return "Age must be 3 to 16.";
  if (!r.difficulty) return "Answer the difficulty question.";
  if (asksComprehension(r.level, r.lit) && (!r.q1 || !r.q2)) return "Record comprehension Q1 and Q2.";
  return null;
}

export default function Assessments() {
  const { me, schools } = useApp();
  const [allSchools, setAllSchools] = useState<{ id: string; name: string }[]>([]);
  const [cycles, setCycles] = useState<Cycle[] | null>(null);
  const [cycleId, setCycleId] = useState("");
  const [schoolId, setSchoolId] = useState("");
  const [point, setPoint] = useState<Point>("Base");
  const [learners, setLearners] = useState<Rec[]>([]);
  const [results, setResults] = useState<Rec[]>([]);
  const [edits, setEdits] = useState<Record<string, Row>>({});
  const [stream, setStream] = useState("");
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState("");
  const [error, setError] = useState("");
  const [showErrors, setShowErrors] = useState(false);
  const [heldEdit, setHeldEdit] = useState<string | null>(null);

  // Coordinators see every school; everyone else, their own.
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
  // The cycle running today, else the latest one.
  const today = dayIso(new Date()).slice(0, 10);
  const cycle =
    cycleId ||
    cycles?.find((c) => c.startDate <= today && today <= c.endDate)?.id ||
    cycles?.[cycles.length - 1]?.id ||
    "";

  useEffect(() => {
    if (!school) return;
    return watch("students", [["schoolId", "==", school]], (rows) =>
      setLearners(
        rows
          .filter((l) => l.active !== false)
          .sort((a, b) => String(a.learnerId ?? "~").localeCompare(String(b.learnerId ?? "~"))),
      ),
    );
  }, [school]);
  useEffect(() => {
    if (!school || !cycle) return;
    return watch("cycleResults", [["schoolId", "==", school], ["cycleId", "==", cycle]], setResults, setError);
  }, [school, cycle]);

  const byStudent = useMemo(() => new Map(results.map((r) => [r.studentId as string, r])), [results]);
  const registered = learners.filter((l) => l.learnerId);
  const unregistered = learners.length - registered.length;
  const streams = useMemo(
    () => [...new Set(results.map((r) => r.stream as string).filter(Boolean))].sort(),
    [results],
  );
  const shown = registered.filter((l) => !stream || byStudent.get(l.id)?.stream === stream || edits[l.id]);
  const rowOf = (id: string) => edits[id] ?? rowFrom(byStudent.get(id), point);
  const change = (id: string, patch: Partial<Row>) => {
    setNote("");
    setEdits((e) => {
      const next = { ...rowOf(id), ...patch };
      // A band outside the new level's scale is cleared, never kept.
      const scale = BANDS[next.level as Level];
      if (scale && next.lit && !scale.lit.includes(next.lit)) next.lit = "";
      if (scale && next.num && !scale.num.includes(next.num)) next.num = "";
      if (next.notAssessed) Object.assign(next, { lit: "", num: "", q1: "", q2: "" });
      if (!asksComprehension(next.level, next.lit)) Object.assign(next, { q1: "", q2: "" });
      return { ...e, [id]: next };
    });
  };
  // Sessions held is one number for the school's cycle, as on the cycle register.
  const heldSaved = results.find((r) => r.sessionsHeld != null)?.sessionsHeld;
  const held = heldEdit ?? (heldSaved == null ? "" : String(heldSaved));
  const changed = Object.keys(edits);
  const problems = changed.filter((id) => problem(edits[id], held));

  async function saveAll() {
    setShowErrors(true);
    setError("");
    if (problems.length) return;
    setBusy(true);
    let saved = 0;
    try {
      for (const id of changed) {
        const r = edits[id];
        if (!(r.lit || r.num || r.notAssessed)) continue;
        const learner = learners.find((l) => l.id === id)!;
        const before = byStudent.get(id);
        await save(
          "cycleResults",
          `${cycle}_${id}`,
          {
            ...(before ? Object.fromEntries(Object.entries(before).filter(([k]) => k !== "audit" && k !== "id")) : {}),
            cycleId: cycle,
            schoolId: school,
            studentId: id,
            learnerId: learner.learnerId,
            level: r.level,
            stream: r.stream.trim(),
            age: r.age ? Number(r.age) : (before?.age ?? null),
            difficulty: r.difficulty || (before?.difficulty ?? null),
            [`lit${point}`]: r.lit || null,
            [`num${point}`]: r.num || null,
            [`notAssessed${point}`]: r.notAssessed || null,
            [`compQ1${point}`]: r.q1 || null,
            [`compQ2${point}`]: r.q2 || null,
            [`assessor${point}`]: me.id,
            [`date${point}`]: dayIso(new Date()),
            ...(point === "End"
              ? {
                  sessionsHeld: held ? Number(held) : (before?.sessionsHeld ?? null),
                  sessionsAttended: r.attended ? Number(r.attended) : (before?.sessionsAttended ?? null),
                }
              : {}),
          },
          before,
        );
        saved++;
      }
      setEdits({});
      setShowErrors(false);
      setNote(`Saved ${saved} learner${saved === 1 ? "" : "s"}.`);
    } catch {
      setError(`Saved ${saved}, then stopped. Check your connection and press Save again.`);
    }
    setBusy(false);
  }

  if (cycles === null) return <p className="muted">Loading…</p>;
  if (!cycles.length) {
    return (
      <div className="card">
        <h1>Assessments</h1>
        <p className="muted" style={{ marginBottom: 0 }}>
          No assessment cycle has been set up yet. An admin adds cycles in the
          Admin dashboard, under Cycles.
        </p>
      </div>
    );
  }
  const other: Point = point === "Base" ? "End" : "Base";
  const done = registered.filter((l) => {
    const r = byStudent.get(l.id);
    return r && (r[`lit${point}`] || r[`notAssessed${point}`]);
  }).length;

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Assessments</h1>
          <p className="muted">
            Enter the highest band each learner reached, from the paper
            assessment sheet. A blank is not &ldquo;no progress&rdquo;: give a
            band or a reason.
          </p>
        </div>
      </div>
      <div className="head">
        <label className="field" style={{ margin: 0 }}>
          <span>Cycle</span>
          <select value={cycle} onChange={(e) => { setCycleId(e.target.value); setEdits({}); }}>
            {cycles.map((c) => (
              <option key={c.id}>{c.id}</option>
            ))}
          </select>
        </label>
        {mySchools.length > 1 && (
          <label className="field" style={{ margin: 0 }}>
            <span>School</span>
            <select value={school} onChange={(e) => { setSchoolId(e.target.value); setEdits({}); setStream(""); }}>
              {mySchools.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.name}
                </option>
              ))}
            </select>
          </label>
        )}
        <label className="field" style={{ margin: 0 }}>
          <span>Assessment point</span>
          <select value={point} onChange={(e) => { setPoint(e.target.value as Point); setEdits({}); setHeldEdit(null); }}>
            <option value="Base">Baseline (week 1)</option>
            <option value="End">Endline (week 8)</option>
          </select>
        </label>
        {streams.length > 0 && (
          <label className="field" style={{ margin: 0 }}>
            <span>Class / stream</span>
            <select value={stream} onChange={(e) => setStream(e.target.value)}>
              <option value="">All</option>
              {streams.map((s) => (
                <option key={s}>{s}</option>
              ))}
            </select>
          </label>
        )}
        {point === "End" && (
          <label className="field" style={{ margin: 0 }}>
            <span>Sessions held in the cycle</span>
            <input type="text" inputMode="numeric" style={{ width: 120 }} value={held} onChange={(e) => setHeldEdit(e.target.value.replace(/\D/g, ""))} />
          </label>
        )}
      </div>
      <p className="muted small">
        {done} of {registered.length} learners have a {point === "Base" ? "baseline" : "endline"} entry.
        {unregistered > 0 &&
          ` ${unregistered} learner${unregistered === 1 ? " has" : "s have"} no learner ID yet and cannot be assessed until an admin gives one.`}
      </p>
      {error && <p className="error">{error}</p>}
      {note && <p className="ok">{note}</p>}

      <div className="card table-card">
        <table className="entry">
          <thead>
            <tr>
              <th>Learner</th>
              <th>Level</th>
              <th>Class / stream</th>
              <th>Age</th>
              <th title="Difficulty seeing, hearing, talking or walking">Difficulty</th>
              <th>Literacy</th>
              <th>Numeracy</th>
              <th>Not assessed</th>
              {point === "End" && <th title="Sessions this learner attended in the cycle">Attended</th>}
              <th>{point === "Base" ? "Endline" : "Baseline"}</th>
            </tr>
          </thead>
          <tbody>
            {shown.map((l) => {
              const r = rowOf(l.id);
              const saved = byStudent.get(l.id);
              const scale = BANDS[r.level as Level];
              const bad = showErrors && edits[l.id] ? problem(edits[l.id], held) : null;
              const litMove = scale && saved ? movement(scale.lit, saved.litBase, saved.litEnd) : null;
              const numMove = scale && saved ? movement(scale.num, saved.numBase, saved.numEnd) : null;
              return (
                <tr key={l.id} className={edits[l.id] ? "dirty" : ""}>
                  <td>
                    <b>{[l.firstName, l.middleName, l.lastName].filter(Boolean).join(" ")}</b>
                    <div className="muted small">
                      {l.learnerId} · {l.sex ?? "?"}
                    </div>
                    {bad && <div className="error small">{bad}</div>}
                  </td>
                  <td>
                    <select value={r.level} onChange={(e) => change(l.id, { level: e.target.value })} aria-label="Level">
                      <option value="">–</option>
                      {LEVELS.map((x) => (
                        <option key={x}>{x}</option>
                      ))}
                    </select>
                  </td>
                  <td>
                    <input type="text" value={r.stream} onChange={(e) => change(l.id, { stream: e.target.value })} aria-label="Class or stream" style={{ width: 90 }} />
                  </td>
                  <td>
                    <input type="text" inputMode="numeric" value={r.age} onChange={(e) => change(l.id, { age: e.target.value.replace(/\D/g, "") })} aria-label="Age" style={{ width: 52 }} />
                  </td>
                  <td>
                    <select value={r.difficulty} onChange={(e) => change(l.id, { difficulty: e.target.value })} aria-label="Difficulty seeing, hearing, talking or walking">
                      <option value="">–</option>
                      <option value="N">No</option>
                      <option value="Y">Yes</option>
                    </select>
                  </td>
                  <td>
                    <select value={r.lit} disabled={!scale || !!r.notAssessed} onChange={(e) => change(l.id, { lit: e.target.value })} aria-label="Literacy band">
                      <option value="">–</option>
                      {scale?.lit.map((x) => (
                        <option key={x}>{x}</option>
                      ))}
                    </select>
                    {asksComprehension(r.level, r.lit) && (
                      <div className="comp">
                        {(["q1", "q2"] as const).map((q) => (
                          <select key={q} value={r[q]} onChange={(e) => change(l.id, { [q]: e.target.value })} aria-label={`Comprehension ${q.toUpperCase()}`}>
                            <option value="">{q.toUpperCase()}?</option>
                            <option value="can">{q.toUpperCase()} can</option>
                            <option value="cannot">{q.toUpperCase()} cannot</option>
                          </select>
                        ))}
                      </div>
                    )}
                  </td>
                  <td>
                    <select value={r.num} disabled={!scale || !!r.notAssessed} onChange={(e) => change(l.id, { num: e.target.value })} aria-label="Numeracy band">
                      <option value="">–</option>
                      {scale?.num.map((x) => (
                        <option key={x}>{x}</option>
                      ))}
                    </select>
                  </td>
                  <td>
                    <select value={r.notAssessed} onChange={(e) => change(l.id, { notAssessed: e.target.value })} aria-label="Reason not assessed">
                      <option value="">–</option>
                      {NOT_ASSESSED.map((x) => (
                        <option key={x.id} value={x.id}>
                          {x.label}
                        </option>
                      ))}
                    </select>
                  </td>
                  {point === "End" && (
                    <td>
                      <input type="text" inputMode="numeric" value={r.attended} onChange={(e) => change(l.id, { attended: e.target.value.replace(/\D/g, "") })} aria-label="Sessions attended" style={{ width: 60 }} />
                    </td>
                  )}
                  <td className="small">
                    {saved?.[`notAssessed${other}`]
                      ? NOT_ASSESSED.find((x) => x.id === saved[`notAssessed${other}`])?.label
                      : saved?.[`lit${other}`]
                        ? `${saved[`lit${other}`]} / ${saved[`num${other}`]}`
                        : "–"}
                    {(litMove || numMove) && (
                      <div className="muted">
                        Lit: {litMove ?? "–"} · Num: {numMove ?? "–"}
                      </div>
                    )}
                  </td>
                </tr>
              );
            })}
            {!shown.length && (
              <tr>
                <td colSpan={10} className="muted">
                  No registered learners at this school yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      <div className="savebar">
        <span className="muted">
          {changed.length
            ? `${changed.length} unsaved row${changed.length === 1 ? "" : "s"}`
            : "No unsaved changes"}
          {showErrors && problems.length > 0 && ` · ${problems.length} need${problems.length === 1 ? "s" : ""} fixing`}
        </span>
        <button className="btn ghost" disabled={!changed.length || busy} onClick={() => { setEdits({}); setShowErrors(false); }}>
          Discard
        </button>
        <button className="btn" disabled={!changed.length || busy} onClick={saveAll}>
          {busy ? "Saving…" : "Save"}
        </button>
      </div>
    </>
  );
}
