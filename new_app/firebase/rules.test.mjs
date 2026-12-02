// Tests for firestore.rules. Run with `npm test` (starts a local emulator).
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, query, setDoc, updateDoc, where, serverTimestamp, addDoc, Timestamp } from 'firebase/firestore';

let env;

// People. t1 and t2 teach at school A; t3 teaches at school B.
const people = {
  t1: { role: 'teacher', schoolIds: ['A'], active: true, firstName: 'T', lastName: 'One' },
  t2: { role: 'teacher', schoolIds: ['A'], active: true },
  t3: { role: 'teacher', schoolIds: ['B'], active: true },
  leadA: { role: 'leadTeacher', schoolIds: ['A'], active: true },
  mentorAB: { role: 'mentor', schoolIds: ['A', 'B'], active: true },
  mentorB: { role: 'mentor', schoolIds: ['B'], active: true },
  coord: { role: 'programCoordinator', schoolIds: [], active: true },
  gone: { role: 'teacher', schoolIds: ['A'], active: false },
};

const db = (uid) => env.authenticatedContext(uid).firestore();
const adminDb = (uid) => env.authenticatedContext(uid, { admin: true }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-somasawa',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const [uid, p] of Object.entries(people)) await setDoc(doc(d, 'educators', uid), p);
    await setDoc(doc(d, 'schools', 'A'), { name: 'Kodiaga', active: true });
    await setDoc(doc(d, 'schools', 'B'), { name: 'Okore', active: true });
    await setDoc(doc(d, 'students', 'sA'), { schoolId: 'A', firstName: 'Jane' });
    await setDoc(doc(d, 'students', 'sB'), { schoolId: 'B', firstName: 'Bo' });
    await setDoc(doc(d, 'classes', 'c1'), { teacherId: 't1', schoolId: 'A' });
    await setDoc(doc(d, 'classes', 'c3'), { teacherId: 't3', schoolId: 'B' });
    for (const col of ['groups', 'objectives', 'activities', 'assessments', 'progressNotes']) {
      await setDoc(doc(d, col, 'x1'), { classId: 'c1', text: 'a' });
      await setDoc(doc(d, col, 'x3'), { classId: 'c3', text: 'b' });
    }
    await setDoc(doc(d, 'studentAttendance', 'a1'), { classId: 'c1', studentId: 'sA', recordedBy: 't1' });
    await setDoc(doc(d, 'teacherAttendance', 'h1'), { classId: 'c1', educatorId: 't1' });
    await setDoc(doc(d, 'lessonOffRequests', 'r1'), { educatorId: 't1', educatorRole: 'teacher', schoolId: 'A', status: 'pending' });
    await setDoc(doc(d, 'lessonOffRequests', 'rLead'), { educatorId: 'leadA', educatorRole: 'leadTeacher', schoolId: 'A', status: 'pending' });
    await setDoc(doc(d, 'lessonOffRequests', 'rMentor'), { educatorId: 'mentorAB', educatorRole: 'mentor', schoolId: 'A', status: 'pending' });
    await setDoc(doc(d, 'comments', 'k1'), { classId: 'c1', targetId: 'c1_w1', authorId: 't1', text: 'hi' });
    await setDoc(doc(d, 'notifications', 'n1'), { recipientId: 't1', senderId: 'mentorAB', read: false });
  });
});

describe('who gets in at all', () => {
  test('signed-out users read nothing', async () => {
    await assertFails(getDoc(doc(anon(), 'schools', 'A')));
    await assertFails(getDoc(doc(anon(), 'educators', 't1')));
    await assertFails(getDocs(collection(anon(), 'students')));
  });
  test('a signed-in user with no profile reads nothing', async () => {
    await assertFails(getDoc(doc(db('stranger'), 'schools', 'A')));
    await assertFails(getDocs(query(collection(db('stranger'), 'classes'), where('teacherId', '==', 'stranger'))));
  });
  test('a deactivated educator can read only their own profile', async () => {
    await assertSucceeds(getDoc(doc(db('gone'), 'educators', 'gone')));
    await assertFails(getDoc(doc(db('gone'), 'educators', 't1')));
    await assertFails(getDoc(doc(db('gone'), 'schools', 'A')));
    await assertFails(getDocs(query(collection(db('gone'), 'students'), where('schoolId', '==', 'A'))));
  });
});

