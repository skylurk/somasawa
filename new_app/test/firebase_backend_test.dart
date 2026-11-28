import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/data/firebase_backend.dart';

void main() {
  test('usernames map to the project domain; emails are used as typed', () {
    expect(loginEmailFor(' Jane.Doe '), 'jane.doe@somasawa.firebaseapp.com');
    expect(loginEmailFor('Someone@Example.com'), 'someone@example.com');
  });
}
