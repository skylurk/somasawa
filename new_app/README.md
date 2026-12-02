# SomaSawa

Lesson planning, attendance and student progress for Sawa Africa educators.
Android app built with Flutter. This is the rebuild; the 2024 prototype lives in
`../somasawa_app-master` and is kept only as reference.

## Status: phases 1 to 4 (all four positions), connected to Firebase

Working:

- **Accounts**: login, forced change of a temporary password, saved session, log out, four roles with their admin menus, edit own email and phone, change password.
- **Classes**: set up in four steps; edit class time and levels; edit students; switch class; archive and restore.
- **Curriculum**: term goal, six generated weeks, extra weeks, weekly objectives with progress.
- **Daily agenda**: week strip, groups, activities under their weekly objective, tick to complete. Unfinished activities carry over to today (`DailyActivity.shownOn`).
- **Home**: clock in and out, record or correct attendance, apply for a lesson off (with your past requests and their status).
- **Students**: roster, profile, attendance summary, baseline and endline level, weekly progress notes (Behind / On-track / Advanced with remarks).
- **Comments** with @tagging on the daily agenda and weekly objectives, and **notifications** for the people tagged and the page's teacher.
- **Supervising (lead teachers, mentors, coordinators)**, from the Home admin menu: school student lists and creating student profiles (with a duplicate warning); teacher lists and profiles; opening any class in the school read-only ("view mode", black header); approving or denying lesson-off requests; a school report (attendance rates by school and class); sending a notification to a school's teachers. Teachers reach the student list and profile creation from their roster.
- **Lesson-off decisions**: nobody decides their own request, and only a program coordinator decides a mentor's. Enforced in the app and in the security rules.
- **Program coordinator admin**: school lists, school profile, add, edit, inactivate and reactivate a school; mentor lists; create an educator account in two steps (username and temporary password, then school assignment by position); edit any educator's name, contact details, position and schools; inactivate and reactivate accounts; inactivated teachers listed at the bottom of Teacher lists.
- **Suggestions** while typing objectives and activities, drawn from the teacher's own earlier wording.
- Everything is saved on the phone first and synced to Firebase when there is a connection.
- 82 automated app tests (`flutter test`), 53 security-rule tests, and two on-device end-to-end tests against Firebase emulators (teacher journey, coordinator journey).

Not done yet:

- **One real account so far**, a program coordinator, and no schools in the live database yet. The coordinator adds schools from the app.
- **Coordinator features left out**: handing a leaving educator's classes to someone else, deleting an account or student that never had a class, resetting someone else's password, the activate/inactivate history, transferring or dropping students.
- **Suggestions have no curated content.** The designs imply a library of suggested objectives and activities; none was supplied, so suggestions come from the teacher's own history.
- **Assessments record a level only.** The "Story-Level Questions" block in the design is not built because its questions are not defined.
- **Student attendance** is a dated list, not the month calendar in the design.
- Curriculum "Calendar" tab (monthly, weekly, daily views).
- Browsing an archived class read-only (it can be restored instead).
- Location check at clock-in; push notifications to the phone's notification tray.
- In the school student list, tapping a student shows their details in a dialog; the full profile with assessments opens only from a class.
- Empty-state illustrations; the Play Store listing itself (see Release).

Search the code for `showComingLater` to list every stub.

Screenshots of the built screens can be regenerated into `test/shots/` with:

```bash
flutter test --update-goldens --dart-define=SHOTS=true test/teacher_journey_test.dart test/phase2_test.dart test/phase3_test.dart test/phase4_test.dart
```

## Who changed what, and when

Every record the app saves to Firebase carries an `audit` field (created by and at, last changed by and at, removed by and at), and every change adds an entry to the `activityLog` collection holding the record as it was saved. Sign-ins are recorded in `signIns`. The code is `lib/data/audit.dart` and `FirestoreDocStore` in `lib/data/firebase_backend.dart`; admins read it all on the Activity page of the admin site.

