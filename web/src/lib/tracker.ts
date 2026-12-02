// The learner tracker's rules (MLE tool T3), taken from the formulas in
// "Sawa MLE V2 T3 Learner Tracker and Crosswalk.xlsx", Sheet 5. This file
// has no imports so the rules can be tested on their own
// (scripts/tracker-test.mjs).

export const LEVELS = ["ECD", "Grade 1", "Grade 2", "Primary"] as const;
export type Level = (typeof LEVELS)[number];

const LIT_EARLY = ["Beginner", "Letter", "Word", "Simple sentence"];
const LIT_FULL = [...LIT_EARLY, "Simple paragraph"];
const NUM_EARLY = ["Beginner", "1 Digit", "2 Digit", "Addition", "Subtraction"];
/** Primary has no Addition band and adds Division, so it is a different scale. */
const NUM_PRIMARY = ["Beginner", "1 Digit", "2 Digit", "Subtraction", "Division"];

/** Band scales by level (tools package section 4.3). */
export const BANDS: Record<Level, { lit: string[]; num: string[] }> = {
  ECD: { lit: LIT_EARLY, num: NUM_EARLY },
  "Grade 1": { lit: LIT_FULL, num: NUM_EARLY },
  "Grade 2": { lit: LIT_FULL, num: NUM_EARLY },
  Primary: { lit: LIT_FULL, num: NUM_PRIMARY },
};

/** Settings from the workbook's Sheet 2, both marked provisional there. */
export const LOW_ATTENDANCE = 0.5;
export const STUCK_AFTER = 2;

export const MENTOR_DECISIONS = [
  "Agree with recommendation",
  "Additional learning support",
  "Regroup",
  "Re-assess",
  "Refer to QA Lead",
  "Parent / guardian contact",
  "Attendance follow-up",
  "No action needed",
  "Other (see notes)",
];
export const FOLLOW_UP = ["Not started", "In progress", "Done"];

export type Subject = "lit" | "num";
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export type Result = Record<string, any>;

type Calc = { invalid: boolean; base: number | null; end: number | null; top: number };

function calc(r: Result, s: Subject): Calc {
  const scale = BANDS[r.level as Level]?.[s] ?? [];
  const at = (band: unknown) => (band ? scale.indexOf(String(band)) : null);
  const base = at(r[`${s}Base`]);
  const end = at(r[`${s}End`]);
  return { invalid: base === -1 || end === -1, base, end, top: scale.length - 1 };
}

/** 1 when there was no band gain this cycle and the learner is not at the ceiling; null when it cannot be judged. */
export function noGain(r: Result | undefined, s: Subject): 0 | 1 | null {
  if (!r) return null;
  const c = calc(r, s);
  if (c.invalid || c.base === null || c.end === null) return null;
  const atCeiling = c.base === c.top && c.end === c.top;
  return c.end - c.base <= 0 && !atCeiling ? 1 : 0;
}

/** Consecutive cycles without a gain, counting this one and up to two before it. */
export function cyclesWithoutGain(r: Result, prev: Result | undefined, prev2: Result | undefined, s: Subject) {
  const now = noGain(r, s);
  if (now === null) return null;
  if (now === 0) return 0;
  return 1 + (noGain(prev, s) === 1 ? 1 + (noGain(prev2, s) === 1 ? 1 : 0) : 0);
}

export function status(r: Result, prev: Result | undefined, prev2: Result | undefined, s: Subject) {
  const c = calc(r, s);
  if (c.invalid) return "Invalid band";
  if (c.base === null) return "Missing baseline";
  if (c.end === null) return "Missing endline";
  const move = c.end - c.base;
  if (move < 0) return "Regressed";
  if (c.base === c.top && c.end === c.top) return "At ceiling";
  if (move >= 1) return "Progressed";
  return (cyclesWithoutGain(r, prev, prev2, s) ?? 0) >= STUCK_AFTER ? "Persistently stuck" : "No movement";
}

export function attendance(r: Result) {
  const held = r.sessionsHeld;
  const attended = r.sessionsAttended;
  if (held == null || attended == null || held === "" || attended === "") {
    return { pct: null, flag: "Missing attendance" };
  }
  const h = Number(held);
  const a = Number(attended);
  if (!(h > 0) || a < 0 || a > h) return { pct: null, flag: "Invalid attendance" };
  const pct = a / h;
  return { pct, flag: pct < LOW_ATTENDANCE ? "Low attendance" : "OK" };
}

