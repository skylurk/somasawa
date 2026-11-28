# SomaSawa

Lesson planning, attendance and student progress for Sawa Africa educators.

| Folder | What |
| --- | --- |
| `new_app/` | The app, built with Flutter for Android, iPhone and the browser. Start with `new_app/README.md` |
| `web/` | The website (Next.js): serves the browser app at `/app` and the admin dashboard at `/admin`. Start with `web/README.md` |

Both use the Firebase project `somasawa`.

Not in this repository, and needed to build releases or run the admin server: the Android signing key (`new_app/android/app/upload-keystore.jks` and `new_app/android/key.properties`) and the Firebase service account key (`web/secrets/`). Keep backups of both somewhere safe.