- **Times.** `at`, `createdAt`, `updatedAt` and `deletedAt` are the server's clock, which a phone cannot falsify. Because teachers work offline, that is when the change reached the server; `deviceAt` holds the phone's own clock at the moment of the change.
- **Removing.** Weekly objectives, activities and comments are no longer erased. They are marked as removed and hidden; the data stays.
- **Protection.** The rules let anyone signed in add log entries in their own name with the server time, let only admins read them, and let nobody change or delete them.
- **Limits.** The `audit` field on a record is written by the app and is a convenience; the log is the record of truth. Changes made by app versions before 1.0.1 are not logged, and those versions still erase what they delete. Failed sign-in attempts are not recorded. The on-phone development backend (`BACKEND=local`) does none of this.
- **Cost.** Each save is now two writes. The free Firebase plan allows 20,000 writes a day.

## Session observation and coaching (MLE tools T1 and T6)

A Sawa mentor or program coordinator opens a teacher's profile (admin menu, Teacher lists) and taps **Observe a lesson**. The form follows the tools package, section 3: cover and snapshots during the lesson, then the 14 teacher-practice items, 11 learner-behaviour items and the fidelity block for the session type, then the coaching record. Lead teachers (in-school mentors) are not offered it.

- The form and its scoring are in `lib/domain/models/observation.dart`; the screens in `lib/features/observation/`. Scoring is checked by `test/observation_test.dart` against the package's rules: NA items leave both points and maximum, a domain needs 2 applicable items, the standard is 75% of applicable Section C points with no rounding and needs 10 of 14 items, and an activity that needs no materials makes TP3, TP6, LB9 and TC4 NA.
- One record per teacher per day in `observations`, id `obs_<teacher>_<yyyymmdd>`. The teacher is notified and sees the result and coaching record under **My coaching records** on their profile; they do not see the issue flag.
- Works offline like the rest of the app.

Assumptions to confirm: teacher IDs (`SS-T-0001`) and observer IDs are not issued yet, so records are keyed by account; the cycle is typed as text; "QA Lead" is not a separate position, so coordinators stand in; an issue flagged here is stored on the record but there is no issue tracker (T7) to receive it yet; the item anchors shown are the "score of 2" descriptions, not the full manual in section 10.

## Browser and admin site

The app also builds for the browser (`flutter build web`), with its Firebase settings in `lib/firebase_options.dart`. The built app is served at `/app` by the site in `../web`, which also holds the admin dashboard at `/admin`. See `../web/README.md`.

**Admin is a separate access from the program coordinator position.** It is a sign-in claim set by the admin site's server. Only an admin can make, change or remove a program coordinator. In this app a coordinator without admin access is not offered "Program coordinator" as a position and cannot edit a coordinator's account; `firestore.rules` enforces the same. In the browser, admins get an "Admin dashboard" button on their profile page.

## iPhone

The iOS project is in `ios/` (bundle ID `org.sawaafrica.somasawa`, iOS 15 or newer, same icon and name). The iOS app is registered in the `somasawa` Firebase project as "SomaSawa iOS"; its config is `ios/Runner/GoogleService-Info.plist`, added to the Runner target. It builds and runs in the iPhone simulator:

```bash
flutter run -d "iPhone 17"                              # live project
flutter run -d "iPhone 17" --dart-define=BACKEND=local  # made-up accounts
```

Not done yet for iPhone:

- **Signing and distribution**: needs a paid Apple Developer account. With it: set the team in Xcode (Runner, Signing & Capabilities), `flutter build ipa --release`, upload to App Store Connect, and invite testers through TestFlight by email or public link.
- Not yet tried on a physical iPhone.

The first iOS build downloads the Firebase iOS libraries (several hundred MB) and takes 10 to 20 minutes; later builds reuse them.

## Running it

