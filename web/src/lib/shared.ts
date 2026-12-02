// Shared between the browser and the server. Mirrors the phone app's rules
// (new_app/lib/data/auth_repository.dart and firebase_backend.dart).

export const ROLES = [
  { id: "teacher", label: "Teacher" },
  { id: "leadTeacher", label: "Lead teacher" },
  { id: "mentor", label: "Mentor" },
  { id: "programCoordinator", label: "Program coordinator" },
] as const;
export type RoleId = (typeof ROLES)[number]["id"];
/** "none" is a person with admin access who is not an educator. */
export type RoleOrNone = RoleId | "none";

export const roleLabel = (role: string | null | undefined) =>
  ROLES.find((r) => r.id === role)?.label ?? "Admin only";

/** Educators type a username; sign-in needs an email address. */
export const loginEmailFor = (username: string) => {
  const typed = username.trim().toLowerCase();
  return typed.includes("@") ? typed : `${typed}@somasawa.firebaseapp.com`;
};

export const isAcceptablePassword = (password: string) =>
  password.trim().length >= 8;

/** One school for teachers and lead teachers, one or more for mentors. */
export const schoolAssignmentError = (role: RoleOrNone, schoolIds: string[]) => {
  if (role === "teacher" || role === "leadTeacher")
    return schoolIds.length === 1 ? null : "Select one school.";
  if (role === "mentor")
    return schoolIds.length ? null : "Select at least one school.";
  return null;
};

export type School = {
  id: string;
  name: string;
  tscCode?: string | null;
  phone?: string | null;
  zone?: string | null;
  subCounty?: string | null;
  county?: string | null;
  /** The four numbers that make up the Sawa school code (MLE tools, section 2.1). */
  countyNo?: number | null;
  subCountyNo?: number | null;
  zoneNo?: number | null;
  schoolNo?: number | null;
  /** CCSCZZ-SS, built from the numbers above. Never changes once learner IDs exist. */
  code?: string | null;
  nextLearnerSerial?: number;
  active: boolean;
};

const two = (n: number) => String(n).padStart(2, "0");
/** The Sawa school code, or null while any of its four numbers is missing. */
export function schoolCode(s: {
  countyNo?: number | null;
  subCountyNo?: number | null;
  zoneNo?: number | null;
  schoolNo?: number | null;
}) {
  const parts = [s.countyNo, s.subCountyNo, s.zoneNo, s.schoolNo];
  if (parts.some((n) => !Number.isInteger(n) || (n as number) < 1 || (n as number) > 99)) return null;
  const [c, sc, z, n] = parts as number[];
  return `${two(c)}${two(sc)}${two(z)}-${two(n)}`;
}
/** SS-<school code>-LLLL. The school is the one the learner first enrolled at. */
export const learnerIdFor = (code: string, serial: number) =>
  `SS-${code}-${String(serial).padStart(4, "0")}`;

export const LEARNER_STATUSES = ["Active", "Left programme"] as const;

/** One learner in the register: registered once, with an ID that never changes. */
export type Learner = {
  id: string;
  learnerId: string | null;
  serial: number | null;
  enrolmentSchoolId: string | null;
  /** Current school; differs from the enrolment school after a transfer. */
  schoolId: string;
  firstName: string;
  middleName: string;
  lastName: string;
  sex: "F" | "M" | null;
  yearFirstEnrolled: number | null;
  status: string;
  notes: string;
};

export type Person = {
  id: string;
  /** What they type to log in. */
  login: string;
  username: string;
  firstName: string;
  lastName: string;
  role: RoleOrNone;
  schoolIds: string[];
  email: string | null;
  phone: string | null;
  active: boolean;
  admin: boolean;
  mustChangePassword: boolean;
  /** From the sign-in service: when the login was made and last used. */
  createdAt: string | null;
  lastSignIn: string | null;
  lastActive: string | null;
};

export type ActivityEntry = {
  id: string;
  /** Server time, the official one. */
  at: string | null;
  /** The phone's own clock when the change was made (it may have been offline). */
  deviceAt: string | null;
  by: string | null;
  platform: string;
  action: string;
  collection: string;
  docId: string;
  data: Record<string, unknown> | null;
};

export type SignInEntry = {
  id: string;
  at: string | null;
  uid: string;
  platform: string;
};

export type Overview = {
  schools: number;
  educators: number;
  coordinators: number;
  admins: number;
  students: number;
  inactive: number;
};

// ---- learner assessment (MLE tool T2) ---------------------------------------
// Bands are the package's section 4.3. Each level has its own scale; a band
// is only ever compared with another on the same scale, within one cycle.

export const LEVELS = ["ECD", "Grade 1", "Grade 2", "Primary"] as const;
export type Level = (typeof LEVELS)[number];

const LIT_EARLY = ["Beginner", "Letter", "Word", "Simple sentence"];
const LIT_FULL = [...LIT_EARLY, "Simple paragraph"];
const NUM_EARLY = ["Beginner", "1 Digit", "2 Digit", "Addition", "Subtraction"];
/** Primary has no Addition band and adds Division, so it is a different scale. */
const NUM_PRIMARY = ["Beginner", "1 Digit", "2 Digit", "Subtraction", "Division"];

export const BANDS: Record<Level, { lit: string[]; num: string[] }> = {
  ECD: { lit: LIT_EARLY, num: NUM_EARLY },
  "Grade 1": { lit: LIT_FULL, num: NUM_EARLY },
  "Grade 2": { lit: LIT_FULL, num: NUM_EARLY },
  Primary: { lit: LIT_FULL, num: NUM_PRIMARY },
};

/** Why a learner has no band at an assessment point. */
export const NOT_ASSESSED = [
  { id: "A", label: "Absent" },
  { id: "L", label: "Left the school" },
  { id: "O", label: "Other" },
] as const;

/** Comprehension is asked only of Primary learners who read the story. */
export const asksComprehension = (level: string, litBand: string | null | undefined) =>
  level === "Primary" && litBand === "Simple paragraph";

/**
 * Movement within one cycle on one scale (package section 2.2 and the
 * tracker's status column). Null while either point is missing.
 */
export function movement(scale: string[], base?: string | null, end?: string | null) {
  const b = base ? scale.indexOf(base) : -1;
  const e = end ? scale.indexOf(end) : -1;
  if (b < 0 || e < 0) return null;
  if (e > b) return "Progressed";
  if (e < b) return "Regressed";
  return b === scale.length - 1 ? "At ceiling" : "No movement";
}

export type Cycle = { id: string; startDate: string; endDate: string };
export const isCycleCode = (code: string) => /^20\d\d-C[1-9]$/.test(code);