describe('educator profiles', () => {
  test('active educators can look each other up', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'educators'), where('active', '==', true))));
  });
  test('you can change your contact details but not your role or schools', async () => {
    await assertSucceeds(updateDoc(doc(db('t1'), 'educators', 't1'), { phone: '0700', mustChangePassword: false }));
    await assertFails(updateDoc(doc(db('t1'), 'educators', 't1'), { role: 'programCoordinator' }));
    await assertFails(updateDoc(doc(db('t1'), 'educators', 't1'), { schoolIds: ['A', 'B'] }));
    await assertFails(updateDoc(doc(db('t1'), 'educators', 't1'), { active: true, phone: '1' , role: 'mentor'}));
    await assertFails(updateDoc(doc(db('t1'), 'educators', 't2'), { phone: '0700' }));
  });
  test('a deactivated educator cannot reactivate themselves', async () => {
    await assertFails(updateDoc(doc(db('gone'), 'educators', 'gone'), { active: true }));
  });
  test('only a coordinator creates or changes other educators', async () => {
    await assertSucceeds(setDoc(doc(db('coord'), 'educators', 'new'), { role: 'teacher', schoolIds: ['A'], active: true }));
    await assertSucceeds(updateDoc(doc(db('coord'), 'educators', 't2'), { active: false }));
    await assertFails(setDoc(doc(db('leadA'), 'educators', 'new2'), { role: 'teacher', schoolIds: ['A'], active: true }));
    await assertFails(setDoc(doc(db('stranger'), 'educators', 'stranger'), { role: 'programCoordinator', schoolIds: [], active: true }));
    await assertFails(deleteDoc(doc(db('coord'), 'educators', 't2')));
  });
});

describe('admin is a separate access from coordinator', () => {
  test('a coordinator cannot make, change or remove a coordinator', async () => {
    await assertFails(setDoc(doc(db('coord'), 'educators', 'c2'), { role: 'programCoordinator', schoolIds: [], active: true }));
    await assertFails(updateDoc(doc(db('coord'), 'educators', 't2'), { role: 'programCoordinator' }));
    await setDoc(doc(adminDb('boss'), 'educators', 'c2'), { role: 'programCoordinator', schoolIds: [], active: true });
    await assertFails(updateDoc(doc(db('coord'), 'educators', 'c2'), { active: false }));
    await assertFails(updateDoc(doc(db('coord'), 'educators', 'c2'), { role: 'teacher', schoolIds: ['A'] }));
  });
  test('an admin does all of that, with or without an educator profile', async () => {
    await assertSucceeds(setDoc(doc(adminDb('boss'), 'educators', 'c2'), { role: 'programCoordinator', schoolIds: [], active: true }));
    await assertSucceeds(updateDoc(doc(adminDb('boss'), 'educators', 'c2'), { active: false }));
    await assertSucceeds(updateDoc(doc(adminDb('boss'), 'educators', 'coord'), { role: 'mentor', schoolIds: ['A'] }));
    await assertSucceeds(getDocs(collection(adminDb('boss'), 'educators')));
    await assertSucceeds(setDoc(doc(adminDb('boss'), 'schools', 'Z'), { name: 'New', active: true }));
  });
  test('the admin claim gives no access to classes or student records', async () => {
    await assertFails(getDoc(doc(adminDb('boss'), 'classes', 'c1')));
    await assertFails(getDoc(doc(adminDb('boss'), 'students', 'sA')));
  });
  test('a coordinator still manages teachers, lead teachers and mentors', async () => {
    await assertSucceeds(setDoc(doc(db('coord'), 'educators', 'n1'), { role: 'mentor', schoolIds: ['A'], active: true }));
    await assertSucceeds(updateDoc(doc(db('coord'), 'educators', 't2'), { role: 'leadTeacher' }));
  });
});

