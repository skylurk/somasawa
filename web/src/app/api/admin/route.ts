// The admin server. Every request must carry the sign-in token of someone
// with the `admin` claim; the claim is checked here, on the server, on every
// call. The pages hiding a button is a convenience, never the protection.
import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { adminAuth, adminDb } from "@/lib/server";
import {
  ROLES,
  isAcceptablePassword,
  loginEmailFor,
  schoolAssignmentError,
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
      mustChangePassword: p.mustChangePassword === true,
      createdAt: u?.metadata.creationTime ?? null,
      lastSignIn: u?.metadata.lastSignInTime ?? null,
      lastActive: u?.metadata.lastRefreshTime ?? null,
    };
  });
  // Logins with admin access but no educator profile.
  for (const u of byUid.values()) {
    if (u.customClaims?.admin !== true) continue;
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
      admin: true,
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
        const firstName = str(r.firstName);
        const lastName = str(r.lastName);
        if (!firstName || !lastName) throw new Refused("Missing a name.");
        const born = str(r.dateOfBirth);
        if (born && !/^\d{4}-\d{2}-\d{2}$/.test(born)) {
          throw new Refused("Write the birthdate as YYYY-MM-DD.");
        }
        const grade = str(r.grade) ? Number(str(r.grade)) : null;
        if (grade !== null && !Number.isInteger(grade)) {
          throw new Refused("Grade must be a whole number.");
        }
        const ref = adminDb().collection("students").doc();
        await ref.set({
          id: ref.id,
          schoolId: school.id,
          firstName,
          lastName,
          dateOfBirth: born ? `${born}T00:00:00.000` : null,
          grade,
          gender: orNull(r.gender),
          active: true,
          ...created(me),
        });
        await record(me, "import", "students", ref.id, {
          schoolId: school.id,
          firstName,
          lastName,
        });
        results.push({ row, ok: true, message: `Added ${firstName} ${lastName}.` });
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
      await ref.set(
        {
          id: ref.id,
          name,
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
