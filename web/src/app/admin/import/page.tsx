"use client";
import { useState } from "react";
import { api } from "@/lib/firebase";

const kinds = {
  schools: {
    label: "Schools",
    columns: ["name", "tscCode", "phone", "zone", "subCounty", "county"],
    sample: "name,tscCode,phone,zone,subCounty,county\nKodiaga,1234,0700000000,30,Kisumu West,Kisumu",
    help: "Only name is required.",
  },
  educators: {
    label: "Educators",
    columns: ["firstName", "lastName", "username", "password", "role", "schools", "email", "phone"],
    sample:
      "firstName,lastName,username,password,role,schools,email,phone\nJane,Mood,janemood,temporary-1,Teacher,Kodiaga,,\nAkinyi,Ochieng,akinyiochieng,temporary-2,Mentor,Kodiaga;Okore,,",
    help: "role is Teacher, Lead teacher, Mentor or Program coordinator. schools holds school names exactly as they appear under Schools; separate several with a semicolon. The password is temporary and at least 8 characters.",
  },
  students: {
    label: "Learners",
    columns: ["school", "firstName", "middleName", "lastName", "sex", "yearFirstEnrolled"],
    sample: "school,firstName,middleName,lastName,sex,yearFirstEnrolled\nKodiaga,Jane,Achieng,Doe,F,2026\nKodiaga,John,,Smith,M,2025",
    help: "Each row is registered and given a learner ID. school is the school's name and must already have its school code. sex is F or M. middleName and yearFirstEnrolled may be left empty. A learner already registered at that school under the same name is skipped and reported.",
  },
} as const;
type Kind = keyof typeof kinds;
type Result = { row: number; ok: boolean; message: string };

/** Reads comma-separated text, honouring "quoted, values". */
function parseCsv(text: string): string[][] {
  const rows: string[][] = [];
  let row: string[] = [];
  let cell = "";
  let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') {
        cell += '"';
        i++;
      } else if (c === '"') quoted = false;
      else cell += c;
    } else if (c === '"') quoted = true;
    else if (c === "," || c === "\t") {
      row.push(cell);
      cell = "";
    } else if (c === "\n" || c === "\r") {
      if (c === "\r" && text[i + 1] === "\n") i++;
      row.push(cell);
      cell = "";
      if (row.some((x) => x.trim())) rows.push(row);
      row = [];
    } else cell += c;
  }
  row.push(cell);
  if (row.some((x) => x.trim())) rows.push(row);
  return rows;
}

export default function Import() {
  const [kind, setKind] = useState<Kind>("schools");
  const [text, setText] = useState("");
  const [error, setError] = useState("");
  const [results, setResults] = useState<Result[] | null>(null);
  const [busy, setBusy] = useState(false);
  const k = kinds[kind];

  async function run() {
    setError("");
    setResults(null);
    const rows = parseCsv(text);
    if (rows.length < 2) return setError("Paste a header line and at least one row.");
    const header = rows[0].map((h) => h.trim());
    const unknown = header.filter((h) => !(k.columns as readonly string[]).includes(h));
    if (unknown.length) {
      return setError(`Unknown column: ${unknown.join(", ")}. Use: ${k.columns.join(", ")}.`);
    }
    const data = rows.slice(1).map((r) =>
      Object.fromEntries(header.map((h, i) => [h, (r[i] ?? "").trim()])),
    );
    setBusy(true);
    try {
      setResults((await api<{ results: Result[] }>("import", { kind, rows: data })).results);
    } catch (e) {
      setError((e as Error).message);
    }
    setBusy(false);
  }

  const failed = results?.filter((r) => !r.ok) ?? [];
  return (
    <>
      <div className="head">
        <div className="grow">
          <h1>Import</h1>
          <p className="muted">
            Add many records at once. Copy the rows from a spreadsheet, or open a
            .csv file. The first line names the columns.
          </p>
        </div>
      </div>
      <div className="card">
        <label className="field" style={{ maxWidth: 260 }}>
          <span>What are you importing?</span>
          <select
            value={kind}
            onChange={(e) => {
              setKind(e.target.value as Kind);
              setResults(null);
              setError("");
            }}
          >
            {Object.entries(kinds).map(([id, v]) => (
              <option key={id} value={id}>
                {v.label}
              </option>
            ))}
          </select>
        </label>
        <p className="small">
          <b>Columns:</b> {k.columns.join(", ")}
          <br />
          <span className="muted">{k.help}</span>
        </p>
        <p className="row-actions">
          <button className="btn ghost sm" onClick={() => setText(k.sample)}>
            Show an example
          </button>
          <label className="btn ghost sm" style={{ cursor: "pointer" }}>
            Open a .csv file
            <input
              type="file"
              accept=".csv,text/csv,text/plain"
              hidden
              onChange={async (e) => {
                const f = e.target.files?.[0];
                if (f) setText(await f.text());
                e.target.value = "";
              }}
            />
          </label>
        </p>
        <textarea
          value={text}
          onChange={(e) => setText(e.target.value)}
          placeholder={k.sample}
          aria-label="Rows to import"
        />
        {error && <p className="error" style={{ marginTop: 12 }}>{error}</p>}
        <p style={{ marginTop: 12, marginBottom: 0 }}>
          <button className="btn" disabled={busy || !text.trim()} onClick={run}>
            {busy ? "Importing…" : `Import ${k.label.toLowerCase()}`}
          </button>
        </p>
      </div>
      {results && (
        <div className="card" style={{ marginTop: 20 }}>
          <h2>
            {results.length - failed.length} added, {failed.length} not added
          </h2>
          {failed.length > 0 && (
            <p className="muted">
              Rows that were not added are listed first. Fix them and import
              only those rows again; the others are already saved.
            </p>
          )}
          <table>
            <tbody>
              {[...failed, ...results.filter((r) => r.ok)].map((r) => (
                <tr key={r.row}>
                  <td style={{ width: 90 }}>Row {r.row}</td>
                  <td className={r.ok ? "ok" : "error"}>{r.message}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}