/** The workbook's recommended action for a status, word for word. */
export function recommendedAction(st: string, attendanceFlag: string) {
  const first =
    attendanceFlag === "Low attendance" && ["No movement", "Persistently stuck", "Regressed"].includes(st)
      ? "Low attendance: follow up attendance first. "
      : "";
  const rest =
    st === "Invalid band"
      ? "Data check: correct the band for this level"
      : st.startsWith("Missing")
        ? "Data check: record the assessment, or the reason it was missed"
        : st === "Regressed"
          ? "Verify the assessment first, then review learner support"
          : st === "Persistently stuck"
            ? "Additional learning support: mentor to review approach with teacher"
            : st === "No movement"
              ? "Keep in level group and monitor next cycle"
              : st === "Progressed"
                ? "Continue: regroup at the new level"
                : st === "At ceiling"
                  ? "Assess readiness for the next learning stage"
                  : "";
  return first + rest;
}

export type TrackerRow = {
  result: Result;
  lit: string;
  num: string;
  litAction: string;
  numAction: string;
  attendancePct: number | null;
  attendanceFlag: string;
  /** Problems in the data itself: missing or invalid bands or attendance. */
  dataIssues: string[];
  /** Regressed, persistently stuck or low attendance: someone should act. */
  actOn: boolean;
};

/**
 * One row per learner for the chosen cycle. [results] holds every cycle's
 * results for the school; [cycleOrder] lists cycle codes in the order they
 * run, so "the previous cycle" is the one just before in that list.
 */
export function trackerRows(results: Result[], cycleOrder: string[], cycleId: string): TrackerRow[] {
  const index = cycleOrder.indexOf(cycleId);
  const key = (cycle: string | undefined, student: string) => `${cycle}|${student}`;
  const byKey = new Map(results.map((r) => [key(r.cycleId, r.studentId), r]));
  return results
    .filter((r) => r.cycleId === cycleId)
    .map((r) => {
      const prev = index >= 1 ? byKey.get(key(cycleOrder[index - 1], r.studentId)) : undefined;
      const prev2 = index >= 2 ? byKey.get(key(cycleOrder[index - 2], r.studentId)) : undefined;
      const lit = status(r, prev, prev2, "lit");
      const num = status(r, prev, prev2, "num");
      const att = attendance(r);
      const dataIssues = [
        ...(lit === "Invalid band" || lit.startsWith("Missing") ? [`Literacy: ${lit.toLowerCase()}`] : []),
        ...(num === "Invalid band" || num.startsWith("Missing") ? [`Numeracy: ${num.toLowerCase()}`] : []),
        ...(att.flag === "Missing attendance" || att.flag === "Invalid attendance" ? [att.flag] : []),
      ];
      const serious = (st: string) => st === "Regressed" || st === "Persistently stuck";
      return {
        result: r,
        lit,
        num,
        litAction: recommendedAction(lit, att.flag),
        numAction: recommendedAction(num, att.flag),
        attendancePct: att.pct,
        attendanceFlag: att.flag,
        dataIssues,
        actOn: serious(lit) || serious(num) || att.flag === "Low attendance",
      };
    });
}

/** Headline figures for one subject (workbook Sheet 6, sections A and B). */
export function summary(rows: TrackerRow[], s: Subject) {
  const st = rows.map((r) => r[s]);
  const count = (name: string) => st.filter((x) => x === name).length;
  const both = st.filter((x) => !x.startsWith("Missing") && x !== "Invalid band").length;
  // Ceiling learners cannot progress, so they are left out of the rate.
  const canProgress = both - count("At ceiling");
  return {
    records: rows.length,
    assessedBoth: both,
    coverage: rows.length ? both / rows.length : null,
    progressed: count("Progressed"),
    progressedRate: canProgress > 0 ? count("Progressed") / canProgress : null,
    noMovement: count("No movement"),
    stuck: count("Persistently stuck"),
    regressed: count("Regressed"),
    atCeiling: count("At ceiling"),
  };
}