describe('learner IDs are issued centrally', () => {
  test('the app cannot invent, change or drop a learner ID', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'students', 'reg1'), { schoolId: 'A', firstName: 'Jane', learnerId: 'SS-010101-01-0001', serial: 1, enrolmentSchoolId: 'A' });
    });
    await assertFails(setDoc(doc(db('t1'), 'students', 'fake'), { schoolId: 'A', firstName: 'X', learnerId: 'SS-010101-01-0009' }));
    await assertFails(updateDoc(doc(db('t1'), 'students', 'reg1'), { learnerId: 'SS-010101-01-0002' }));
    await assertFails(updateDoc(doc(db('coord'), 'students', 'reg1'), { serial: 7 }));
    await assertFails(setDoc(doc(db('t1'), 'students', 'reg1'), { schoolId: 'A', firstName: 'Jane' }));
    await assertFails(updateDoc(doc(db('t1'), 'students', 'sA'), { learnerId: 'SS-010101-01-0003' }));
  });
  test('the app still adds learners without IDs and edits other details', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'students', 'reg1'), { schoolId: 'A', firstName: 'Jane', learnerId: 'SS-010101-01-0001', serial: 1, enrolmentSchoolId: 'A' });
    });
    await assertSucceeds(setDoc(doc(db('t1'), 'students', 'new1'), { schoolId: 'A', firstName: 'New' }));
    await assertSucceeds(updateDoc(doc(db('t1'), 'students', 'reg1'), { firstName: 'Janet' }));
    await assertSucceeds(updateDoc(doc(db('t1'), 'students', 'sA'), { firstName: 'Janey' }));
  });
});

describe('cycle assessments', () => {
  const result = (extra = {}) => ({ cycleId: '2027-C1', schoolId: 'A', studentId: 'reg1', learnerId: 'SS-010101-01-0001', level: 'ECD', litBase: 'Letter', numBase: 'Beginner', ...extra });
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const d = ctx.firestore();
      await setDoc(doc(d, 'cycles', '2027-C1'), { startDate: '2027-01-04', endDate: '2027-02-26' });
      await setDoc(doc(d, 'students', 'reg1'), { schoolId: 'A', firstName: 'Jane', learnerId: 'SS-010101-01-0001' });
      await setDoc(doc(d, 'cycleResults', '2027-C1_old'), result({ studentId: 'old' }));
    });
  });
  test('a teacher enters results for a registered learner at their school', async () => {
    await assertSucceeds(setDoc(doc(db('t1'), 'cycleResults', '2027-C1_reg1'), result()));
    await assertSucceeds(updateDoc(doc(db('t1'), 'cycleResults', '2027-C1_reg1'), { litEnd: 'Word' }));
    await assertSucceeds(getDocs(query(collection(db('t1'), 'cycleResults'), where('schoolId', '==', 'A'), where('cycleId', '==', '2027-C1'))));
    await assertSucceeds(getDocs(collection(db('t1'), 'cycles')));
  });
  test('not for another school, an unknown cycle, a learner without an ID, or a wrong ID', async () => {
    await assertFails(setDoc(doc(db('t3'), 'cycleResults', '2027-C1_reg1'), result()));
    await assertFails(setDoc(doc(db('t1'), 'cycleResults', '2099-C9_reg1'), result({ cycleId: '2099-C9' })));
    await assertFails(setDoc(doc(db('t1'), 'cycleResults', '2027-C1_sA'), result({ studentId: 'sA', learnerId: 'SS-made-up' })));
    await assertFails(setDoc(doc(db('t1'), 'cycleResults', '2027-C1_reg1'), result({ learnerId: 'SS-010101-01-0099' })));
    await assertFails(setDoc(doc(db('t1'), 'cycleResults', 'anything'), result()));
    await assertFails(getDocs(query(collection(db('t3'), 'cycleResults'), where('schoolId', '==', 'A'))));
  });
  test('a record keeps its learner, cycle and school, and is never deleted', async () => {
    await assertFails(updateDoc(doc(db('t1'), 'cycleResults', '2027-C1_old'), { learnerId: 'SS-other' }));
    await assertFails(updateDoc(doc(db('t1'), 'cycleResults', '2027-C1_old'), { cycleId: '2027-C2' }));
    await assertFails(updateDoc(doc(db('coord'), 'cycleResults', '2027-C1_old'), { schoolId: 'B' }));
    await assertFails(deleteDoc(doc(db('coord'), 'cycleResults', '2027-C1_old')));
  });
  test('only the admin server sets up cycles', async () => {
    await assertFails(setDoc(doc(db('coord'), 'cycles', '2027-C2'), { startDate: '2027-03-01' }));
    await assertFails(setDoc(doc(adminDb('boss'), 'cycles', '2027-C2'), { startDate: '2027-03-01' }));
  });
});