The app runs on one of three backends, chosen when it is built:

| Command | Backend | Use |
| --- | --- | --- |
| `flutter run` | The live Firebase project `somasawa` | Real use. Needs a real account (see below) |
| `flutter run --dart-define=BACKEND=local` | None; data stays on the phone | Quick development. Made-up accounts from `lib/dev/dev_seed.dart`, debug builds only |
| `flutter run --dart-define=BACKEND=emulator` | Firebase emulators on this computer | Testing sign-in, rules and sync without touching live data |

## Release

Signed release files are in `release/` (not in git), named by version. The current one is 1.0.2, which adds the session observation and coaching record:

| File | Use |
| --- | --- |
| `SomaSawa-1.0.2.apk` | Install directly on any Android phone (Android 7 or newer) |
| `SomaSawa-1.0.2-arm64.apk` | Smaller file for recent phones |
| `SomaSawa-1.0.2-playstore.aab` | Upload to the Play Store |

To build them again, raise `version:` in `pubspec.yaml` first (the number after `+` must go up for every Play Store upload), then:

```bash
flutter build apk --release                    # one file for every phone
flutter build apk --release --split-per-abi    # smaller file per phone type
flutter build appbundle --release              # Play Store
```

- **Signing key**: `android/app/upload-keystore.jks`, with its password in `android/key.properties`. Both are ignored by git. **Back both up somewhere safe now.** An update can only be installed over the app if it is signed with this same key; if the key is lost, every phone has to uninstall and reinstall, and a Play Store listing needs Google's help to recover.
- A release build without `key.properties` stops with an error; it is never signed with the debug key.
- A phone that has a debug build (installed with `flutter run` or `adb install` of a debug file) must uninstall it before the release file will install, because the two are signed differently.
- **The made-up development accounts are not in release builds.** They live in `lib/dev/dev_seed.dart`, which only the debug-only `local` branch of `main.dart` reads. To check a build: `unzip -o release/SomaSawa-1.0.0-arm64.apk -d /tmp/apk && strings /tmp/apk/lib/arm64-v8a/libapp.so | grep -c "dev\.teacher"` prints 0.
- `flutter build appbundle` ends with "failed to strip debug symbols" on this computer because the Android SDK command-line tools are not installed. The `.aab` is still produced and signed, only larger. Install "Android SDK Command-line Tools" from Android Studio's SDK Manager to clear it.
- The launcher icon is generated from `assets/images/logo_10_af3eae.png` on the brand blue; `store/icon_512.png` is the Play Store listing icon.
- **Play Console**: the app exists (free, package `org.sawaafrica.somasawa`, personal developer account) and version 1 (1.0.0) is published on the **internal testing** track. No testers are named yet, so nobody can install it from Play. Until Google has reviewed the app, testers see the temporary name `org.sawaafrica.somasawa (unreviewed)`.
- Play App Signing is on: Google re-signs what testers install, and `upload-keystore.jks` is the upload key. A phone with the directly installed file must uninstall it before installing from Play, and the other way round.
- A personal Play account needs a closed test with at least 12 testers opted in for 14 days before applying for a public release.
- Still to do for a closed test or public release: a privacy policy page, a support email, a reviewer login, screenshots, the store description, and Google's content rating, target audience and data safety forms.

## Backend

| Item | State |
| --- | --- |
| Project | `somasawa`, free Spark plan. Gemini, Analytics and Developer Program are off |
| Android app | `org.sawaafrica.somasawa`, config in `android/app/google-services.json` |
| Sign-in | Email/Password. Educators type a username; the app maps it to `<username>@somasawa.firebaseapp.com` |
| Database | Cloud Firestore, Standard edition, location `eur3` (Europe multi-region, permanent) |
| Security rules | `firebase/firestore.rules`, published. Access is by role and school, read from each person's `educators/{uid}` document |
| Offline | Firestore keeps a copy on the phone; writes are queued and sent when there is a connection |

