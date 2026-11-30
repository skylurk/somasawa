// Records a sign-in made on the website, for the admin's Activity page.
// Anyone signed in may call it, for themselves only: the person is taken
// from their verified sign-in token, never from the request body.
import { FieldValue } from "firebase-admin/firestore";
import { adminAuth, adminDb } from "@/lib/server";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(request: Request) {
  const header = request.headers.get("authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  try {
    const decoded = await adminAuth().verifyIdToken(token);
    await adminDb().collection("signIns").add({
      uid: decoded.uid,
      at: FieldValue.serverTimestamp(),
      platform: "web",
    });
    return Response.json({});
  } catch {
    return Response.json({ error: "Sign in first." }, { status: 401 });
  }
}
