// Exercises the admin server against the LOCAL Firebase emulators.
// It refuses to run unless both emulator addresses are set, so it can never
// touch the live project.
//
//   (emulators running; `next start -p 3100` started with the same two
//    emulator variables)
//   FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 node scripts/api-test.mjs
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";

if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  console.error("Refusing to run: the emulator variables are not set.");
  process.exit(1);
}
const BASE = process.env.BASE ?? "http://127.0.0.1:3100";
initializeApp({ projectId: "somasawa" });
const tag = randomBytes(3).toString("hex");
const pw = randomBytes(9).toString("base64url");

async function login(email, password) {
  const r = await fetch(
    `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=x`,
    { method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password, returnSecureToken: true }) },
  );
  const d = await r.json();
  return r.ok ? d.idToken : null;
}
async function call(token, action, body = {}) {
  const r = await fetch(`${BASE}/api/admin`, {
    method: "POST",
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify({ action, ...body }),
  });
  return { status: r.status, ...(await r.json()) };
}
let passed = 0;
const step = async (name, fn) => { await fn(); passed++; console.log("ok  ", name); };

const boss = await getAuth().createUser({ email: `boss${tag}@example.test`, password: pw });
await getAuth().setCustomUserClaims(boss.uid, { admin: true });
const plain = await getAuth().createUser({ email: `plain${tag}@example.test`, password: pw });
await getFirestore().collection("educators").doc(plain.uid).set({
  username: `plain${tag}`, firstName: "Plain", lastName: "Coord", role: "programCoordinator", schoolIds: [], active: true });
const admin = await login(boss.email, pw);
const coord = await login(plain.email, pw);

await step("no token is refused", async () => assert.equal((await call(null, "overview")).status, 401));
await step("a coordinator without the admin claim is refused", async () =>
  assert.equal((await call(coord, "overview")).status, 403));
await step("an admin gets the overview", async () => {
  const r = await call(admin, "overview");
  assert.equal(r.status, 200); assert.ok(r.overview.admins >= 1);
});