describe('session observations', () => {
  const obs = (extra = {}) => ({ teacherId: 't1', schoolId: 'A', observerId: 'mentorAB', sessionType: 'CT-LIT', scores: { TP1: '2' }, ...extra });
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'observations', 'o1'), obs());
    });
  });
  test('a mentor or coordinator observes a teacher at a school they see', async () => {
    await assertSucceeds(setDoc(doc(db('mentorAB'), 'observations', 'new'), obs()));
    await assertSucceeds(setDoc(doc(db('coord'), 'observations', 'new2'), obs({ observerId: 'coord' })));
    await assertSucceeds(updateDoc(doc(db('mentorAB'), 'observations', 'o1'), { scores: { TP1: '3' } }));
  });
  test('not a lead teacher, a teacher, another school\'s mentor, or in someone else\'s name', async () => {
    await assertFails(setDoc(doc(db('leadA'), 'observations', 'x'), obs({ observerId: 'leadA' })));
    await assertFails(setDoc(doc(db('t2'), 'observations', 'x'), obs({ observerId: 't2' })));
    await assertFails(setDoc(doc(db('mentorB'), 'observations', 'x'), obs({ observerId: 'mentorB' })));
    await assertFails(setDoc(doc(db('mentorAB'), 'observations', 'x'), obs({ observerId: 'coord' })));
    // The school named must be the teacher's school.
    await assertFails(setDoc(doc(db('mentorAB'), 'observations', 'x'), obs({ schoolId: 'B' })));
  });
  test('the teacher reads their own; supervisors of the school read it; others do not', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'observations'), where('teacherId', '==', 't1'))));
    await assertSucceeds(getDocs(query(collection(db('mentorAB'), 'observations'), where('teacherId', '==', 't1'), where('schoolId', '==', 'A'))));
    await assertSucceeds(getDoc(doc(db('leadA'), 'observations', 'o1')));
    await assertFails(getDoc(doc(db('t2'), 'observations', 'o1')));
    await assertFails(getDoc(doc(db('mentorB'), 'observations', 'o1')));
    await assertFails(getDocs(query(collection(db('t2'), 'observations'), where('teacherId', '==', 't1'))));
  });
  test('only the observer corrects a record; nobody moves or deletes it', async () => {
    await assertFails(updateDoc(doc(db('t1'), 'observations', 'o1'), { scores: { TP1: '3' } }));
    await assertFails(updateDoc(doc(db('coord'), 'observations', 'o1'), { scores: { TP1: '3' } }));
    await assertFails(updateDoc(doc(db('mentorAB'), 'observations', 'o1'), { teacherId: 't2' }));
    await assertFails(deleteDoc(doc(db('mentorAB'), 'observations', 'o1')));
  });
});

