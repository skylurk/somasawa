// ignore_for_file: prefer_initializing_formals
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models/models.dart';
import 'auth_repository.dart';
import 'doc_store.dart';

/// Development stand-in for the real backend.
///
/// Accounts come from a seed of made-up people and passwords: the text in
/// `lib/dev/dev_seed.dart` when running the app, a test's own seed in tests. This exists so the app can be built and tested
/// before the Firebase project is created; it is not a security boundary and
/// must not ship. `main.dart` only wires it up in debug builds.
class LocalDevBackend implements AuthRepository, SchoolRepository {
  LocalDevBackend({
    required SharedPreferences prefs,
    String? seedJson,
    AssetBundle? bundle,
    String? assetPath,
  }) : assert(
         seedJson != null || (bundle != null && assetPath != null),
         'give the seed as text, or as a file in a bundle',
       ),
       _prefs = prefs,
       _seedJson = seedJson,
       _bundle = bundle,
       _assetPath = assetPath;

  static const _sessionKey = 'dev.session.username';
  static const _passwordOverridePrefix = 'dev.password.';
  static const _contactPrefix = 'dev.contact.';
  static const _accountsKey = 'dev.admin.accounts';
  static const _schoolsKey = 'dev.admin.schools';

  final SharedPreferences _prefs;
  final String? _seedJson;
  final AssetBundle? _bundle;
  final String? _assetPath;

  Future<Json> _readSeed() async =>
      jsonDecode(_seedJson ?? await _bundle!.loadString(_assetPath!)) as Json;

  List<Json>? _accounts;
  List<School>? _schools;
  String? _signedInUsername;

