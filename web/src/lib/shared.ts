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
  active: boolean;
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