### Creating an account by hand

A program coordinator creates accounts in the app (Home, admin, Create educator account). The first coordinator, or any account while "Enable create" is off, is made by hand in the Firebase console:

1. **Authentication → Users → Add user.** Email: `<username>@somasawa.firebaseapp.com` (lower case), or the person's real email address, in which case they log in with that email. Give a temporary password. Copy the new user's **User UID**.
2. **Firestore → Start collection `educators`**, document ID = that UID, with fields:
   `username` (string), `firstName`, `lastName`, `role` (`teacher`, `leadTeacher`, `mentor` or `programCoordinator`),
   `schoolIds` (array of school document IDs; empty for a coordinator), `active` (boolean true), `mustChangePassword` (boolean true).
3. Schools live in the `schools` collection: document with `name` (string) and `active` (boolean true). Students are created from the app.

With `mustChangePassword` true, the app makes the person choose their own password at first login.

### Security rules and their tests

```bash
cd firebase
npm install        # once
npm test           # 53 tests against a local Firestore emulator
```

Needs Java; Android Studio's works: `export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"`.
After changing `firestore.rules`, run the tests, then paste the file into Firestore → Rules in the console and publish
(or `npx firebase deploy --only firestore:rules --project somasawa` after `npx firebase login`).

### End-to-end test on a device against the emulators

```bash
cd firebase && npm run emulators -- --project somasawa   # leave running
node seed_emulator.mjs                                    # made-up accounts, local only
cd .. && flutter test integration_test -d <android-emulator-id> \
  --dart-define=BACKEND=emulator \
  --dart-define=E2E_PASSWORD=<password from firebase/.emulator_seed.json>
```

`integration_test/coordinator_journey_test.dart` runs the same way: a coordinator adds a school, creates a teacher's login without being signed out, and the new teacher logs in and chooses a password.

The teacher journey signs in, sets up a class, plans, ticks an activity, records attendance and posts a tagged comment, using the real Firebase SDKs under the real rules.

### Backend notes and known gaps

- **"Enable create" is on** (Authentication → Settings → User actions), so a coordinator can create accounts from the app. If it is unticked, the Create educator account page is refused by Firebase and says so. The app creates a login through a second, throwaway connection (`FirebaseBackend.createEducator`), which needs "Enable create" on. With it on, a stranger could create a bare login with the app's public key, but it would have no `educators` profile, so the rules give it no access to anything. The alternative that keeps it off is a server function on the paid Blaze plan.
- **If creating the profile fails after the login was made** (connection lost in between), the login exists without a profile and cannot get in; delete it in the console and create the account again.
- **A coordinator cannot reset someone else's password** from the app; do it in the console (Authentication → Users → Reset password) and set `mustChangePassword` to true.
- **"Enable delete" is still on**, so a signed-in person could delete their own login through the Firebase API. The app offers no such button and their records would remain; untick it if that should be impossible.
- **Any active educator can read every educator's profile** (needed for @tagging). Narrow this if phone numbers should not be visible across schools.
- **No backups** on the free plan.
- **A lesson-off request must carry the asker's real role** (`educatorRole`); the rules reject it otherwise. Phones on a build older than phase 3 cannot submit lesson-off requests.
- **Inactivating an account** takes effect through the rules at once; the person's phone signs them out the next time the app starts.

## Layout

| Path | Contents |
| --- | --- |
| `lib/core/theme/` | Colours, text styles, theme |
| `lib/core/widgets/` | Shared building blocks |
| `lib/domain/models/` | Data model |
| `lib/data/` | Repository interfaces and the development backend |
| `lib/features/` | Screens, grouped by feature |
| `lib/router.dart` | Routes and the sign-in redirect rules |
| `assets/` | Icons and images from Figma, plus development accounts |
| `design_reference/` | Figma exports and notes. Reference only, not bundled into the app. See its own README |