  Future<void> _load() async {
    if (_accounts != null) return;
    final raw = await _readSeed();
    // Once a coordinator has changed accounts or schools on this phone, the
    // saved copy replaces the seed file.
    final accounts = _prefs.getString(_accountsKey);
    final schools = _prefs.getString(_schoolsKey);
    _accounts = [
      for (final a
          in (accounts == null ? raw['educators'] : jsonDecode(accounts))
              as List)
        {...(a as Map).cast<String, Object?>()},
    ];
    _schools = [
      for (final s
          in (schools == null ? raw['schools'] : jsonDecode(schools)) as List)
        School.fromMap((s as Map).cast<String, Object?>()),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> _saveAccounts() =>
      _prefs.setString(_accountsKey, jsonEncode(_accounts));

  Future<void> _saveSchools() => _prefs.setString(
    _schoolsKey,
    jsonEncode([for (final s in _schools!) s.toMap()]),
  );

  @override
  Future<List<School>> allSchools() async {
    await _load();
    return [..._schools!];
  }

  @override
  Future<School> saveSchool(School school) async {
    await _load();
    final saved = school.id.isEmpty
        ? School.fromMap({...school.toMap(), 'id': newId()})
        : school;
    _schools = [
      for (final s in _schools!)
        if (s.id != saved.id) s,
      saved,
    ]..sort((a, b) => a.name.compareTo(b.name));
    await _saveSchools();
    return saved;
  }

  @override
  Future<List<Educator>> allEducators() async {
    await _load();
    return [for (final a in _accounts!) _educator(a)]
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  @override
  Future<Educator> createEducator(
    Educator draft, {
    required String password,
  }) async {
    await _load();
    if (_account(draft.username) != null) {
      throw const AdminException(AdminFailure.usernameTaken);
    }
    if (!isAcceptablePassword(password)) {
      throw const AdminException(AdminFailure.weakPassword);
    }
    final account = {
      ...draft.toMap(),
      'id': newId(),
      'username': draft.username.trim().toLowerCase(),
      'active': true,
      'mustChangePassword': true,
      'password': password,
    };
    _accounts!.add(account);
    await _saveAccounts();
    return _educator(account);
  }

  @override
  Future<Educator> updateEducator(Educator educator) async {
    await _load();
    final account = _accounts!.firstWhere((a) => a['id'] == educator.id);
    account.addAll({
      'firstName': educator.firstName,
      'lastName': educator.lastName,
      'email': educator.email,
      'phone': educator.phone,
      'role': educator.role.name,
      'schoolIds': educator.schoolIds,
      'active': educator.active,
    });
    // Contact details edited by the person themselves must not mask these.
    await _prefs.remove('$_contactPrefix${account['username']}');
    await _saveAccounts();
    return _educator(account);
  }

  Json? _account(String username) {
    final wanted = username.trim().toLowerCase();
    for (final a in _accounts!) {
      if ((a['username'] as String).toLowerCase() == wanted) return a;
    }
    return null;
  }

  Educator _educator(Json account) {
    final changed = _prefs.containsKey(
      '$_passwordOverridePrefix${account['username']}',
    );
    final contact = _prefs.getString('$_contactPrefix${account['username']}');
    return Educator.fromMap({
      ...account,
      if (contact != null) ...(jsonDecode(contact) as Json),
      if (changed) 'mustChangePassword': false,
    });
  }

  String _passwordOf(Json account) =>
      _prefs.getString('$_passwordOverridePrefix${account['username']}') ??
      account['password'] as String;

  @override
  Future<Educator?> restoreSession() async {
    await _load();
    final username = _prefs.getString(_sessionKey);
    if (username == null) return null;
    final account = _account(username);
    if (account == null || account['active'] == false) {
      await _prefs.remove(_sessionKey);
      return null;
    }
    _signedInUsername = account['username'] as String;
    return _educator(account);
  }

  @override
  Future<Educator> signIn({
    required String username,
    required String password,
  }) async {
    await _load();
    final account = _account(username);
    if (account == null || _passwordOf(account) != password) {
      throw const AuthException(AuthFailure.wrongCredentials);
    }
    if (account['active'] == false) {
      throw const AuthException(AuthFailure.inactiveAccount);
    }
    _signedInUsername = account['username'] as String;
    await _prefs.setString(_sessionKey, _signedInUsername!);
    return _educator(account);
  }

  @override
  Future<Educator> setNewPassword(String newPassword) async {
    await _load();
    final username = _signedInUsername;
    if (username == null) {
      throw const AuthException(AuthFailure.wrongCredentials);
    }
    if (!isAcceptablePassword(newPassword)) {
      throw const AuthException(AuthFailure.weakPassword);
    }
    await _prefs.setString('$_passwordOverridePrefix$username', newPassword);
    return _educator(_account(username)!);
  }

  @override
  Future<Educator> updateContact({String? email, String? phone}) async {
    await _load();
    final username = _signedInUsername;
    if (username == null) {
      throw const AuthException(AuthFailure.wrongCredentials);
    }
    final key = '$_contactPrefix$username';
    final current = _prefs.getString(key);
    await _prefs.setString(
      key,
      jsonEncode({
        ...?(current == null ? null : jsonDecode(current) as Json),
        'email': ?email,
        'phone': ?phone,
      }),
    );
    return _educator(_account(username)!);
  }

  @override
  Future<List<Educator>> colleaguesOf(Educator educator) async {
    await _load();
    return [
      for (final a in _accounts!)
        if (a['active'] != false && a['id'] != educator.id) _educator(a),
    ]..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  @override
  Future<bool> isAdmin() async {
    await _load();
    final username = _signedInUsername;
    return username != null && _account(username)?['admin'] == true;
  }

  @override
  Future<void> signOut() async {
    _signedInUsername = null;
    await _prefs.remove(_sessionKey);
  }

  @override
  Future<List<School>> schoolsFor(Educator educator) async {
    await _load();
    return _schools!
        .where((s) => s.active && educator.canSeeSchool(s.id))
        .toList();
  }

  /// First run only: copies the made-up students from the seed file into
  /// [store] so the class set-up search has someone to find.
  Future<void> seedStudentsInto(LocalDocStore store) async {
    if (!store.isEmpty(Col.students)) return;
    final raw = await _readSeed();
    final students = (raw['students'] as List? ?? const []).cast<Json>();
    if (students.isEmpty) return;
    await store.putAll(Col.students, {
      for (final s in students) s['id'] as String: s,
    });
  }
}