let schoolId, school2, teacherId, coordId;
await step("add schools; duplicate name refused", async () => {
  schoolId = (await call(admin, "saveSchool", { name: `Alpha ${tag}`, tscCode: "1" })).id;
  school2 = (await call(admin, "saveSchool", { name: `Beta ${tag}` })).id;
  assert.ok(schoolId && school2);
  assert.equal((await call(admin, "saveSchool", { name: `alpha ${tag}` })).status, 400);
});
await step("create a teacher: needs one school, a real password, a free username", async () => {
  const base = { firstName: "Tess", lastName: "T", username: `tess${tag}`, password: "temporary-1", role: "teacher" };
  assert.equal((await call(admin, "createPerson", { ...base, schoolIds: [] })).status, 400);
  assert.equal((await call(admin, "createPerson", { ...base, schoolIds: [schoolId], password: "short" })).status, 400);
  const r = await call(admin, "createPerson", { ...base, schoolIds: [schoolId] });
  assert.equal(r.status, 200); teacherId = r.id;
  assert.equal((await call(admin, "createPerson", { ...base, schoolIds: [schoolId] })).status, 400);
  const doc = (await getFirestore().collection("educators").doc(teacherId).get()).data();
  assert.equal(doc.mustChangePassword, true); assert.deepEqual(doc.schoolIds, [schoolId]);
  assert.ok(await login(`tess${tag}@somasawa.firebaseapp.com`, "temporary-1"));
});
await step("create a coordinator who is also an admin", async () => {
  const r = await call(admin, "createPerson", { firstName: "Cora", lastName: "C", username: `cora${tag}`,
    password: "temporary-2", role: "programCoordinator", admin: true, schoolIds: [schoolId] });
  assert.equal(r.status, 200); coordId = r.id;
  assert.equal((await getAuth().getUser(coordId)).customClaims.admin, true);
  assert.deepEqual((await getFirestore().collection("educators").doc(coordId).get()).data().schoolIds, []);
});
await step("create an admin with no position", async () => {
  const r = await call(admin, "createPerson", { firstName: "Only", lastName: "Admin", username: `only${tag}`,
    password: "temporary-3", role: "none", admin: true });
  assert.equal(r.status, 200);
  assert.equal((await getFirestore().collection("educators").doc(r.id).get()).exists, false);
  assert.equal((await call(admin, "createPerson", { firstName: "No", lastName: "Body", username: `nobody${tag}`,
    password: "temporary-3", role: "none", admin: false })).status, 400);
});
await step("promote the teacher to coordinator, then back to mentor of two schools", async () => {
  const base = { id: teacherId, firstName: "Tess", lastName: "T" };
  assert.equal((await call(admin, "updatePerson", { ...base, role: "programCoordinator", schoolIds: [schoolId] })).status, 200);
  let doc = (await getFirestore().collection("educators").doc(teacherId).get()).data();
  assert.equal(doc.role, "programCoordinator"); assert.deepEqual(doc.schoolIds, []);
  assert.equal((await call(admin, "updatePerson", { ...base, role: "mentor", schoolIds: [] })).status, 400);
  assert.equal((await call(admin, "updatePerson", { ...base, role: "mentor", schoolIds: [schoolId, school2] })).status, 200);
  doc = (await getFirestore().collection("educators").doc(teacherId).get()).data();
  assert.equal(doc.role, "mentor"); assert.equal(doc.schoolIds.length, 2);
});
await step("admin access is given and removed separately from position", async () => {
  assert.equal((await call(admin, "setAdmin", { id: teacherId, admin: true })).status, 200);
  assert.equal((await getAuth().getUser(teacherId)).customClaims.admin, true);
  assert.equal((await call(admin, "setAdmin", { id: teacherId, admin: false })).status, 200);
  assert.notEqual((await getAuth().getUser(teacherId)).customClaims?.admin, true);
  assert.equal((await getFirestore().collection("educators").doc(teacherId).get()).data().role, "mentor");
});
await step("an admin cannot remove their own admin access or inactivate themselves", async () => {
  assert.equal((await call(admin, "setAdmin", { id: boss.uid, admin: false })).status, 400);
  assert.equal((await call(admin, "setActive", { id: boss.uid, active: false })).status, 400);
});
await step("reset password: old one stops working, new one works, must change", async () => {
  assert.equal((await call(admin, "resetPassword", { id: teacherId, password: "brand-new-9" })).status, 200);
  assert.equal(await login(`tess${tag}@somasawa.firebaseapp.com`, "temporary-1"), null);
  assert.ok(await login(`tess${tag}@somasawa.firebaseapp.com`, "brand-new-9"));
  assert.equal((await getFirestore().collection("educators").doc(teacherId).get()).data().mustChangePassword, true);
});
await step("inactivate blocks sign-in; activate restores it", async () => {
  assert.equal((await call(admin, "setActive", { id: teacherId, active: false })).status, 200);
  assert.equal(await login(`tess${tag}@somasawa.firebaseapp.com`, "brand-new-9"), null);
  assert.equal((await getFirestore().collection("educators").doc(teacherId).get()).data().active, false);
  assert.equal((await call(admin, "setActive", { id: teacherId, active: true })).status, 200);
  assert.ok(await login(`tess${tag}@somasawa.firebaseapp.com`, "brand-new-9"));
});
await step("the directory lists positions, admins and admin-only logins", async () => {
  const r = await call(admin, "directory");
  const by = Object.fromEntries(r.people.map((p) => [p.username, p]));
  assert.equal(by[`cora${tag}`].admin, true); assert.equal(by[`cora${tag}`].role, "programCoordinator");
  assert.equal(by[`tess${tag}`].admin, false);
  assert.ok(r.people.some((p) => p.role === "none" && p.admin && p.login.startsWith(`only${tag}`)));
});
await step("import: good rows are saved, bad rows are reported by line", async () => {
  const s = await call(admin, "import", { kind: "schools", rows: [{ name: `Gamma ${tag}` }, { name: "" }, { name: `Alpha ${tag}` }] });
  assert.deepEqual(s.results.map((x) => x.ok), [true, false, false]);
  const e = await call(admin, "import", { kind: "educators", rows: [
    { firstName: "Imp", lastName: "One", username: `imp1${tag}`, password: "temporary-4", role: "Lead teacher", schools: `Alpha ${tag}` },
    { firstName: "Imp", lastName: "Two", username: `imp2${tag}`, password: "temporary-4", role: "Mentor", schools: `Alpha ${tag}; Beta ${tag}` },
    { firstName: "Imp", lastName: "Bad", username: `imp3${tag}`, password: "temporary-4", role: "Teacher", schools: "Nowhere" },
    { firstName: "Imp", lastName: "Bad", username: `imp4${tag}`, password: "temporary-4", role: "Wizard", schools: `Alpha ${tag}` },
  ] });
  assert.deepEqual(e.results.map((x) => x.ok), [true, true, false, false]);
  assert.equal(e.results[2].row, 4);
  // Learners cannot be imported into a school that has no code yet.
  const noCode = await call(admin, "import", { kind: "students", rows: [{ school: `Alpha ${tag}`, firstName: "Jane", lastName: "Doe", sex: "F" }] });
  assert.deepEqual(noCode.results.map((x) => x.ok), [false]);
});
const n = Number.parseInt(tag.slice(0, 2), 16) % 90 + 1, n2 = Number.parseInt(tag.slice(2, 4), 16) % 90 + 1;
const code = `${String(n).padStart(2, "0")}${String(n2).padStart(2, "0")}07-03`;
let jane;
await step("a school code needs all four numbers and must be unique", async () => {
  const base = { id: schoolId, name: `Alpha ${tag}` };
  assert.equal((await call(admin, "saveSchool", { ...base, countyNo: n, subCountyNo: n2 })).status, 400);
  assert.equal((await call(admin, "saveSchool", { ...base, countyNo: n, subCountyNo: n2, zoneNo: 7, schoolNo: 3 })).status, 200);
  assert.equal((await getFirestore().collection("schools").doc(schoolId).get()).data().code, code);
  assert.equal((await call(admin, "saveSchool", { id: school2, name: `Beta ${tag}`, countyNo: n, subCountyNo: n2, zoneNo: 7, schoolNo: 3 })).status, 400);
  assert.equal((await call(admin, "saveSchool", { id: school2, name: `Beta ${tag}`, countyNo: n, subCountyNo: n2, zoneNo: 7, schoolNo: 4 })).status, 200);
});
await step("registering issues IDs in order; a likely duplicate is warned about first", async () => {
  const base = { schoolId, firstName: "Jane", middleName: "A", lastName: "Doe", sex: "F", yearFirstEnrolled: "2026" };
  const a = await call(admin, "registerLearner", base);
  assert.equal(a.learnerId, `SS-${code}-0001`); jane = a.id;
  const dup = await call(admin, "registerLearner", base);
  assert.ok(dup.duplicate && !dup.learnerId);
  const again = await call(admin, "registerLearner", { ...base, confirmDuplicate: true });
  assert.equal(again.learnerId, `SS-${code}-0002`);
  assert.equal((await call(admin, "registerLearner", { ...base, firstName: "No", sex: "x" })).status, 400);
});
await step("ten people registering at the same moment get ten different IDs", async () => {
  const all = await Promise.all([...Array(10)].map((_, i) =>
    call(admin, "registerLearner", { schoolId, firstName: `Rush${i}`, lastName: "Hour", sex: i % 2 ? "M" : "F" })));
  const ids = all.map((r) => r.learnerId);
  assert.ok(ids.every(Boolean), JSON.stringify(all.map((r) => r.error)));
  assert.equal(new Set(ids).size, 10);
  assert.deepEqual([...ids].sort(), [...Array(10)].map((_, i) => `SS-${code}-${String(i + 3).padStart(4, "0")}`));
});
await step("a learner added in the app gets an ID here, once", async () => {
  const ref = getFirestore().collection("students").doc();
  await ref.set({ id: ref.id, schoolId, firstName: "App", lastName: "Added", gender: "Male", active: true });
  const r = await call(admin, "allocateLearnerId", { id: ref.id });
  assert.equal(r.learnerId, `SS-${code}-0013`);
  assert.equal((await call(admin, "allocateLearnerId", { id: ref.id })).status, 400);
});
await step("a transfer keeps the ID; the code is locked once IDs exist", async () => {
  assert.equal((await call(admin, "updateLearner", { id: jane, firstName: "Jane", lastName: "Doe", sex: "F", status: "Active", schoolId: school2 })).status, 200);
  const d = (await getFirestore().collection("students").doc(jane).get()).data();
  assert.equal(d.learnerId, `SS-${code}-0001`); assert.equal(d.schoolId, school2); assert.equal(d.enrolmentSchoolId, schoolId);
  assert.equal((await call(admin, "saveSchool", { id: schoolId, name: `Alpha ${tag}`, countyNo: n, subCountyNo: n2, zoneNo: 8, schoolNo: 3 })).status, 400);
  assert.equal((await call(admin, "updateLearner", { id: jane, firstName: "Jane", lastName: "Doe", sex: "F", status: "Left programme", schoolId: school2 })).status, 200);
  assert.equal((await getFirestore().collection("students").doc(jane).get()).data().active, false);
});
await step("importing learners registers them; duplicates and bad rows are reported", async () => {
  const r = await call(admin, "import", { kind: "students", rows: [
    { school: `Alpha ${tag}`, firstName: "Imp", middleName: "", lastName: "Orted", sex: "M", yearFirstEnrolled: "2025" },
    { school: `Alpha ${tag}`, firstName: "Imp", lastName: "Orted", sex: "M" },
    { school: `Alpha ${tag}`, firstName: "Bad", lastName: "Sex", sex: "" },
    { school: "Nowhere", firstName: "A", lastName: "B", sex: "F" } ] });
  assert.deepEqual(r.results.map((x) => x.ok), [true, false, false, false]);
  assert.ok(r.results[0].message.includes(`SS-${code}-0014`));
  const list = await call(admin, "learners", { schoolId });
  assert.ok(list.learners.every((l) => l.learnerId) && list.learners.length >= 13);
});
await step("every admin action is in the activity log, without passwords", async () => {
  const r = await call(admin, "activity");
  assert.equal(r.status, 200);
  const mine = r.entries.filter((e) => e.by === boss.uid);
  const did = (action, collection) => mine.some((e) => e.action === action && e.collection === collection);
  for (const [a, c] of [["create", "educators"], ["update", "educators"], ["makeAdmin", "educators"], ["removeAdmin", "educators"],
    ["resetPassword", "educators"], ["inactivate", "educators"], ["activate", "educators"], ["create", "schools"], ["register", "students"], ["allocateId", "students"]]) {
    assert.ok(did(a, c), `${a} ${c} is logged`);
  }
  assert.ok(mine.every((e) => e.at && e.platform === "admin"));
  assert.ok(!JSON.stringify(r.entries).includes("temporary-") && !JSON.stringify(r.entries).includes("brand-new-9"));
  const filtered = await call(admin, "activity", { collection: "schools" });
  assert.ok(filtered.entries.length && filtered.entries.every((e) => e.collection === "schools"));
  assert.equal((await call(coord, "activity")).status, 403);
});
await step("records carry who created and last changed them", async () => {
  const doc = (await getFirestore().collection("educators").doc(teacherId).get()).data();
  assert.equal(doc.audit.createdBy, boss.uid); assert.equal(doc.audit.updatedBy, boss.uid);
  assert.ok(doc.audit.createdAt.toMillis() <= doc.audit.updatedAt.toMillis());
  const school = (await getFirestore().collection("schools").doc(schoolId).get()).data();
  assert.equal(school.audit.createdBy, boss.uid);
});
await step("a website sign-in is recorded for the person who signed in", async () => {
  const r = await fetch(`${BASE}/api/session`, { method: "POST", headers: { Authorization: `Bearer ${coord}` } });
  assert.equal(r.status, 200);
  assert.equal((await fetch(`${BASE}/api/session`, { method: "POST" })).status, 401);
  const list = await call(admin, "signIns");
  assert.ok(list.signIns.some((s) => s.uid === plain.uid && s.platform === "web" && s.at));
  const people = (await call(admin, "directory")).people;
  assert.ok(people.find((p) => p.id === plain.uid).lastSignIn);
});
const mel = (token, body = {}) => fetch(`${BASE}/api/mel`, { method: "POST", headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify(body) }).then(async (r) => ({ status: r.status, ...(await r.json()) }));
await step("M&E access is separate: given by an admin, read-only, and refused without it", async () => {
  assert.equal((await mel(null)).status, 401);
  assert.equal((await mel(coord)).status, 403, "a coordinator without M&E access");
  assert.equal((await call(coord, "setMel", { id: plain.uid, mel: true })).status, 403, "cannot give it to themselves");
  assert.equal((await call(admin, "setMel", { id: plain.uid, mel: true })).status, 200);
  const withMel = await login(plain.email, pw);
  assert.equal((await mel(withMel)).status, 200);
  assert.equal((await call(withMel, "overview")).status, 403, "M&E access is not admin access");
  assert.equal((await call(admin, "setMel", { id: plain.uid, mel: false })).status, 200);
  assert.equal((await mel(await login(plain.email, pw))).status, 403);
  assert.equal((await mel(admin)).status, 200, "admins see it too");
});
await step("the dashboard adds up learners, movement, attention and observations per school", async () => {
  const db = getFirestore();
  const c1 = "2031-C1", c2 = "2031-C2";
  await db.collection("cycles").doc(c1).set({ id: c1, startDate: "2031-01-06", endDate: "2031-02-28" });
  await db.collection("cycles").doc(c2).set({ id: c2, startDate: "2031-03-03", endDate: "2031-04-25" });
  const kids = (await db.collection("students").where("enrolmentSchoolId", "==", schoolId).get()).docs.map((d) => d.data()).filter((d) => d.schoolId === schoolId).slice(0, 4);
  const put = (c, k, o) => db.collection("cycleResults").doc(`${c}_${k.id}`).set({ id: `${c}_${k.id}`, cycleId: c, schoolId, studentId: k.id, learnerId: k.learnerId, level: "Grade 1", ...o });
  await put(c1, kids[0], { litBase: "Word", litEnd: "Word", numBase: "1 Digit", numEnd: "2 Digit" });
  await put(c2, kids[0], { litBase: "Word", litEnd: "Word", numBase: "2 Digit", numEnd: "Addition", sessionsHeld: 20, sessionsAttended: 18 });
  await put(c2, kids[1], { litBase: "Letter", litEnd: "Word", numBase: "Addition", numEnd: "2 Digit", sessionsHeld: 20, sessionsAttended: 17 });
  await put(c2, kids[2], { litBase: "Letter", litEnd: "Letter", numBase: "Beginner", numEnd: "Beginner", sessionsHeld: 20, sessionsAttended: 5 });
  await put(c2, kids[3], { litBase: "Letter", numBase: "Beginner" });
  const scores = (v) => Object.fromEntries([...Array(14)].map((_, i) => [`TP${i + 1}`, v]));
  await db.collection("observations").doc(`o1${tag}`).set({ schoolId, teacherId: teacherId, teacherName: "Tess T", observerName: "Boss", date: "2031-03-10T00:00:00.000", sessionType: "CT-LIT", scores: scores("3") });
  await db.collection("observations").doc(`o2${tag}`).set({ schoolId, teacherId: teacherId, date: "2031-03-20T00:00:00.000", sessionType: "CT-LIT", scores: scores("2") });
  await db.collection("observations").doc(`o3${tag}`).set({ schoolId, teacherId: "someone", date: "2031-03-21T00:00:00.000", sessionType: "CT-LIT", scores: { TP1: "3" } });
  await db.collection("observations").doc(`o4${tag}`).set({ schoolId, teacherId: teacherId, date: "2030-11-01T00:00:00.000", sessionType: "CT-LIT", scores: scores("3") });
  const d = await mel(admin, { cycle: c2 });
  assert.equal(d.cycle, c2);
  const s = d.schools.find((x) => x.id === schoolId);
  assert.equal(s.records, 4);
  assert.equal(s.lit.assessedBoth, 3); assert.equal(s.lit.progressed, 1); assert.equal(s.lit.stuck, 1); assert.equal(s.lit.noMovement, 1);
  assert.equal(s.num.progressed, 1); assert.equal(s.num.regressed, 1); assert.equal(s.num.noMovement, 1);
  assert.equal(s.lowAttendance, 1); assert.equal(s.needAction, 3); assert.equal(s.dataIssues, 1);
  assert.equal(s.observations, 3, "the one outside the cycle is left out");
  assert.deepEqual([s.meets, s.notYet, s.insufficient], [1, 1, 1]);
  assert.equal(s.teachersObserved, 2);
  assert.equal(d.schools[0].id, schoolId, "the school needing most action is listed first");
  assert.ok(d.total.needAction >= 3 && d.total.learners >= s.learners);
  assert.equal(d.learners.filter((l) => l.school === s.name).length, 4);
  assert.ok(d.learners.find((l) => l.litStatus === "Persistently stuck").litAction.startsWith("Additional learning support"));
  assert.equal(d.observations.filter((o) => o.school === s.name).length, 3);
  assert.equal(d.observations.find((o) => o.outcome === "Meets standard").percent, "100.0%");
});
console.log(`\n${passed} checks passed`);
