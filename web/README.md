# SomaSawa on the web

One site with two parts:

| Address | What | Who |
| --- | --- | --- |
| `/` | Sign-in page, laid out for a computer screen | Everyone |
| `/home`, `/notifications`, `/profile` | The educator pages, rebuilt as ordinary web pages (`src/app/(app)/`). Home shows the class, clock in and out, attendance status and lesson-off count | Every educator |
| `/app` | The earlier browser version: the phone app compiled for the web. Slower to start. Still used for Agenda, Curriculum, Students, recording attendance, lesson-off requests and the supervisor menus until those are rebuilt (stages 2 to 4) | Every educator |
| `/admin` | Admin dashboard (this Next.js project), with its own sidebar and top bar | People with admin access |

There is one sign-in page. A signed-out visitor to `/app` or `/admin` is sent to `/`, and after signing in goes to `/home`, or to `/admin` if that is where they were headed. An admin with no educator position goes straight to `/admin`. Admins switch between the two from the account menu (the avatar, top right).

Both use the same Firebase project and the same sign-in. Signing in on one part signs you in on the other.

## Access: position and admin are separate

- **Position** (teacher, lead teacher, mentor, program coordinator) is stored in the person's `educators/{uid}` record and decides what they see in the app.
- **Admin** is a sign-in claim (`admin: true`), set only by this site's server. Only an admin can make, change or remove a program coordinator, give or remove admin access, and reset someone's password.
- A person can be an admin, a coordinator, both or neither. An admin with no position signs in at `/admin` only.

In the app, a coordinator without admin access cannot choose "Program coordinator" as a position and cannot edit a coordinator's account. The security rules (`../new_app/firebase/firestore.rules`) enforce the same thing.

## What the admin dashboard does

- **People**: create accounts, edit name, contact details, position and schools, make or remove admin, reset a password (signs the person out and makes them choose a new one), inactivate and reactivate.
- **Schools**: add, edit, inactivate, reactivate.
- **Learners**: the learner register from the MLE tools (T3). Each learner is registered once and given a permanent ID, `SS-<school code>-<serial>`, for example `SS-010201-02-0001`. The school code (`CCSCZZ-SS`) comes from four numbers set on the school. IDs are issued only by the server, one at a time in a transaction, so they cannot collide. A transfer changes the current school and keeps the ID. A learner added in the phone app has no ID until one is given here. The list downloads as a spreadsheet for printing onto assessment sheets.
- **Activity**: every change made in the app or the dashboard (who, when, what, from where, with the saved record), and every sign-in. Filter by person or kind of record. The People page also shows each person's last sign-in.
- **Import**: paste rows from a spreadsheet or open a `.csv` file to add schools, educators or learners in bulk. Rows that fail are reported by line; the rest are saved.
- **Avatar menu** in the navbar: Profile, Admin dashboard (admins only), Sign out.

Every admin action goes through one server endpoint, `src/app/api/admin/route.ts`, which checks the caller's admin claim on every request.

## Rebuilding the educator pages

The compiled phone app at `/app` takes several seconds to start in a browser, so its screens are being rewritten here page by page.

- `src/lib/db.ts` is the browser's storage layer. It writes records exactly as the phone app does (same field names, same local-time format, same record ids) and adds the same `audit` stamps and `activityLog` entries. Use `watch`, `save` and `patch` from it; do not write to Firestore directly.
- `src/components/app-shell.tsx` holds the signed-in educator, the sidebar and top bar, and the forced password change for temporary passwords.
- Links to pages not rebuilt yet use `classic("/path")`, which opens the compiled app at that screen. Replace them as each page is rebuilt.
- To try it against the local emulators instead of live data: start the emulators (`cd ../new_app/firebase && npm run emulators -- --project somasawa`), seed them (`node seed_emulator.mjs`), then `NEXT_PUBLIC_EMULATORS=1 FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 npm run dev`.