describe('the activity log and sign-in history', () => {
  const entry = (by, at = serverTimestamp()) => ({ by, at, action: 'update', collection: 'classes', docId: 'c1' });
  test('anyone signed in adds entries in their own name with the server time', async () => {
    await assertSucceeds(addDoc(collection(db('t1'), 'activityLog'), entry('t1')));
    await assertSucceeds(addDoc(collection(db('gone'), 'activityLog'), entry('gone')));
    await assertSucceeds(addDoc(collection(db('t1'), 'signIns'), { uid: 't1', at: serverTimestamp(), platform: 'android' }));
  });
  test('an entry cannot name someone else or carry a made-up time', async () => {
    await assertFails(addDoc(collection(db('t1'), 'activityLog'), entry('t2')));
    await assertFails(addDoc(collection(db('t1'), 'activityLog'), entry('t1', Timestamp.fromDate(new Date('2020-01-01')))));
    await assertFails(addDoc(collection(db('t1'), 'activityLog'), { by: 't1', action: 'update' }));
    await assertFails(addDoc(collection(db('t1'), 'signIns'), { uid: 't2', at: serverTimestamp() }));
    await assertFails(addDoc(collection(anon(), 'activityLog'), entry('t1')));
  });
  test('only admins read the log, and nobody edits or deletes it', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'activityLog', 'e1'), { by: 't1', action: 'update' });
      await setDoc(doc(ctx.firestore(), 'signIns', 's1'), { uid: 't1' });
    });
    await assertFails(getDoc(doc(db('t1'), 'activityLog', 'e1')));
    await assertFails(getDocs(collection(db('coord'), 'activityLog')));
    await assertFails(getDocs(collection(db('coord'), 'signIns')));
    await assertSucceeds(getDocs(collection(adminDb('boss'), 'activityLog')));
    await assertSucceeds(getDocs(collection(adminDb('boss'), 'signIns')));
    await assertFails(updateDoc(doc(adminDb('boss'), 'activityLog', 'e1'), { by: 'x' }));
    await assertFails(deleteDoc(doc(adminDb('boss'), 'activityLog', 'e1')));
    await assertFails(deleteDoc(doc(db('t1'), 'signIns', 's1')));
  });
  test('the audit stamp rides along with the restricted updates', async () => {
    const audit = { updatedBy: 'x', updatedAt: serverTimestamp() };
    await assertSucceeds(updateDoc(doc(db('t1'), 'educators', 't1'), { phone: '0700', audit }));
    await assertSucceeds(updateDoc(doc(db('leadA'), 'lessonOffRequests', 'r1'), { status: 'approved', decidedBy: 'leadA', audit }));
    await assertSucceeds(updateDoc(doc(db('t1'), 'notifications', 'n1'), { read: true, audit }));
  });
  test('removing a comment marks it; the text cannot be edited', async () => {
    await assertSucceeds(updateDoc(doc(db('t1'), 'comments', 'k1'), { 'audit.deletedBy': 't1', 'audit.deletedAt': serverTimestamp() }));
    await assertFails(updateDoc(doc(db('t1'), 'comments', 'k1'), { text: 'changed' }));
    await assertFails(updateDoc(doc(db('mentorAB'), 'comments', 'k1'), { 'audit.deletedBy': 'mentorAB' }));
  });
  test('a teacher removes their own objective by marking it', async () => {
    await assertSucceeds(updateDoc(doc(db('t1'), 'objectives', 'x1'), { 'audit.deletedBy': 't1', 'audit.deletedAt': serverTimestamp() }));
    await assertFails(updateDoc(doc(db('t1'), 'objectives', 'x3'), { 'audit.deletedBy': 't1' }));
  });
});

describe('schools and students', () => {
  test('only a coordinator adds or edits schools', async () => {
    await assertSucceeds(setDoc(doc(db('coord'), 'schools', 'C'), { name: 'New', active: true }));
    await assertFails(setDoc(doc(db('mentorAB'), 'schools', 'D'), { name: 'No', active: true }));
    await assertFails(updateDoc(doc(db('t1'), 'schools', 'A'), { name: 'x' }));
  });
  test('a teacher reaches only the students of their school', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'students'), where('schoolId', '==', 'A'))));
    await assertFails(getDocs(query(collection(db('t1'), 'students'), where('schoolId', '==', 'B'))));
    await assertFails(getDocs(collection(db('t1'), 'students')));
    await assertFails(getDoc(doc(db('t1'), 'students', 'sB')));
    await assertSucceeds(setDoc(doc(db('t1'), 'students', 'new'), { schoolId: 'A', firstName: 'N' }));
    await assertFails(setDoc(doc(db('t1'), 'students', 'new2'), { schoolId: 'B', firstName: 'N' }));
    await assertFails(updateDoc(doc(db('t1'), 'students', 'sA'), { schoolId: 'B' }));
  });
  test('a coordinator reaches students of every school', async () => {
    await assertSucceeds(getDocs(query(collection(db('coord'), 'students'), where('schoolId', '==', 'B'))));
  });
});

