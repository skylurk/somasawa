// Checks the tracker rules against worked cases. Needs Node 24 (it reads
// the TypeScript file directly):  node scripts/tracker-test.mjs
import assert from "node:assert/strict";
import { status, cyclesWithoutGain, attendance, recommendedAction, trackerRows, summary } from "../src/lib/tracker.ts";

const r = (o) => ({ level: "Grade 1", ...o });
let n = 0;
const check = (name, fn) => { fn(); n++; console.log("ok  ", name); };

check("status follows the workbook's order of tests", () => {
  assert.equal(status(r({ litBase: "Letter", litEnd: "Word" }), undefined, undefined, "lit"), "Progressed");
  assert.equal(status(r({ litBase: "Word", litEnd: "Letter" }), undefined, undefined, "lit"), "Regressed");
  assert.equal(status(r({ litBase: "Word", litEnd: "Word" }), undefined, undefined, "lit"), "No movement");
  assert.equal(status(r({ litBase: "Simple paragraph", litEnd: "Simple paragraph" }), undefined, undefined, "lit"), "At ceiling");
  assert.equal(status(r({ litEnd: "Word" }), undefined, undefined, "lit"), "Missing baseline");
  assert.equal(status(r({ litBase: "Word" }), undefined, undefined, "lit"), "Missing endline");
  assert.equal(status(r({ litBase: "Division", litEnd: "Word" }), undefined, undefined, "lit"), "Invalid band");
});
check("each level uses its own scale", () => {
  // Simple sentence is the top of the ECD scale but not of Grade 1's.
  assert.equal(status({ level: "ECD", litBase: "Simple sentence", litEnd: "Simple sentence" }, undefined, undefined, "lit"), "At ceiling");
  assert.equal(status({ level: "Grade 1", litBase: "Simple sentence", litEnd: "Simple sentence" }, undefined, undefined, "lit"), "No movement");
  // Primary numeracy: Subtraction to Division is one band up; Addition is not on that scale.
  assert.equal(status({ level: "Primary", numBase: "Subtraction", numEnd: "Division" }, undefined, undefined, "num"), "Progressed");
  assert.equal(status({ level: "Primary", numBase: "Addition", numEnd: "Division" }, undefined, undefined, "num"), "Invalid band");
});
check("persistently stuck needs two consecutive cycles without a gain", () => {
  const same = r({ litBase: "Word", litEnd: "Word" });
  assert.equal(cyclesWithoutGain(same, undefined, undefined, "lit"), 1);
  assert.equal(status(same, undefined, undefined, "lit"), "No movement");
  assert.equal(cyclesWithoutGain(same, same, undefined, "lit"), 2);
  assert.equal(status(same, same, undefined, "lit"), "Persistently stuck");
  assert.equal(cyclesWithoutGain(same, same, same, "lit"), 3);
  // A gain in the previous cycle breaks the run.
  assert.equal(status(same, r({ litBase: "Letter", litEnd: "Word" }), same, "lit"), "No movement");
  // A regression counts as no gain for the following cycle, but shows as Regressed itself.
  const fell = r({ litBase: "Word", litEnd: "Letter" });
  assert.equal(status(fell, same, undefined, "lit"), "Regressed");
  assert.equal(status(same, fell, undefined, "lit"), "Persistently stuck");
  // Sitting at the ceiling is never "stuck".
  const top = r({ litBase: "Simple paragraph", litEnd: "Simple paragraph" });
  assert.equal(status(top, top, top, "lit"), "At ceiling");
  assert.equal(cyclesWithoutGain(top, top, top, "lit"), 0);
});
check("attendance flags", () => {
  assert.equal(attendance({}).flag, "Missing attendance");
  assert.equal(attendance({ sessionsHeld: 20, sessionsAttended: 25 }).flag, "Invalid attendance");
  assert.equal(attendance({ sessionsHeld: 20, sessionsAttended: 9 }).flag, "Low attendance");
  assert.equal(attendance({ sessionsHeld: 20, sessionsAttended: 10 }).flag, "OK");
  assert.equal(attendance({ sessionsHeld: 20, sessionsAttended: 0 }).flag, "Low attendance");
});
check("recommended actions use the workbook's wording", () => {
  assert.equal(recommendedAction("Persistently stuck", "Low attendance"),
    "Low attendance: follow up attendance first. Additional learning support: mentor to review approach with teacher");
  assert.equal(recommendedAction("Progressed", "Low attendance"), "Continue: regroup at the new level");
  assert.equal(recommendedAction("Missing endline", "OK"), "Data check: record the assessment, or the reason it was missed");
});
check("rows use the cycle just before, per learner; summary excludes ceiling learners from the rate", () => {
  const order = ["2027-C1", "2027-C2"];
  const results = [
    { cycleId: "2027-C1", studentId: "a", level: "Grade 1", litBase: "Word", litEnd: "Word", numBase: "1 Digit", numEnd: "2 Digit" },
    { cycleId: "2027-C2", studentId: "a", level: "Grade 1", litBase: "Word", litEnd: "Word", numBase: "2 Digit", numEnd: "Addition", sessionsHeld: 16, sessionsAttended: 15 },
    { cycleId: "2027-C2", studentId: "b", level: "Grade 1", litBase: "Letter", litEnd: "Word", numBase: "Subtraction", numEnd: "Subtraction", sessionsHeld: 16, sessionsAttended: 4 },
    { cycleId: "2027-C2", studentId: "c", level: "Grade 1", litBase: "Letter", numBase: "Beginner" },
  ];
  const rows = trackerRows(results, order, "2027-C2");
  const by = Object.fromEntries(rows.map((x) => [x.result.studentId, x]));
  assert.equal(by.a.lit, "Persistently stuck"); assert.equal(by.a.num, "Progressed"); assert.equal(by.a.actOn, true);
  assert.equal(by.b.lit, "Progressed"); assert.equal(by.b.num, "At ceiling");
  assert.equal(by.b.attendanceFlag, "Low attendance"); assert.equal(by.b.actOn, true);
  assert.equal(by.c.lit, "Missing endline"); assert.equal(by.c.actOn, false); assert.equal(by.c.dataIssues.length, 3);
  const lit = summary(rows, "lit");
  assert.equal(lit.assessedBoth, 2); assert.equal(lit.progressed, 1); assert.equal(lit.progressedRate, 0.5);
  const num = summary(rows, "num");
  assert.equal(num.atCeiling, 1); assert.equal(num.progressedRate, 1, "1 progressed of 1 who could");
  // In the first cycle there is no earlier one to look at.
  assert.equal(trackerRows(results, order, "2027-C1")[0].lit, "No movement");
});
console.log(`\n${n} checks passed`);
