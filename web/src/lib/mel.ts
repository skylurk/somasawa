// What the M&E dashboard shows, worked out from the saved records.
// Pure functions: the server route feeds them data, and tests can too.
import { summary, trackerRows, type Result, type TrackerRow } from "./tracker";

/** Section C items, which decide the practice standard (tools package 3.5). */
const PRACTICE = Array.from({ length: 14 }, (_, i) => `TP${i + 1}`);

/** An observation's practice total and outcome, as the phone app scores it. */
export function practiceOf(scores: Record<string, string> | undefined) {
  let applicable = 0;
  let points = 0;
  for (const code of PRACTICE) {
    const n = Number.parseInt(scores?.[code] ?? "", 10);
    if (Number.isNaN(n)) continue; // NA or unanswered
    applicable++;
    points += n;
  }
  const max = applicable * 3;
  const outcome =
    applicable < 10 ? "Insufficient evidence" : points * 100 >= 75 * max ? "Meets standard" : "Does not yet meet standard";
  return { applicable, points, max, percent: max ? (points * 100) / max : null, outcome };
}

export type SubjectFigures = ReturnType<typeof summary>;
export type SchoolFigures = {
  id: string;
  name: string;
  code: string | null;
  learners: number;
  withoutId: number;
  records: number;
  lit: SubjectFigures;
  num: SubjectFigures;
  needAction: number;
  dataIssues: number;
  lowAttendance: number;
  teachers: number;
  teachersObserved: number;
  observations: number;
  meets: number;
  notYet: number;
  insufficient: number;
};
export type LearnerLine = {
  learnerId: string;
  name: string;
  school: string;
  level: string;
  stream: string;
  litBase: string;
  litEnd: string;
  litStatus: string;
  numBase: string;
  numEnd: string;
  numStatus: string;
  attendance: string;
  attendanceFlag: string;
  needsAction: boolean;
  dataIssues: string;
  litAction: string;
  numAction: string;
  mentorDecision: string;
  followUp: string;
};
export type ObservationLine = {
  date: string;
  school: string;
  teacher: string;
  observer: string;
  sessionType: string;
  applicable: number;
  points: number;
  max: number;
  percent: string;
  outcome: string;
};
export type Dashboard = {
  cycle: string;
  cycles: { id: string; startDate: string; endDate: string }[];
  schools: SchoolFigures[];
  total: SchoolFigures;
  learners: LearnerLine[];
  observations: ObservationLine[];
};

// eslint-disable-next-line @typescript-eslint/no-explicit-any
type Doc = Record<string, any>;

const addSubject = (a: SubjectFigures, b: SubjectFigures): SubjectFigures => {
  const sum = {
    records: a.records + b.records,
    assessedBoth: a.assessedBoth + b.assessedBoth,
    progressed: a.progressed + b.progressed,
    noMovement: a.noMovement + b.noMovement,
    stuck: a.stuck + b.stuck,
    regressed: a.regressed + b.regressed,
    atCeiling: a.atCeiling + b.atCeiling,
  };
  const canProgress = sum.assessedBoth - sum.atCeiling;
  return {
    ...sum,
    coverage: sum.records ? sum.assessedBoth / sum.records : null,
    progressedRate: canProgress > 0 ? sum.progressed / canProgress : null,
  };
};