describe('classes', () => {
  test('a teacher lists their own classes and nobody else\'s', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'classes'), where('teacherId', '==', 't1'))));
    await assertFails(getDocs(query(collection(db('t2'), 'classes'), where('teacherId', '==', 't1'))));
    await assertFails(getDoc(doc(db('t2'), 'classes', 'c1')), 'same school is not enough for a teacher');
    await assertFails(getDoc(doc(db('t3'), 'classes', 'c1')));
  });
  test('a class is created only for yourself, in your own school', async () => {
    await assertSucceeds(setDoc(doc(db('t1'), 'classes', 'n1'), { teacherId: 't1', schoolId: 'A' }));
    await assertFails(setDoc(doc(db('t1'), 'classes', 'n2'), { teacherId: 't2', schoolId: 'A' }));
    await assertFails(setDoc(doc(db('t1'), 'classes', 'n3'), { teacherId: 't1', schoolId: 'B' }));
    await assertFails(setDoc(doc(db('coord'), 'classes', 'n4'), { teacherId: 'coord', schoolId: 'A' }));
  });
  test('only the teacher edits a class, and cannot move it', async () => {
    await assertSucceeds(updateDoc(doc(db('t1'), 'classes', 'c1'), { termGoal: 'g' }));
    await assertFails(updateDoc(doc(db('t1'), 'classes', 'c1'), { teacherId: 't2' }));
    await assertFails(updateDoc(doc(db('t1'), 'classes', 'c1'), { schoolId: 'B' }));
    await assertFails(updateDoc(doc(db('leadA'), 'classes', 'c1'), { termGoal: 'x' }));
  });
  test('supervisors read classes of their schools only', async () => {
    await assertSucceeds(getDoc(doc(db('leadA'), 'classes', 'c1')));
    await assertSucceeds(getDocs(query(collection(db('leadA'), 'classes'), where('schoolId', '==', 'A'))));
    await assertFails(getDoc(doc(db('leadA'), 'classes', 'c3')));
    await assertFails(getDoc(doc(db('mentorB'), 'classes', 'c1')));
    await assertSucceeds(getDoc(doc(db('mentorAB'), 'classes', 'c3')));
    await assertSucceeds(getDoc(doc(db('coord'), 'classes', 'c3')));
  });
});

