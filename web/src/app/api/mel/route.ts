// The M&E dashboard's data. Read-only, for people with the `mel` claim (the
// MEL Lead) or the `admin` claim. It gathers every school's records on the
// server, so a MEL Lead needs no position at any school to see the whole
// programme, and cannot change anything.
import { adminAuth, adminDb } from "@/lib/server";
import { buildDashboard } from "@/lib/mel";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const live = (d: FirebaseFirestore.QueryDocumentSnapshot) => d.data().audit?.deletedBy == null;
const docs = async (name: string) =>
  (await adminDb().collection(name).limit(20000).get()).docs.filter(live).map((d) => ({ ...d.data(), id: d.id }));

export async function POST(request: Request) {
  const header = request.headers.get("authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  let claims: Record<string, unknown>;
  try {
    claims = await adminAuth().verifyIdToken(token, true);
  } catch {
    return Response.json({ error: "Sign in first." }, { status: 401 });
  }
  if (claims.admin !== true && claims.mel !== true) {
    return Response.json({ error: "You do not have M&E access." }, { status: 403 });
  }
  try {
    const body = (await request.json().catch(() => ({}))) as { cycle?: string };
    const cycles = (await docs("cycles"))
      .map((c) => {
        const d = c as { id: string; startDate?: string; endDate?: string };
        return { id: d.id, startDate: d.startDate ?? "", endDate: d.endDate ?? "" };
      })
      .sort((a, b) => a.startDate.localeCompare(b.startDate));
    const today = new Date().toISOString().slice(0, 10);
    const cycle =
      cycles.find((c) => c.id === body.cycle)?.id ??
      cycles.find((c) => c.startDate <= today && today <= c.endDate)?.id ??
      cycles[cycles.length - 1]?.id ??
      "";
    const [schools, students, results, observations, educators] = await Promise.all([
      docs("schools"),
      docs("students"),
      docs("cycleResults"),
      docs("observations"),
      docs("educators"),
    ]);
    return Response.json(
      buildDashboard({ cycle, cycles, schools, students, results, observations, educators }),
    );
  } catch (e) {
    console.error("mel dashboard failed", e);
    return Response.json({ error: "The dashboard could not be worked out. Try again." }, { status: 500 });
  }
}
