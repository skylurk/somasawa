// Fills the LOCAL emulators with made-up accounts and students for testing.
// It talks only to localhost and refuses to run against anything else.
// Usage: node seed_emulator.mjs   (with `npm run emulators` running)
import { randomBytes } from 'node:crypto';
import { writeFileSync } from 'node:fs';

const PROJECT = process.env.GCLOUD_PROJECT || 'somasawa';
const AUTH = 'http://127.0.0.1:9099';
const FS = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents`;
const owner = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

const val = (v) =>
  typeof v === 'string' ? { stringValue: v }
  : typeof v === 'boolean' ? { booleanValue: v }
  : typeof v === 'number' ? { integerValue: String(v) }
  : Array.isArray(v) ? { arrayValue: { values: v.map(val) } }
  : { nullValue: null };
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)]));

async function put(path, data) {
  const r = await fetch(`${FS}/${path}`, { method: 'PATCH', headers: owner, body: JSON.stringify({ fields: fields(data) }) });
  if (!r.ok) throw new Error(`${path}: ${r.status} ${await r.text()}`);
}

async function user(username, password, profile) {
  const r = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=emulator`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: `${username}@somasawa.firebaseapp.com`, password, returnSecureToken: true }),
  });
  if (!r.ok) throw new Error(`signUp ${username}: ${await r.text()}`);
  const { localId } = await r.json();
  await put(`educators/${localId}`, { username, active: true, mustChangePassword: false, ...profile });
  return localId;
}

const password = randomBytes(9).toString('base64url');
await put('schools/sch_a', { name: 'Kodiaga', active: true });
await put('schools/sch_b', { name: 'Okore', active: true });
await put('students/stu_1', { schoolId: 'sch_a', firstName: 'Jane', lastName: 'Doe', active: true });
await put('students/stu_2', { schoolId: 'sch_a', firstName: 'John', lastName: 'Smith', active: true });
await put('students/stu_3', { schoolId: 'sch_b', firstName: 'Other', lastName: 'School', active: true });
const ids = {
  teacher: await user('e2e.teacher', password, { firstName: 'Tessa', lastName: 'Teacher', role: 'teacher', schoolIds: ['sch_a'] }),
  coordinator: await user('e2e.coord', password, { firstName: 'Cora', lastName: 'Coordinator', role: 'programCoordinator', schoolIds: [] }),
  mentor: await user('e2e.mentor', password, { firstName: 'Mina', lastName: 'Mentor', role: 'mentor', schoolIds: ['sch_a', 'sch_b'] }),
};
// Emulator-only test credentials; this file is ignored by git.
writeFileSync('.emulator_seed.json', JSON.stringify({ project: PROJECT, password, ids }, null, 2));
console.log('seeded emulators for project', PROJECT, 'with', Object.keys(ids).length, 'accounts');