describe('what hangs off a class', () => {
  for (const col of ['groups', 'objectives', 'activities', 'assessments', 'progressNotes']) {
    test(`${col}: the app's query by class works for the teacher and supervisors only`, async () => {
      const q = (uid, classId) => getDocs(query(collection(db(uid), col), where('classId', '==', classId)));
      await assertSucceeds(q('t1', 'c1'));
      await assertSucceeds(q('leadA', 'c1'));
      await assertSucceeds(q('coord', 'c1'));
      await assertFails(q('t2', 'c1'));
      await assertFails(q('t3', 'c1'));
      await assertFails(q('mentorB', 'c1'));
      await assertFails(getDocs(collection(db('t1'), col)), 'an unfiltered read must be refused');
    });
    test(`${col}: only the teacher writes`, async () => {
      await assertSucceeds(setDoc(doc(db('t1'), col, 'new'), { classId: 'c1', text: 'n' }));
      await assertSucceeds(updateDoc(doc(db('t1'), col, 'x1'), { text: 'changed' }));
      await assertFails(updateDoc(doc(db('t1'), col, 'x1'), { classId: 'c3' }));
      await assertFails(setDoc(doc(db('t1'), col, 'bad'), { classId: 'c3', text: 'n' }));
      await assertFails(setDoc(doc(db('leadA'), col, 'bad2'), { classId: 'c1', text: 'n' }));
      await assertFails(updateDoc(doc(db('t2'), col, 'x1'), { text: 'hack' }));
    });
  }
  test('groups, objectives and activities can be deleted by the teacher; records cannot', async () => {
    for (const col of ['groups', 'objectives', 'activities']) {
      await assertFails(deleteDoc(doc(db('t2'), col, 'x1')));
      await assertSucceeds(deleteDoc(doc(db('t1'), col, 'x1')));
    }
    for (const col of ['assessments', 'progressNotes']) {
      await assertFails(deleteDoc(doc(db('t1'), col, 'x1')));
    }
  });
  test('attendance: a supervisor may cover, and must sign with their own name', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'studentAttendance'), where('classId', '==', 'c1'))));
    await assertSucceeds(setDoc(doc(db('t1'), 'studentAttendance', 'a2'), { classId: 'c1', studentId: 'sA', recordedBy: 't1' }));
    await assertSucceeds(setDoc(doc(db('leadA'), 'studentAttendance', 'a3'), { classId: 'c1', studentId: 'sA', recordedBy: 'leadA' }));
    await assertFails(setDoc(doc(db('leadA'), 'studentAttendance', 'a4'), { classId: 'c1', studentId: 'sA', recordedBy: 't1' }));
    await assertFails(setDoc(doc(db('t2'), 'studentAttendance', 'a5'), { classId: 'c1', studentId: 'sA', recordedBy: 't2' }));
    await assertFails(setDoc(doc(db('mentorB'), 'studentAttendance', 'a6'), { classId: 'c1', studentId: 'sA', recordedBy: 'mentorB' }));
    await assertFails(deleteDoc(doc(db('t1'), 'studentAttendance', 'a1')));
  });
});

describe('an educator\'s own records', () => {
  test('hours: yours to write; your supervisors can read them', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'teacherAttendance'), where('educatorId', '==', 't1'))));
    await assertSucceeds(setDoc(doc(db('t1'), 'teacherAttendance', 'h2'), { classId: 'c1', educatorId: 't1' }));
    await assertFails(setDoc(doc(db('t2'), 'teacherAttendance', 'h3'), { classId: 'c1', educatorId: 't1' }));
    await assertSucceeds(getDoc(doc(db('leadA'), 'teacherAttendance', 'h1')));
    await assertFails(getDoc(doc(db('t2'), 'teacherAttendance', 'h1')));
    await assertFails(updateDoc(doc(db('leadA'), 'teacherAttendance', 'h1'), { clockOut: 'x' }));
  });
  test('lesson off: you apply; a supervisor of your school decides; not you', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'lessonOffRequests'), where('educatorId', '==', 't1'))));
    await assertSucceeds(setDoc(doc(db('t1'), 'lessonOffRequests', 'r2'), { educatorId: 't1', educatorRole: 'teacher', schoolId: 'A', status: 'pending' }));
    await assertFails(setDoc(doc(db('t1'), 'lessonOffRequests', 'r3'), { educatorId: 't1', educatorRole: 'teacher', schoolId: 'A', status: 'approved' }));
    await assertFails(setDoc(doc(db('t1'), 'lessonOffRequests', 'r4'), { educatorId: 't2', educatorRole: 'teacher', schoolId: 'A', status: 'pending' }));
    await assertFails(updateDoc(doc(db('t1'), 'lessonOffRequests', 'r1'), { status: 'approved' }));
    await assertFails(updateDoc(doc(db('mentorB'), 'lessonOffRequests', 'r1'), { status: 'approved' }));
    await assertFails(updateDoc(doc(db('leadA'), 'lessonOffRequests', 'r1'), { status: 'approved', reason: 'edited' }));
    await assertSucceeds(updateDoc(doc(db('leadA'), 'lessonOffRequests', 'r1'), { status: 'approved', decidedBy: 'leadA' }));
    await assertFails(updateDoc(doc(db('leadA'), 'lessonOffRequests', 'rLead'), { status: 'approved' }), 'nobody approves their own request');
    await assertFails(getDoc(doc(db('t2'), 'lessonOffRequests', 'r1')));
  });
  test('lesson off: a mentor cannot pass as a teacher, and only a coordinator decides theirs', async () => {
    await assertFails(setDoc(doc(db('mentorAB'), 'lessonOffRequests', 'fake'), { educatorId: 'mentorAB', educatorRole: 'teacher', schoolId: 'A', status: 'pending' }));
    await assertSucceeds(setDoc(doc(db('mentorAB'), 'lessonOffRequests', 'real'), { educatorId: 'mentorAB', educatorRole: 'mentor', schoolId: 'A', status: 'pending' }));
    await assertFails(updateDoc(doc(db('leadA'), 'lessonOffRequests', 'rMentor'), { status: 'approved' }));
    await assertSucceeds(updateDoc(doc(db('coord'), 'lessonOffRequests', 'rMentor'), { status: 'approved', decidedBy: 'coord' }));
  });
  test('lesson off: supervisors list requests by school; a coordinator can list them all', async () => {
    await assertSucceeds(getDocs(query(collection(db('leadA'), 'lessonOffRequests'), where('schoolId', '==', 'A'))));
    await assertFails(getDocs(query(collection(db('mentorB'), 'lessonOffRequests'), where('schoolId', '==', 'A'))));
    await assertFails(getDocs(query(collection(db('t1'), 'lessonOffRequests'), where('schoolId', '==', 'A'))));
    await assertSucceeds(getDocs(collection(db('coord'), 'lessonOffRequests')));
  });
  test('a supervisor can notify teachers but cannot forge the sender', async () => {
    await assertSucceeds(setDoc(doc(db('leadA'), 'notifications', 'n9'), { recipientId: 't1', senderId: 'leadA', read: false }));
    await assertFails(setDoc(doc(db('leadA'), 'notifications', 'n10'), { recipientId: 't1', senderId: 'coord', read: false }));
  });
});

