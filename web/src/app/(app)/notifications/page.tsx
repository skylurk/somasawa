"use client";
import { useEffect } from "react";
import { useApp } from "@/components/app-shell";
import { patch } from "@/lib/db";

export default function Notifications() {
  const { notifications } = useApp();
  const unread = notifications.filter((n) => !n.read);

  // Opening the page counts as reading them, as in the phone app.
  const unreadIds = unread.map((n) => n.id).join(",");
  useEffect(() => {
    if (!unreadIds) return;
    const timer = setTimeout(() => {
      unreadIds.split(",").forEach((id) => patch("notifications", id, { read: true }).catch(() => {}));
    }, 2500);
    return () => clearTimeout(timer);
  }, [unreadIds]);

  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Notifications</h1>
          <p className="muted">
            {unread.length ? `${unread.length} new` : "You are up to date."}
          </p>
        </div>
      </div>
      {notifications.map((n) => (
        <div className="card note" key={n.id}>
          {!n.read && <span className="dot" aria-label="New" />}
          <div>
            <b>{n.title}</b>
            <div>{n.body}</div>
            <div className="muted small">
              {new Date(n.createdAt).toLocaleString(undefined, { dateStyle: "medium", timeStyle: "short" })}
            </div>
          </div>
        </div>
      ))}
      {!notifications.length && (
        <div className="card muted">No notifications yet.</div>
      )}
    </>
  );
}
