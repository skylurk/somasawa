"use client";
// Reading and saving the app's records from a browser.
//
// This mirrors the phone app's storage layer (new_app/lib/data/firebase_backend.dart
// and audit.dart) so both write records the same way:
//  - every saved record carries an `audit` field (who created and last
//    changed it, with the server's time);
//  - every change adds an entry to `activityLog`;
//  - "removed" records are marked, not erased, and hidden when reading.
// The security rules decide what each person may read and write.
import {
  collection,
  doc,
  onSnapshot,
  query,
  serverTimestamp,
  where,
  writeBatch,
  type DocumentData,
  type WhereFilterOp,
} from "firebase/firestore";
import { auth, db } from "./firebase";

export type Rec = DocumentData & { id: string };

/** A time as the phone app writes it: local, without a zone. */
export function localIso(d: Date) {
  const p = (n: number, w = 2) => String(n).padStart(w, "0");
  return (
    `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}` +
    `T${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}.${p(d.getMilliseconds(), 3)}`
  );
}
/** Midnight of that day, as the phone app writes a date. */
export const dayIso = (d: Date) =>
  localIso(new Date(d.getFullYear(), d.getMonth(), d.getDate()));
/** The phone app's key for a day, used inside record ids. */
export const dayKey = (d: Date) =>
  `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
export const sameDay = (iso: string | null | undefined, d: Date) =>
  !!iso && dayKey(new Date(iso)) === dayKey(d);

const removed = (data: DocumentData) => data.audit?.deletedBy != null;

/** Live contents of a collection, filtered. Returns the unsubscribe function. */
export function watch(
  name: string,
  filters: [string, WhereFilterOp, unknown][],
  onData: (rows: Rec[]) => void,
  onError?: (message: string) => void,
) {
  const q = query(collection(db, name), ...filters.map(([f, op, v]) => where(f, op, v)));
  return onSnapshot(
    q,
    (snap) =>
      onData(
        snap.docs
          .filter((d) => !removed(d.data()))
          .map((d) => ({ ...d.data(), id: d.id })),
      ),
    (e) => onError?.(e.message),
  );
}

function entry(action: string, name: string, id: string, data?: DocumentData) {
  return {
    at: serverTimestamp(),
    deviceAt: localIso(new Date()),
    by: auth.currentUser?.uid ?? null,
    platform: "web",
    action,
    collection: name,
    docId: id,
    ...(data?.schoolId ? { schoolId: data.schoolId } : {}),
    ...(data?.classId ? { classId: data.classId } : {}),
    ...(data ? { data } : {}),
  };
}

/**
 * Saves a whole record. Pass the record as last read in [previous] when it
 * already exists, so its creation stamp is kept and the log says "update".
 */
export async function save(
  name: string,
  id: string,
  data: DocumentData,
  previous?: Rec | null,
) {
  const uid = auth.currentUser?.uid ?? null;
  const was = previous?.audit;
  const isNew = !was?.createdBy && !was?.createdAt;
  const saved = { ...data, id };
  const batch = writeBatch(db);
  batch.set(doc(db, name, id), {
    ...saved,
    audit: {
      createdAt: isNew ? serverTimestamp() : was.createdAt,
      createdBy: isNew ? uid : was.createdBy,
      updatedAt: serverTimestamp(),
      updatedBy: uid,
      deviceAt: localIso(new Date()),
    },
  });
  batch.set(doc(collection(db, "activityLog")), entry(previous ? "update" : "create", name, id, saved));
  await batch.commit();
}

/** Changes some fields of an existing record. */
export async function patch(name: string, id: string, fields: DocumentData) {
  const batch = writeBatch(db);
  batch.update(doc(db, name, id), {
    ...fields,
    "audit.updatedAt": serverTimestamp(),
    "audit.updatedBy": auth.currentUser?.uid ?? null,
    "audit.deviceAt": localIso(new Date()),
  });
  batch.set(doc(collection(db, "activityLog")), entry("update", name, id, fields));
  await batch.commit();
}