describe('comments and notifications', () => {
  test('comments follow the class: readable and writable by those who can see it', async () => {
    const q = (uid) => getDocs(query(collection(db(uid), 'comments'),
      where('classId', '==', 'c1'), where('targetId', '==', 'c1_w1')));
    await assertSucceeds(q('t1'));
    await assertSucceeds(q('mentorAB'));
    await assertFails(q('t2'));
    await assertSucceeds(setDoc(doc(db('mentorAB'), 'comments', 'k2'), { classId: 'c1', targetId: 'c1_w1', authorId: 'mentorAB', text: 'ok' }));
    await assertFails(setDoc(doc(db('mentorAB'), 'comments', 'k3'), { classId: 'c1', targetId: 'c1_w1', authorId: 't1', text: 'forged' }));
    await assertFails(setDoc(doc(db('t2'), 'comments', 'k4'), { classId: 'c1', targetId: 'c1_w1', authorId: 't2', text: 'no' }));
    await assertFails(updateDoc(doc(db('t1'), 'comments', 'k1'), { text: 'edited' }));
    await assertFails(deleteDoc(doc(db('mentorAB'), 'comments', 'k1')));
    await assertSucceeds(deleteDoc(doc(db('t1'), 'comments', 'k1')));
  });
  test('notifications: only the recipient reads; they can only mark them read', async () => {
    await assertSucceeds(getDocs(query(collection(db('t1'), 'notifications'), where('recipientId', '==', 't1'))));
    await assertFails(getDocs(query(collection(db('t2'), 'notifications'), where('recipientId', '==', 't1'))));
    await assertSucceeds(updateDoc(doc(db('t1'), 'notifications', 'n1'), { read: true }));
    await assertFails(updateDoc(doc(db('t1'), 'notifications', 'n1'), { body: 'changed' }));
    await assertSucceeds(setDoc(doc(db('t1'), 'notifications', 'n2'), { recipientId: 'mentorAB', senderId: 't1', read: false }));
    await assertFails(setDoc(doc(db('t1'), 'notifications', 'n3'), { recipientId: 'mentorAB', senderId: 'coord', read: false }));
    await assertFails(setDoc(doc(db('gone'), 'notifications', 'n4'), { recipientId: 't1', senderId: 'gone', read: false }));
  });
});
