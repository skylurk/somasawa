import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:somasawa/data/auth_repository.dart';
import 'package:somasawa/domain/models/models.dart';
import 'package:somasawa/router.dart';

import 'support.dart';

Matcher refuses(AuthFailure f) =>
    throwsA(isA<AuthException>().having((e) => e.failure, 'failure', f));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocalDevBackend', () {
    test('no saved session means signed out', () async {
      expect(await (await testBackend()).restoreSession(), isNull);
    });

    test('sign in returns the educator and survives a restart', () async {
      final b = await testBackend();
      final e = await b.signIn(username: ' T.Mentor ', password: testPassword);
      expect(e.role, Role.mentor);

      // A fresh backend over the same stored preferences, as after relaunch.
      final again = await testBackend({
        for (final k in (await SharedPreferences.getInstance()).getKeys())
          k: (await SharedPreferences.getInstance()).get(k)!,
      });
      expect((await again.restoreSession())?.id, 'e3');
    });

    test('wrong password and unknown user are refused the same way', () async {
      final b = await testBackend();
      expect(
        b.signIn(username: 't.teacher', password: 'nope'),
        refuses(AuthFailure.wrongCredentials),
      );
      expect(
        b.signIn(username: 'nobody', password: testPassword),
        refuses(AuthFailure.wrongCredentials),
      );
    });

    test('inactive accounts cannot sign in', () async {
      final b = await testBackend();
      expect(
        b.signIn(username: 't.gone', password: testPassword),
        refuses(AuthFailure.inactiveAccount),
      );
    });

    test('sign out clears the session', () async {
      final b = await testBackend();
      await b.signIn(username: 't.teacher', password: testPassword);
      await b.signOut();
      expect(await b.restoreSession(), isNull);
    });

    test(
      'temporary password must be replaced, and the new one works',
      () async {
        final b = await testBackend();
        final e = await b.signIn(username: 't.new', password: testPassword);
        expect(e.mustChangePassword, isTrue);
        expect(b.setNewPassword('short'), refuses(AuthFailure.weakPassword));

        final changed = await b.setNewPassword('a-longer-password');
        expect(changed.mustChangePassword, isFalse);
        await b.signOut();
        expect(
          b.signIn(username: 't.new', password: testPassword),
          refuses(AuthFailure.wrongCredentials),
        );
        final back = await b.signIn(
          username: 't.new',
          password: 'a-longer-password',
        );
        expect(back.mustChangePassword, isFalse);
      },
    );

    test(
      'schools are scoped by role, sorted, and skip inactive ones',
      () async {
        final b = await testBackend();
        Future<List<String>> names(String u) async => (await b.schoolsFor(
          await b.signIn(username: u, password: testPassword),
        )).map((s) => s.name).toList();
        expect(await names('t.teacher'), ['Kodiaga']);
        expect(await names('t.mentor'), ['Kodiaga', 'Okore']);
        expect(await names('t.coord'), ['Kodiaga', 'Okore']);
      },
    );
  });

  group('authRedirect', () {
    String? go(
      String at, {
      bool restoring = false,
      bool signedIn = false,
      bool mustChange = false,
      bool supervisor = false,
    }) => authRedirect(
      location: at,
      restoring: restoring,
      signedIn: signedIn,
      mustChangePassword: mustChange,
      isSupervisor: supervisor,
    );

    test('while restoring, everything waits on the splash', () {
      expect(go('/home', restoring: true), '/splash');
      expect(go('/splash', restoring: true), isNull);
    });
    test('signed out goes to login and stays there', () {
      expect(go('/home'), '/login');
      expect(go('/home/admin'), '/login');
      expect(go('/login'), isNull);
    });
    test('temporary password forces the new-password screen', () {
      expect(go('/home', signedIn: true, mustChange: true), '/new-password');
      expect(go('/new-password', signedIn: true, mustChange: true), isNull);
    });
    test('signed in leaves the signed-out screens', () {
      expect(go('/login', signedIn: true), '/home');
      expect(go('/splash', signedIn: true), '/home');
      expect(go('/agenda', signedIn: true), isNull);
    });
    test('only supervisors reach the admin area', () {
      expect(go('/home/admin', signedIn: true), '/home');
      expect(go('/home/admin', signedIn: true, supervisor: true), isNull);
    });
  });
}