Done: stage 1 (frame, Home, notifications, profile). To do: stage 2 teaching (class set-up, curriculum, agenda, attendance), stage 3 students, stage 4 supervising.

## Layout

| Path | Contents |
| --- | --- |
| `src/app/admin/` | Pages: dashboard, `educators` (People), `schools`, `import`, `profile`; `layout.tsx` holds sign-in and the admin gate |
| `src/app/api/admin/route.ts` | The admin server |
| `src/lib/shared.ts` | Types and rules shared by browser and server |
| `src/lib/firebase.ts` | Browser sign-in and the `api()` helper |
| `src/lib/server.ts` | Firebase Admin SDK set-up (server only) |
| `src/components/` | Navbar and the signed-in session |
| `public/app/` | The built browser app, copied from `../new_app/build/web` |
| `scripts/` | `set-admin.mjs`, `publish-rules.mjs`, `api-test.mjs` |
| `secrets/` | The service account key. Ignored by git and by Vercel uploads |

## Running it here

```bash
npm install
npm run dev          # http://localhost:3000
```

Needs `.env.local` with `FIREBASE_SERVICE_ACCOUNT_FILE=<path to the key file>`. The key is `secrets/somasawa-service-account.json`.

**The service account key gives full access to the project.** Keep it out of git, chat and email. If it leaks, delete it in Google Cloud console (IAM, Service accounts, Keys) and make a new one.

After changing the phone app, rebuild its browser version into this site:

```bash
npm run sync-app
```

## Scripts

```bash
node scripts/set-admin.mjs <login email>        # give admin access (first admin, or lock-out)
node scripts/set-admin.mjs <login email> off    # remove it
node scripts/publish-rules.mjs                  # publish ../new_app/firebase/firestore.rules and confirm
```

Testing the admin server, against local emulators only (it refuses to run otherwise):

```bash
# terminal 1
cd ../new_app/firebase && npm run emulators -- --project somasawa
# terminal 2
npm run build
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 npx next start -p 3100
# terminal 3
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 node scripts/api-test.mjs
```

## Deploying to Vercel

Deployed at https://app.sawaafrica.org (also https://somasawa.vercel.app) as the Vercel project `somasawa`, connected to the GitHub repository `skylurk/somasawa` with root directory `web`. Every push to `main` redeploys. To set it up again from scratch:

1. `npm run sync-app` so `public/app` holds the current app.
2. `npx vercel` from this folder and sign in. `.vercelignore` keeps `secrets/` and `.env*` from being uploaded.
3. In the Vercel project, Settings, Environment Variables, add `FIREBASE_SERVICE_ACCOUNT` with the whole contents of the key file (plain JSON or base64), for Production. Mark it Sensitive.
4. `npx vercel --prod`.
5. In Firebase console, Authentication, Settings, Authorized domains, add the Vercel domain (and any custom domain). Sign-in fails on a domain that is not listed.

## Start-up speed

The browser app is about 3.5 MB to download the first time (its code, a rendering engine and the typeface). To keep that from being felt on every visit:

- `next.config.ts` sets cache headers on `/app` files, so a browser reuses its copy and checks for a newer one in the background. A new release therefore appears on the visit after it is published.
- The sign-in page prefetches the app's files while the person types.
- The app is built with `--no-web-resources-cdn` and bundles Roboto, so nothing is fetched from Google at start-up.
- Flutter's service worker is not used (`../new_app/web/flutter_bootstrap.js`); `web/index.html` removes one left by earlier versions and shows a splash until the first frame.

## A pinned dependency

`package.json` has `"overrides": {"jwks-rsa": "3.2.0"}`. The Firebase Admin SDK's newer copy of that package loads an ES-module-only library with `require()`, which fails on Vercel ("ERR_REQUIRE_ESM" in the runtime log) and takes the whole admin server down. Remove the override only after checking `/api/admin` on a preview deployment.

## M&E dashboard and M&E access

