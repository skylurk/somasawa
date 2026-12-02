// The admin server. Every request must carry the sign-in token of someone
// with the `admin` claim; the claim is checked here, on the server, on every
// call. The pages hiding a button is a convenience, never the protection.
import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { adminAuth, adminDb } from "@/lib/server";
import {
  ROLES,
  LEARNER_STATUSES,
  isAcceptablePassword,
  isCycleCode,
  learnerIdFor,
  loginEmailFor,
  schoolCode,
  schoolAssignmentError,
  type Learner,
  type Overview,
  type Person,
  type RoleOrNone,
  type School,
} from "@/lib/shared";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

class Refused extends Error {
  constructor(
    message: string,
    public status = 400,
  ) {
    super(message);
  }
}

type Body = Record<string, unknown>;
const str = (v: unknown) => (typeof v === "string" ? v.trim() : "");
const orNull = (v: unknown) => str(v) || null;
const list = (v: unknown) =>
  Array.isArray(v) ? v.map((x) => String(x)).filter(Boolean) : [];
const asRole = (v: unknown): RoleOrNone => {
  const id = str(v);
  if (id === "none" || ROLES.some((r) => r.id === id)) return id as RoleOrNone;
  throw new Refused("Choose a position.");
};

// ---- who did what, and when ------------------------------------------------
// Mirrors new_app/lib/data/audit.dart: an `audit` field on each record and an
// entry in `activityLog` for every change. Times are the server's.

const created = (by: string) => ({
  audit: {
    createdAt: FieldValue.serverTimestamp(),
    createdBy: by,
    updatedAt: FieldValue.serverTimestamp(),
    updatedBy: by,
  },
});
const touched = (by: string) => ({
  "audit.updatedAt": FieldValue.serverTimestamp(),
  "audit.updatedBy": by,
});

async function record(
  by: string,
  action: string,
  collection: string,
  docId: string,
  data?: Body,
) {
  await adminDb()
    .collection("activityLog")
    .add({
      at: FieldValue.serverTimestamp(),
      by,
      platform: "admin",
      action,
      collection,
      docId,
      ...(data ? { data } : {}),
    });
}

const iso = (v: unknown) =>
  v instanceof Timestamp ? v.toDate().toISOString() : null;

