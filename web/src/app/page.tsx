import { redirect } from "next/navigation";

// The site's front door is the app itself, the same one educators have on
// their phones. The admin pages live under /admin.
export default function Home() {
  redirect("/app");
}
