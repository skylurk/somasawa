"use client";
// Home: today's to-do list. Mirrors the phone app's Home screen
// (new_app/lib/features/home/home_screen.dart).
import { useEffect, useMemo, useState } from "react";
import { classic, useApp } from "@/components/app-shell";
import { dayIso, dayKey, localIso, sameDay, save, watch, type Rec } from "@/lib/db";

const SUBJECT: Record<string, string> = { literacy: "Literacy", numeracy: "Numeracy" };
const SESSION: Record<string, string> = { morning: "AM", afternoon: "PM" };
const classTitle = (c: Rec) =>
  `Term ${c.term}, ${c.year} - ${SUBJECT[c.subject] ?? c.subject} (${SESSION[c.session] ?? c.session})`.toUpperCase();
const time = (iso: string) =>
  new Date(iso).toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" });

export default function Home() {
  const { me, notifications } = useApp();
  const [classes, setClasses] = useState<Rec[] | null>(null);
  const [chosen, setChosen] = useState("");
  const [hours, setHours] = useState<Rec[]>([]);
  const [attendance, setAttendance] = useState<Rec[]>([]);
  const [requests, setRequests] = useState<Rec[]>([]);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  // The day is read once per visit; reopening the page starts a new day.
  const [now] = useState(() => new Date());

  useEffect(() => {
    const stops = [
      watch("classes", [["teacherId", "==", me.id]], (rows) =>
        setClasses(
          rows
            .filter((c) => !c.archived)
            .sort((a, b) => String(b.startDate).localeCompare(String(a.startDate))),
        ),
        setError,
      ),
      watch("teacherAttendance", [["educatorId", "==", me.id]], setHours),
      watch("lessonOffRequests", [["educatorId", "==", me.id]], setRequests),
    ];
    return () => stops.forEach((s) => s());
  }, [me.id]);

  const current = useMemo(
    () => classes?.find((c) => c.id === chosen) ?? classes?.[0] ?? null,
    [classes, chosen],
  );
  const classId = current?.id as string | undefined;
  useEffect(() => {
    if (!classId) return;
    return watch("studentAttendance", [["classId", "==", classId]], setAttendance);
  }, [classId]);

  const today = hours.find((h) => h.classId === classId && sameDay(h.date, now));
  const marked = attendance.filter((a) => a.classId === classId && sameDay(a.date, now));
  const present = marked.filter((a) => a.status === "present").length;
  const thisMonth = requests.filter((r) => {
    const d = new Date(r.createdAt);
    return d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth();
  }).length;
  const unread = notifications.filter((n) => !n.read).length;
  const hour = now.getHours();
  const greeting = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening";

  async function clock(out: boolean) {
    if (!current) return;
    setBusy(true);
    setError("");
    try {
      const at = new Date();
      if (out && today) {
        await save("teacherAttendance", today.id, {
          educatorId: today.educatorId,
          classId: today.classId,
          date: today.date,
          clockIn: today.clockIn,
          clockOut: localIso(at),
          latitude: today.latitude ?? null,
          longitude: today.longitude ?? null,
        }, today);
      } else if (!today?.clockIn) {
        // One record per educator, class and day, with the id the phone app uses.
        const id = `${current.id}_${dayKey(at)}_${me.id}`;
        await save("teacherAttendance", id, {
          educatorId: me.id,
          classId: current.id,
          date: dayIso(at),
          clockIn: localIso(at),
          clockOut: null,
          latitude: null,
          longitude: null,
        });
      }
    } catch {
      setError("That could not be saved. Check your connection and try again.");
    }
    setBusy(false);
  }

  return (
    <>
      <div className="banner">
        <div className="banner-top">
          <div>
            <div className="hello">{greeting},</div>
            <div className="name">{me.firstName}</div>
          </div>
          {unread > 0 && (
            <a className="pill" href="/notifications">
              {unread} new notification{unread === 1 ? "" : "s"}
            </a>
          )}
        </div>
        <div className="class-card">
          {classes === null ? (
            <span className="muted">Loading your classes…</span>
          ) : current ? (
            <>
              <div>
                <b>{classTitle(current)}</b>
                <div className="muted small">{(current.levels as string[] | undefined)?.join(", ")}</div>
              </div>
              {classes.length > 1 && (
                <select value={current.id} onChange={(e) => setChosen(e.target.value)} aria-label="Switch class" style={{ width: 220 }}>
                  {classes.map((c) => (
                    <option key={c.id} value={c.id}>
                      {classTitle(c)}
                    </option>
                  ))}
                </select>
              )}
            </>
          ) : (
            <b>NO CLASS</b>
          )}
        </div>
      </div>

      <div className="head" style={{ marginTop: 24, marginBottom: 12 }}>
        <h2 className="grow" style={{ margin: 0 }}>
          To do list
        </h2>
        <span className="muted small" style={{ letterSpacing: ".06em" }}>
          {now.toLocaleDateString(undefined, { month: "long", day: "numeric", year: "numeric" }).toUpperCase()}
        </span>
      </div>
      {error && <p className="error">{error}</p>}

      {classes !== null && !current && (
        <div className="card">
          <p>No class set for this term.</p>
          <a className="btn" href={classic("/curriculum")}>
            Set up a new class
          </a>
        </div>
      )}

      {current && (
        <div className="todo">
          <div className="card">
            <h3>Log hours</h3>
            <p className="muted" data-testid="hours-status">
              {!today?.clockIn
                ? "You have not clocked in yet."
                : today.clockOut
                  ? `Clocked in ${time(today.clockIn)}, out ${time(today.clockOut)}.`
                  : `Clocked in at ${time(today.clockIn)}.`}
            </p>
            {!today?.clockIn && (
              <button className="btn wide" disabled={busy} onClick={() => clock(false)}>
                Clock in now
              </button>
            )}
            {today?.clockIn && !today.clockOut && (
              <button className="btn wide" disabled={busy} onClick={() => clock(true)}>
                Clock out
              </button>
            )}
          </div>
          <div className="card">
            <h3>Take attendance</h3>
            <p className="muted" data-testid="attendance-status">
              {marked.length
                ? `Recorded: ${present} of ${marked.length} students present.`
                : "You have not recorded attendance."}
            </p>
            <a className="btn ghost wide" href={classic("/home")}>
              {marked.length ? "Correct attendance" : "Record attendance"}
            </a>
          </div>
        </div>
      )}

      <h2 style={{ marginTop: 28 }}>Request for lesson off</h2>
      <div className="card row-card">
        <div>
          <b>Apply for a lesson off</b>
          <div className="muted small">
            <b>{thisMonth}</b> request{thisMonth === 1 ? "" : "s"} this month
          </div>
        </div>
        <a className="btn ghost" href={classic("/home")}>
          Open
        </a>
      </div>

      <p className="muted small" style={{ marginTop: 28 }}>
        Agenda, Curriculum, Students, attendance and lesson-off requests still
        open in the earlier version of the site while they are rebuilt here.
      </p>
    </>
  );
}