`/admin/mel` shows the whole programme for one cycle: learners registered, coverage, progression in literacy and numeracy, learners needing action, lessons meeting the practice standard, teachers observed, and data still to complete. Below that, one row per school (those needing most attention first; click a school for its learners needing action) and three downloads: learner results, observations, and the school summary.

- **Access.** A separate sign-in claim, `mel: true`, given on the People page ("Give M&E"). It is read-only and independent of position and of admin: a person can hold any mix. Admins see the dashboard too. Someone with M&E access and no position lands on the dashboard after signing in.
- **How it works.** `src/app/api/mel/route.ts` checks the claim, reads every school's records on the server and passes them to `buildDashboard` in `src/lib/mel.ts`, which reuses the tracker rules. Nothing is written. Because the server gathers the data, a MEL Lead needs no access to any school in the database rules.
- **Observations** are counted when their date falls inside the cycle's dates, and scored the same way as in the phone app (`practiceOf`).
- **Limits.** It reads all results on every load, which is fine for a pilot and will need narrowing as data grows. The downloads contain learners' names.

## MLE tools: what is built, and what is assumed

Source: `../docs/Sawa MLE V2 …` (tools package, learner tracker, issue tracker). Built so far: school codes, the learner register (T3 register sheet), cycles, the learner assessment (T2) and the learner tracker (T3).

Working assumptions, to confirm with Sawa:

- **Who keeps the register.** The tools name a "MEL Lead". Until roles are agreed, admins do it.
- **Lengths.** Two digits each for county, sub-county, zone and school; four for the learner serial. The package marks these provisional (decision D-04). They are set in `src/lib/shared.ts` (`schoolCode`, `learnerIdFor`).
- **Statuses.** Active, Transferred out, Left programme, Completed, as in the workbook.
- **Consent.** The package says learners are registered only after the parental consent route is confirmed (D-06). The register does not enforce or record consent.

**Cycles** (`/admin/cycles`): admins add each assessment cycle (`2027-C1`, with start and end dates). The code never changes.

**Learner assessment, T2** (`/assessments`, in the educator pages): one record per learner per cycle in `cycleResults`, id `<cycle>_<student>`. Teachers enter results for their school, mentors and lead teachers for theirs, coordinators for any. Each row takes the level, class or stream, age, the difficulty question, and the highest literacy and numeracy band reached at baseline or endline, or a reason the learner was not assessed. Bands come from the level's own scale (`BANDS` in `src/lib/shared.ts`); Primary numeracy is a different scale. Comprehension Q1 and Q2 are asked only for Primary learners at Simple paragraph. Only learners with an ID can be assessed. Once both points exist the row shows Progressed, No movement, Regressed or At ceiling.

More assumptions to confirm: anyone who can see a school may enter its assessments; class or stream is free text typed per learner; the phone app's older assessment screen still exists and is separate from this.

**Learner tracker, T3** (`/tracker`): reads the cycle's results and shows, per subject, coverage, how many progressed, did not move, are persistently stuck, regressed or are at the ceiling, and low attendance. Three lists: needs action (regressed, persistently stuck, low attendance), data to complete, and all learners. Each row carries the workbook's recommended action, and the mentor records a decision and a follow-up status. The rules are in `src/lib/tracker.ts`, copied from the workbook's Sheet 5 formulas (status order, "stuck" after 2 consecutive cycles without a gain, low attendance under 50%, the action wording) and checked by `node scripts/tracker-test.mjs`. Sessions held and sessions attended are entered with the endline on the Assessments page.

The all-schools comparison is on the M&E dashboard (ordered by learners needing action, not the workbook's priority score).

Not built yet: band distribution tables, session observation (T1), coaching card (T6), issue tracker (T7), training records (T4), government supervision (T5).

## Known gaps

- The browser app keeps its phone layout, centred on the page. It is not redesigned for wide screens.
- No delete for accounts or schools; they are inactivated.
- The People list reads up to 1000 logins.
- Imported educators cannot be given admin access in the same step.
- An admin-only login cannot use the app at `/app`, which needs a position.