export function buildDashboard(input: {
  cycle: string;
  cycles: { id: string; startDate: string; endDate: string }[];
  schools: Doc[];
  students: Doc[];
  results: Result[];
  observations: Doc[];
  educators: Doc[];
}): Dashboard {
  const { cycle, cycles } = input;
  const order = cycles.map((c) => c.id);
  const chosen = cycles.find((c) => c.id === cycle);
  const inCycle = (iso: string) =>
    !!chosen && iso.slice(0, 10) >= chosen.startDate && iso.slice(0, 10) <= chosen.endDate;
  const studentName = new Map(
    input.students.map((s) => [s.id, [s.firstName, s.middleName, s.lastName].filter(Boolean).join(" ")]),
  );
  const educatorName = new Map(input.educators.map((e) => [e.id, `${e.firstName ?? ""} ${e.lastName ?? ""}`.trim()]));
  const learners: LearnerLine[] = [];
  const observations: ObservationLine[] = [];
  const pct = (v: number | null) => (v === null ? "" : `${Math.round(v * 100)}%`);

  const schools = input.schools
    .filter((s) => s.active !== false)
    .map((s): SchoolFigures => {
      const rows: TrackerRow[] = trackerRows(
        input.results.filter((r) => r.schoolId === s.id),
        order,
        cycle,
      );
      for (const r of rows) {
        learners.push({
          learnerId: r.result.learnerId ?? "",
          name: studentName.get(r.result.studentId) ?? "",
          school: s.name,
          level: r.result.level ?? "",
          stream: r.result.stream ?? "",
          litBase: r.result.litBase ?? "",
          litEnd: r.result.litEnd ?? "",
          litStatus: r.lit,
          numBase: r.result.numBase ?? "",
          numEnd: r.result.numEnd ?? "",
          numStatus: r.num,
          attendance: pct(r.attendancePct),
          attendanceFlag: r.attendanceFlag,
          needsAction: r.actOn,
          dataIssues: r.dataIssues.join("; "),
          litAction: r.litAction,
          numAction: r.numAction,
          mentorDecision: r.result.mentorDecision ?? "",
          followUp: r.result.followUpStatus ?? "",
        });
      }
      const mine = input.students.filter((x) => x.schoolId === s.id && x.active !== false);
      const obs = input.observations.filter((o) => o.schoolId === s.id && inCycle(String(o.date ?? "")));
      const scored = obs.map((o) => ({ o, p: practiceOf(o.scores) }));
      for (const { o, p } of scored) {
        observations.push({
          date: String(o.date ?? "").slice(0, 10),
          school: s.name,
          teacher: o.teacherName ?? educatorName.get(o.teacherId) ?? "",
          observer: o.observerName ?? educatorName.get(o.observerId) ?? "",
          sessionType: o.sessionType ?? "",
          applicable: p.applicable,
          points: p.points,
          max: p.max,
          percent: p.percent === null ? "" : `${p.percent.toFixed(1)}%`,
          outcome: p.outcome,
        });
      }
      const count = (name: string) => scored.filter((x) => x.p.outcome === name).length;
      return {
        id: s.id,
        name: s.name,
        code: s.code ?? null,
        learners: mine.filter((x) => x.learnerId).length,
        withoutId: mine.filter((x) => !x.learnerId).length,
        records: rows.length,
        lit: summary(rows, "lit"),
        num: summary(rows, "num"),
        needAction: rows.filter((r) => r.actOn).length,
        dataIssues: rows.filter((r) => r.dataIssues.length).length,
        lowAttendance: rows.filter((r) => r.attendanceFlag === "Low attendance").length,
        teachers: input.educators.filter(
          (e) => e.active !== false && ["teacher", "leadTeacher"].includes(e.role) && (e.schoolIds ?? []).includes(s.id),
        ).length,
        teachersObserved: new Set(obs.map((o) => o.teacherId)).size,
        observations: obs.length,
        meets: count("Meets standard"),
        notYet: count("Does not yet meet standard"),
        insufficient: count("Insufficient evidence"),
      };
    })
    // Schools needing attention first, as on the workbook's School view.
    .sort((a, b) => b.needAction - a.needAction || b.dataIssues - a.dataIssues || a.name.localeCompare(b.name));

  const zero = summary([], "lit");
  const numeric = ["learners", "withoutId", "records", "needAction", "dataIssues", "lowAttendance", "teachers", "teachersObserved", "observations", "meets", "notYet", "insufficient"] as const;
  const total = schools.reduce<SchoolFigures>(
    (t, s) => {
      for (const k of numeric) t[k] += s[k];
      t.lit = addSubject(t.lit, s.lit);
      t.num = addSubject(t.num, s.num);
      return t;
    },
    { id: "", name: "All schools", code: null, lit: zero, num: zero, ...Object.fromEntries(numeric.map((k) => [k, 0])) } as SchoolFigures,
  );
  learners.sort((a, b) => a.school.localeCompare(b.school) || a.learnerId.localeCompare(b.learnerId));
  observations.sort((a, b) => b.date.localeCompare(a.date));
  return { cycle, cycles, schools, total, learners, observations };
}