async function requireAdmin(request: Request) {
  const header = request.headers.get("authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!token) throw new Refused("Sign in first.", 401);
  try {
    // `true` also rejects tokens revoked by a password reset or deactivation.
    const decoded = await adminAuth().verifyIdToken(token, true);
    if (decoded.admin !== true) {
      throw new Refused("You do not have admin access.", 403);
    }
    return decoded.uid;
  } catch (e) {
    if (e instanceof Refused) throw e;
    throw new Refused("Your sign-in has expired. Sign in again.", 401);
  }
}

async function allSchools(): Promise<School[]> {
  const snap = await adminDb().collection("schools").get();
  return snap.docs
    .map((d) => ({ active: true, name: "", ...d.data(), id: d.id }) as School)
    .sort((a, b) => a.name.localeCompare(b.name));
}

async function allPeople(): Promise<Person[]> {
  const [profiles, users] = await Promise.all([
    adminDb().collection("educators").get(),
    adminAuth().listUsers(1000),
  ]);
  const byUid = new Map(users.users.map((u) => [u.uid, u]));
  const people: Person[] = profiles.docs.map((d) => {
    const p = d.data();
    const u = byUid.get(d.id);
    byUid.delete(d.id);
    return {
      id: d.id,
      login: u?.email ?? "(no login)",
      username: p.username ?? "",
      firstName: p.firstName ?? "",
      lastName: p.lastName ?? "",
      role: p.role ?? "teacher",
      schoolIds: p.schoolIds ?? [],
      email: p.email ?? null,
      phone: p.phone ?? null,
      active: p.active !== false,
      admin: u?.customClaims?.admin === true,
      mel: u?.customClaims?.mel === true,
      mustChangePassword: p.mustChangePassword === true,
      createdAt: u?.metadata.creationTime ?? null,
      lastSignIn: u?.metadata.lastSignInTime ?? null,
      lastActive: u?.metadata.lastRefreshTime ?? null,
    };
  });
  // Logins with admin access but no educator profile.
  for (const u of byUid.values()) {
    if (u.customClaims?.admin !== true && u.customClaims?.mel !== true) continue;
    people.push({
      id: u.uid,
      login: u.email ?? "",
      username: u.email ?? "",
      firstName: u.displayName ?? u.email ?? "Admin",
      lastName: "",
      role: "none",
      schoolIds: [],
      email: u.email ?? null,
      phone: null,
      active: !u.disabled,
      admin: u.customClaims?.admin === true,
      mel: u.customClaims?.mel === true,
      mustChangePassword: false,
      createdAt: u.metadata.creationTime ?? null,
      lastSignIn: u.metadata.lastSignInTime ?? null,
      lastActive: u.metadata.lastRefreshTime ?? null,
    });
  }
  return people.sort((a, b) =>
    `${a.firstName} ${a.lastName}`.localeCompare(`${b.firstName} ${b.lastName}`),
  );
}

async function checkSchools(role: RoleOrNone, schoolIds: string[]) {
  const problem = schoolAssignmentError(role, schoolIds);
  if (problem) throw new Refused(problem);
  if (!schoolIds.length) return;
  const known = new Set((await allSchools()).map((s) => s.id));
  if (schoolIds.some((id) => !known.has(id))) {
    throw new Refused("One of the chosen schools does not exist.");
  }
}

async function createPerson(b: Body, me: string) {
  const username = str(b.username).toLowerCase();
  const firstName = str(b.firstName);
  const lastName = str(b.lastName);
  const password = typeof b.password === "string" ? b.password : "";
  const role = asRole(b.role);
  const admin = b.admin === true;
  const schoolIds =
    role === "programCoordinator" || role === "none" ? [] : list(b.schoolIds);

  if (!firstName || !lastName) throw new Refused("Enter first and last name.");
  if (!/^[a-z0-9._@+-]+$/.test(username)) {
    throw new Refused("Use lower-case letters and numbers for the username.");
  }
  if (!isAcceptablePassword(password)) {
    throw new Refused("Use a password of at least 8 characters.");
  }
  if (role === "none" && !admin) {
    throw new Refused("Give the person a position, admin access, or both.");
  }
  await checkSchools(role, schoolIds);

  const taken = await adminDb()
    .collection("educators")
    .where("username", "==", username)
    .limit(1)
    .get();
  if (!taken.empty) throw new Refused(`The username "${username}" is taken.`);

  let uid: string;
  try {
    const user = await adminAuth().createUser({
      email: loginEmailFor(username),
      password,
      displayName: `${firstName} ${lastName}`,
    });
    uid = user.uid;
  } catch (e) {
    const code = (e as { code?: string }).code ?? "";
    if (code === "auth/email-already-exists") {
      throw new Refused(`The username "${username}" is taken.`);
    }
    throw e;
  }
  if (admin) await adminAuth().setCustomUserClaims(uid, { admin: true });
  if (role !== "none") {
    await adminDb()
      .collection("educators")
      .doc(uid)
      .set({
        id: uid,
        username,
        firstName,
        lastName,
        role,
        schoolIds,
        email: orNull(b.email),
        phone: orNull(b.phone),
        tscCode: null,
        active: true,
        mustChangePassword: true,
        ...created(me),
      });
  }
  await record(me, "create", "educators", uid, {
    username,
    firstName,
    lastName,
    role,
    schoolIds,
    admin,
  });
  return uid;
}

async function updatePerson(b: Body, me: string) {
  const id = str(b.id);
  const role = asRole(b.role);
  const firstName = str(b.firstName);
  const lastName = str(b.lastName);
  if (!id) throw new Refused("Missing account.");
  if (!firstName || !lastName) throw new Refused("Enter first and last name.");
  const ref = adminDb().collection("educators").doc(id);
  const existing = await ref.get();

  if (role === "none") {
    // Removing the position leaves an admin-only login; without admin access
    // there would be nothing left, so inactivate instead.
    const user = await adminAuth().getUser(id);
    if (user.customClaims?.admin !== true) {
      throw new Refused(
        "Someone with no position needs admin access. Inactivate the account instead.",
      );
    }
    if (existing.exists) await ref.update({ active: false, ...touched(me) });
    await record(me, "update", "educators", id, { role: "none", active: false });
    return;
  }
  const schoolIds = role === "programCoordinator" ? [] : list(b.schoolIds);
  await checkSchools(role, schoolIds);
  const fields = {
    firstName,
    lastName,
    role,
    schoolIds,
    email: orNull(b.email),
    phone: orNull(b.phone),
  };
  if (existing.exists) {
    await ref.update({ ...fields, ...touched(me) });
  } else {
    // An admin-only login is being given a position for the first time.
    const user = await adminAuth().getUser(id);
    await ref.set({
      ...fields,
      id,
      username: user.email ?? id,
      tscCode: null,
      active: true,
      mustChangePassword: false,
      ...created(me),
    });
  }
  await adminAuth().updateUser(id, { displayName: `${firstName} ${lastName}` });
  await record(me, "update", "educators", id, fields);
}

// ---- the learner register (MLE tool T3) --------------------------------------
// A learner is registered once and keeps one ID for good: SS-<code of the
// school they first enrolled at>-<serial>. IDs are only ever issued here, on
// the server, one at a time inside a transaction, so two people registering
// at once (or a phone working offline) can never produce the same ID.

const sexOf = (v: unknown): "F" | "M" | null => {
  const t = str(v).toLowerCase();
  if (["f", "female", "girl"].includes(t)) return "F";
  if (["m", "male", "boy"].includes(t)) return "M";
  return null;
};
const genderOf = (sex: "F" | "M" | null) =>
  sex === "F" ? "Female" : sex === "M" ? "Male" : null;

function toLearner(id: string, d: FirebaseFirestore.DocumentData): Learner {
  return {
    id,
    learnerId: d.learnerId ?? null,
    serial: d.serial ?? null,
    enrolmentSchoolId: d.enrolmentSchoolId ?? null,
    schoolId: d.schoolId ?? "",
    firstName: d.firstName ?? "",
    middleName: d.middleName ?? "",
    lastName: d.lastName ?? "",
    sex: d.sex ?? sexOf(d.gender),
    yearFirstEnrolled: d.yearFirstEnrolled ?? null,
    status: d.status ?? (d.active === false ? "Left programme" : "Active"),
    notes: d.notes ?? "",
  };
}

/** Issues the next ID for a school and writes it to the learner, atomically. */
async function issueLearnerId(
  schoolId: string,
  learnerRef: FirebaseFirestore.DocumentReference,
  fields: Body,
  me: string,
  isNew: boolean,
) {
  const schoolRef = adminDb().collection("schools").doc(schoolId);
  return adminDb().runTransaction(async (tx) => {
    const school = (await tx.get(schoolRef)).data();
    if (!school) throw new Refused("That school does not exist.");
    const code = schoolCode(school);
    if (!code) {
      throw new Refused(
        `${school.name} has no school code yet. Add its county, sub-county, zone and school numbers under Schools first.`,
      );
    }
    const serial = Number(school.nextLearnerSerial ?? 1);
    if (serial > 9999) throw new Refused(`${school.name} has used all 9999 learner serials.`);
    const learnerId = learnerIdFor(code, serial);
    tx.update(schoolRef, { nextLearnerSerial: serial + 1, ...touched(me) });
    const data = { ...fields, learnerId, serial, enrolmentSchoolId: schoolId };
    if (isNew) tx.set(learnerRef, { ...data, id: learnerRef.id, ...created(me) });
    else tx.update(learnerRef, { ...data, ...touched(me) });
    return learnerId;
  });
}

async function registerLearner(b: Body, me: string) {
  const schoolId = str(b.schoolId);
  const firstName = str(b.firstName);
  const middleName = str(b.middleName);
  const lastName = str(b.lastName);
  const sex = sexOf(b.sex);
  const year = str(b.yearFirstEnrolled) ? Number(str(b.yearFirstEnrolled)) : null;
  if (!schoolId) throw new Refused("Choose the enrolment school.");
  if (!firstName || !lastName) throw new Refused("Enter the first and family name.");
  if (!sex) throw new Refused("Sex must be F or M.");
  if (year !== null && (!Number.isInteger(year) || year < 2000 || year > 2100)) {
    throw new Refused("Write the year first enrolled as four digits, such as 2026.");
  }
  if (b.confirmDuplicate !== true) {
    // Matching is by ID, never by name; this only warns about a likely
    // second registration of the same child.
    const same = await adminDb()
      .collection("students")
      .where("schoolId", "==", schoolId)
      .where("firstName", "==", firstName)
      .where("lastName", "==", lastName)
      .limit(1)
      .get();
    if (!same.empty) {
      const d = same.docs[0].data();
      return { duplicate: `${firstName} ${lastName} is already registered at this school${d.learnerId ? ` as ${d.learnerId}` : ""}.` };
    }
  }
  const ref = adminDb().collection("students").doc();
  const learnerId = await issueLearnerId(
    schoolId,
    ref,
    {
      schoolId,
      firstName,
      middleName,
      lastName,
      sex,
      gender: genderOf(sex),
      yearFirstEnrolled: year,
      dateOfBirth: null,
      grade: null,
      status: "Active",
      notes: str(b.notes),
      active: true,
    },
    me,
    true,
  );
  await record(me, "register", "students", ref.id, { learnerId, schoolId, firstName, lastName });
  return { id: ref.id, learnerId };
}

async function importRows(b: Body, me: string) {
  const kind = str(b.kind);
  const rows = Array.isArray(b.rows) ? (b.rows as Body[]) : [];
  if (rows.length > 500) throw new Refused("Import at most 500 rows at a time.");
  const schools = await allSchools();
  const schoolByName = new Map(schools.map((s) => [s.name.toLowerCase(), s]));
  const results: { row: number; ok: boolean; message: string }[] = [];

  for (const [i, r] of rows.entries()) {
    const row = i + 2; // row 1 is the header line
    try {
      if (kind === "schools") {
        const name = str(r.name);
        if (!name) throw new Refused("Missing name.");
        if (schoolByName.has(name.toLowerCase())) {
          throw new Refused(`"${name}" already exists.`);
        }
        const ref = adminDb().collection("schools").doc();
        const school: School = {
          id: ref.id,
          name,
          tscCode: orNull(r.tscCode),
          phone: orNull(r.phone),
          zone: orNull(r.zone),
          subCounty: orNull(r.subCounty),
          county: orNull(r.county),
          active: true,
        };
        await ref.set({ ...school, ...created(me) });
        await record(me, "import", "schools", ref.id, { name });
        schoolByName.set(name.toLowerCase(), school);
        results.push({ row, ok: true, message: `Added ${name}.` });
      } else if (kind === "educators") {
        const names = str(r.schools)
          .split(/[;|]/)
          .map((s) => s.trim())
          .filter(Boolean);
        const schoolIds = names.map((n) => {
          const s = schoolByName.get(n.toLowerCase());
          if (!s) throw new Refused(`No school named "${n}".`);
          return s.id;
        });
        const roleText = str(r.role).toLowerCase().replace(/[\s_-]/g, "");
        const role = ROLES.find(
          (x) =>
            x.id.toLowerCase() === roleText ||
            x.label.toLowerCase().replace(/\s/g, "") === roleText,
        );
        if (!role) throw new Refused(`Unknown position "${str(r.role)}".`);
        await createPerson({ ...r, role: role.id, schoolIds, admin: false }, me);
        results.push({ row, ok: true, message: `Created ${str(r.username)}.` });
      } else if (kind === "students") {
        const school = schoolByName.get(str(r.school).toLowerCase());
        if (!school) throw new Refused(`No school named "${str(r.school)}".`);
        const done = await registerLearner(
          {
            schoolId: school.id,
            firstName: r.firstName,
            middleName: r.middleName,
            lastName: r.lastName,
            sex: r.sex,
            yearFirstEnrolled: r.yearFirstEnrolled,
          },
          me,
        );
        if ("duplicate" in done) throw new Refused(done.duplicate as string);
        results.push({
          row,
          ok: true,
          message: `Registered ${str(r.firstName)} ${str(r.lastName)} as ${done.learnerId}.`,
        });
      } else {
        throw new Refused("Unknown kind of import.");
      }
    } catch (e) {
      results.push({
        row,
        ok: false,
        message: e instanceof Refused ? e.message : "Could not be saved.",
      });
      if (!(e instanceof Refused)) console.error("import row failed", me, e);
    }
  }
  return results;
}

async function handle(action: string, b: Body, me: string) {
  switch (action) {
    case "overview": {
      const [people, schools, students] = await Promise.all([
        allPeople(),
        allSchools(),
        adminDb().collection("students").count().get(),
      ]);
      const overview: Overview = {
        schools: schools.filter((s) => s.active).length,
        educators: people.filter((p) => p.active && p.role !== "none").length,
        coordinators: people.filter(
          (p) => p.active && p.role === "programCoordinator",
        ).length,
        admins: people.filter((p) => p.active && p.admin).length,
        students: students.data().count,
        inactive: people.filter((p) => !p.active).length,
      };
      return { overview };
    }
    case "directory":
      return { people: await allPeople(), schools: await allSchools() };

    case "createPerson":
      return { id: await createPerson(b, me) };

    case "updatePerson":
      await updatePerson(b, me);
      return {};

    case "setActive": {
      const id = str(b.id);
      const active = b.active === true;
      if (id === me && !active) {
        throw new Refused("You cannot inactivate your own account.");
      }
      const ref = adminDb().collection("educators").doc(id);
      if ((await ref.get()).exists) await ref.update({ active, ...touched(me) });
      await adminAuth().updateUser(id, { disabled: !active });
      await record(me, active ? "activate" : "inactivate", "educators", id);
      // Signs the person out everywhere within the hour, at once on the web.
      if (!active) await adminAuth().revokeRefreshTokens(id);
      return {};
    }
    case "setAdmin": {
      const id = str(b.id);
      const admin = b.admin === true;
      if (id === me && !admin) {
        throw new Refused(
          "You cannot remove your own admin access. Ask another admin.",
        );
      }
      const user = await adminAuth().getUser(id);
      if (!admin && !(await adminDb().collection("educators").doc(id).get()).exists) {
        throw new Refused(
          "This person has no position. Inactivate the account instead.",
        );
      }
      await adminAuth().setCustomUserClaims(id, {
        ...user.customClaims,
        admin: admin ? true : null,
      });
      await record(me, admin ? "makeAdmin" : "removeAdmin", "educators", id);
      return {};
    }
    case "setMel": {
      // M&E access: read-only sight of every school's results. Separate
      // from position and from admin; a person can hold any combination.
      const id = str(b.id);
      const mel = b.mel === true;
      const user = await adminAuth().getUser(id);
      await adminAuth().setCustomUserClaims(id, { ...user.customClaims, mel: mel ? true : null });
      await record(me, mel ? "makeMel" : "removeMel", "educators", id);
      return {};
    }
    case "resetPassword": {
      const id = str(b.id);
      const password = typeof b.password === "string" ? b.password : "";
      if (!isAcceptablePassword(password)) {
        throw new Refused("Use a password of at least 8 characters.");
      }
      await adminAuth().updateUser(id, { password });
      await adminAuth().revokeRefreshTokens(id);
      const ref = adminDb().collection("educators").doc(id);
      if ((await ref.get()).exists) {
        await ref.update({ mustChangePassword: true, ...touched(me) });
      }
      // The password itself is never written to the log.
      await record(me, "resetPassword", "educators", id);
      return {};
    }
    case "saveSchool": {
      const name = str(b.name);
      if (!name) throw new Refused("Enter the school name.");
      const id = str(b.id);
      const clash = (await allSchools()).some(
        (s) => s.id !== id && s.name.toLowerCase() === name.toLowerCase(),
      );
      if (clash) throw new Refused("A school with this name already exists.");
      const ref = id
        ? adminDb().collection("schools").doc(id)
        : adminDb().collection("schools").doc();
      const num = (v: unknown) => (str(v) === "" && typeof v !== "number" ? null : Number(v));
      const numbers = {
        countyNo: num(b.countyNo),
        subCountyNo: num(b.subCountyNo),
        zoneNo: num(b.zoneNo),
        schoolNo: num(b.schoolNo),
      };
      const anyNumber = Object.values(numbers).some((n) => n !== null);
      const code = schoolCode(numbers);
      if (anyNumber && !code) {
        throw new Refused("Enter all four code numbers (county, sub-county, zone, school), each from 1 to 99.");
      }
      const before = id ? (await ref.get()).data() : undefined;
      if (before?.code && before.code !== code) {
        // IDs already issued carry the old code; changing it would break them.
        const issued = await adminDb()
          .collection("students")
          .where("enrolmentSchoolId", "==", id)
          .limit(1)
          .get();
        if (!issued.empty) {
          throw new Refused(
            `The school code ${before.code} cannot change: learners already have IDs that start with it.`,
          );
        }
      }
      if (code) {
        const taken = (await allSchools()).find((x) => x.id !== id && x.code === code);
        if (taken) throw new Refused(`The code ${code} already belongs to ${taken.name}.`);
      }
      await ref.set(
        {
          id: ref.id,
          name,
          ...numbers,
          code,
          tscCode: orNull(b.tscCode),
          phone: orNull(b.phone),
          zone: orNull(b.zone),
          subCounty: orNull(b.subCounty),
          county: orNull(b.county),
          active: b.active !== false,
          audit: {
            ...(id ? {} : { createdAt: FieldValue.serverTimestamp(), createdBy: me }),
            updatedAt: FieldValue.serverTimestamp(),
            updatedBy: me,
          },
        },
        { merge: true },
      );
      await record(me, id ? "update" : "create", "schools", ref.id, {
        name,
        active: b.active !== false,
      });
      return { id: ref.id };
    }
    case "learners": {
      const schoolId = str(b.schoolId);
      const base = adminDb().collection("students");
      const snap = await (schoolId ? base.where("schoolId", "==", schoolId) : base).limit(6000).get();
      const learners = snap.docs
        .filter((d) => d.data().audit?.deletedBy == null)
        .map((d) => toLearner(d.id, d.data()))
        .sort((a, b) =>
          (a.learnerId ?? "~" + a.lastName).localeCompare(b.learnerId ?? "~" + b.lastName),
        );
      return { learners, schools: await allSchools() };
    }
    case "registerLearner":
      return registerLearner(b, me);

    case "allocateLearnerId": {
      // For a learner added in the app, which never issues IDs itself.
      const ref = adminDb().collection("students").doc(str(b.id));
      const d = (await ref.get()).data();
      if (!d) throw new Refused("That learner does not exist.");
      if (d.learnerId) throw new Refused(`This learner already has the ID ${d.learnerId}.`);
      const learnerId = await issueLearnerId(d.schoolId, ref, {}, me, false);
      await record(me, "allocateId", "students", ref.id, { learnerId, schoolId: d.schoolId });
      return { learnerId };
    }
    case "updateLearner": {
      const ref = adminDb().collection("students").doc(str(b.id));
      if (!(await ref.get()).exists) throw new Refused("That learner does not exist.");
      const firstName = str(b.firstName);
      const lastName = str(b.lastName);
      const sex = sexOf(b.sex);
      const status = str(b.status);
      const schoolId = str(b.schoolId);
      if (!firstName || !lastName) throw new Refused("Enter the first and family name.");
      if (!sex) throw new Refused("Sex must be F or M.");
      if (!(LEARNER_STATUSES as readonly string[]).includes(status)) throw new Refused("Choose a status.");
      if (!(await allSchools()).some((x) => x.id === schoolId)) throw new Refused("Choose the current school.");
      const year = str(b.yearFirstEnrolled) ? Number(str(b.yearFirstEnrolled)) : null;
      // The ID, serial and enrolment school are never changed here: a learner
      // who transfers keeps their ID and only the current school moves.
      const fields = {
        firstName,
        middleName: str(b.middleName),
        lastName,
        sex,
        gender: genderOf(sex),
        yearFirstEnrolled: year,
        schoolId,
        status,
        active: status === "Active",
        notes: str(b.notes),
      };
      await ref.update({ ...fields, ...touched(me) });
      await record(me, "update", "students", ref.id, fields);
      return {};
    }
    case "cycles": {
      const snap = await adminDb().collection("cycles").get();
      return {
        cycles: snap.docs
          .map((d) => ({ id: d.id, startDate: d.data().startDate ?? "", endDate: d.data().endDate ?? "" }))
          .sort((a, b) => a.startDate.localeCompare(b.startDate)),
      };
    }
    case "saveCycle": {
      const code = str(b.id).toUpperCase();
      const startDate = str(b.startDate);
      const endDate = str(b.endDate);
      const day = /^\d{4}-\d{2}-\d{2}$/;
      if (!isCycleCode(code)) throw new Refused("Write the cycle as year, dash, C and a number, such as 2027-C1.");
      if (!day.test(startDate) || !day.test(endDate)) throw new Refused("Choose a start and an end date.");
      if (endDate <= startDate) throw new Refused("The end date must be after the start date.");
      const ref = adminDb().collection("cycles").doc(code);
      const isNew = !(await ref.get()).exists;
      if (isNew && b.isNew !== true) throw new Refused("That cycle does not exist.");
      if (!isNew && b.isNew === true) throw new Refused(`The cycle ${code} already exists.`);
      // The code is the cycle's identity and is never changed; dates can be.
      await ref.set({ id: code, startDate, endDate, ...(isNew ? created(me) : {}) }, { merge: true });
      if (!isNew) await ref.update(touched(me));
      await record(me, isNew ? "create" : "update", "cycles", code, { startDate, endDate });
      return { id: code };
    }
    case "activity": {
      // Newest first. Filters are applied here, on at most the latest 1000
      // entries, so no extra database indexes are needed.
      const by = str(b.by);
      const collection = str(b.collection);
      const snap = await adminDb()
        .collection("activityLog")
        .orderBy("at", "desc")
        .limit(by || collection ? 1000 : 300)
        .get();
      const entries = snap.docs
        .map((d) => {
          const e = d.data();
          return {
            id: d.id,
            at: iso(e.at),
            deviceAt: (e.deviceAt as string) ?? null,
            by: (e.by as string) ?? null,
            platform: (e.platform as string) ?? "",
            action: (e.action as string) ?? "",
            collection: (e.collection as string) ?? "",
            docId: (e.docId as string) ?? "",
            data: (e.data as Body) ?? null,
          };
        })
        .filter((e) => (!by || e.by === by) && (!collection || e.collection === collection))
        .slice(0, 300);
      return { entries };
    }
    case "signIns": {
      const snap = await adminDb()
        .collection("signIns")
        .orderBy("at", "desc")
        .limit(300)
        .get();
      return {
        signIns: snap.docs.map((d) => {
          const e = d.data();
          return {
            id: d.id,
            at: iso(e.at),
            uid: (e.uid as string) ?? "",
            platform: (e.platform as string) ?? "",
          };
        }),
      };
    }
    case "import":
      return { results: await importRows(b, me) };
    default:
      throw new Refused("Unknown action.");
  }
}

export async function POST(request: Request) {
  try {
    const me = await requireAdmin(request);
    const body = (await request.json()) as Body;
    return Response.json(await handle(str(body.action), body, me));
  } catch (e) {
    if (e instanceof Refused) {
      return Response.json({ error: e.message }, { status: e.status });
    }
    console.error("admin api failed", e);
    return Response.json(
      { error: "The server could not do that. Try again." },
      { status: 500 },
    );
  }
}
