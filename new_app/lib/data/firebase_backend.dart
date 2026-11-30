import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../domain/models/models.dart';
import 'audit.dart';
import 'auth_repository.dart';
import 'doc_store.dart';

/// Educators type a username. Firebase sign-in needs an email address, so
/// each username maps to an address on the project's own domain. Nobody ever
/// sees or receives mail at it.
///
/// A full email address is used as it is, for accounts made with a real
/// address (such as the project owner's).
String loginEmailFor(String username) {
  final typed = username.trim().toLowerCase();
  return typed.contains('@') ? typed : '$typed@somasawa.firebaseapp.com';
}

const _educators = 'educators';
const _schools = 'schools';

/// Sign-in and directory on Firebase.
///
/// A person is an Auth user plus a profile document `educators/{uid}` that
/// holds their role and schools. Security rules read that document, so the
/// app cannot grant itself access by editing local state.
class FirebaseBackend implements AuthRepository, SchoolRepository {
  FirebaseBackend({
    fb.FirebaseAuth? auth,
    FirebaseFirestore? db,
    this.authEmulator,
  }) : _auth = auth ?? fb.FirebaseAuth.instance,
       _db = db ?? FirebaseFirestore.instance;

  final fb.FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// Set when running against the local emulators, so the second sign-in
  /// connection used to create accounts goes there too.
  final ({String host, int port})? authEmulator;

  DocumentReference<Json> _profile(String uid) =>
      _db.collection(_educators).doc(uid);

  /// Field updates that record who last changed a profile, and when.
  Map<String, Object?> _touched() => {
    '${Audit.field}.updatedAt': FieldValue.serverTimestamp(),
    '${Audit.field}.updatedBy': _auth.currentUser?.uid,
    '${Audit.field}.deviceAt': DateTime.now().toIso8601String(),
  };

  /// Adds an entry to the activity log. Never holds up or fails the action
  /// it describes.
  void _record(String action, String collection, String docId, [Json? data]) {
    unawaited(
      _db
          .collection(Audit.activityLog)
          .add(
            Audit.entry(
              uid: _auth.currentUser?.uid,
              action: action,
              collection: collection,
              docId: docId,
              data: data,
            ),
          )
          .then<void>((_) {})
          .catchError(_log),
    );
  }

  /// Reads the profile, preferring the server but falling back to the copy
  /// kept on the phone so the app opens without a connection.
  Future<Educator?> _readProfile(String uid, {bool cacheFirst = false}) async {
    DocumentSnapshot<Json>? snap;
    if (cacheFirst) {
      try {
        snap = await _profile(uid).get(const GetOptions(source: Source.cache));
      } on FirebaseException {
        snap = null;
      }
    }
    if (snap == null || !snap.exists) {
      try {
        snap = await _profile(uid).get().timeout(const Duration(seconds: 10));
      } on TimeoutException {
        return null;
      } on FirebaseException {
        return null;
      }
    }
    final data = snap.data();
    return data == null ? null : Educator.fromMap({...data, 'id': uid});
  }

  @override
  Future<Educator?> restoreSession() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final educator = await _readProfile(user.uid, cacheFirst: true);
    if (educator == null || !educator.active) {
      await _auth.signOut();
      return null;
    }
    return educator;
  }

  @override
  Future<Educator> signIn({
    required String username,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: loginEmailFor(username),
        password: password,
      );
      final educator = await _readProfile(cred.user!.uid);
      if (educator == null) {
        // An Auth user with no profile has no role: treat as not allowed.
        await _auth.signOut();
        throw const AuthException(AuthFailure.inactiveAccount);
      }
      if (!educator.active) {
        await _auth.signOut();
        throw const AuthException(AuthFailure.inactiveAccount);
      }
      // Sign-in history, for the admin's Activity page.
      unawaited(
        _db
            .collection(Audit.signIns)
            .add({
              'uid': cred.user!.uid,
              'at': FieldValue.serverTimestamp(),
              'deviceAt': DateTime.now().toIso8601String(),
              'platform': Audit.platform,
            })
            .then<void>((_) {})
            .catchError(_log),
      );
      return educator;
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(switch (e.code) {
        'network-request-failed' => AuthFailure.offline,
        'user-disabled' => AuthFailure.inactiveAccount,
        _ => AuthFailure.wrongCredentials,
      });
    }
  }

  @override
  Future<Educator> setNewPassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(AuthFailure.wrongCredentials);
    if (!isAcceptablePassword(newPassword)) {
      throw const AuthException(AuthFailure.weakPassword);
    }
    try {
      await user.updatePassword(newPassword);
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(switch (e.code) {
        'weak-password' => AuthFailure.weakPassword,
        'network-request-failed' => AuthFailure.offline,
        // Firebase wants a recent login before changing a password.
        _ => AuthFailure.wrongCredentials,
      });
    }
    await _profile(user.uid)
        .update({'mustChangePassword': false, ..._touched()});
    _record('passwordChanged', _educators, user.uid);
    return (await _readProfile(user.uid))!;
  }

  @override
  Future<Educator> updateContact({String? email, String? phone}) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(AuthFailure.wrongCredentials);
    // Not awaited to the server: it is saved on the phone at once and
    // synced when there is a connection.
    unawaited(
      _profile(user.uid)
          .update({'email': ?email, 'phone': ?phone, ..._touched()})
          .catchError(_log),
    );
    _record('update', _educators, user.uid, {'email': ?email, 'phone': ?phone});
    return (await _readProfile(user.uid, cacheFirst: true))!;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<bool> isAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      // The claim is set by the admin website's server and travels in the
      // sign-in token, so the app cannot give it to itself.
      return (await user.getIdTokenResult()).claims?['admin'] == true;
    } on fb.FirebaseAuthException {
      return false;
    }
  }

  @override
  Future<List<School>> schoolsFor(Educator educator) async {
    final col = _db.collection(_schools);
    final List<QueryDocumentSnapshot<Json>> docs;
    if (educator.role.seesAllSchools) {
      docs = (await col.get()).docs;
    } else if (educator.schoolIds.isEmpty) {
      docs = const [];
    } else {
      // Firestore allows up to 30 ids in one `whereIn`.
      docs =
          (await col
                  .where(
                    FieldPath.documentId,
                    whereIn: educator.schoolIds.take(30).toList(),
                  )
                  .get())
              .docs;
    }
    return [
      for (final d in docs) School.fromMap({...d.data(), 'id': d.id}),
    ].where((s) => s.active).toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<List<Educator>> colleaguesOf(Educator educator) async {
    final docs =
        (await _db
                .collection(_educators)
                .where('active', isEqualTo: true)
                .get())
            .docs;
    return [
      for (final d in docs)
        if (d.id != educator.id) Educator.fromMap({...d.data(), 'id': d.id}),
    ]..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  // ---- program coordinator only -------------------------------------------

  /// Waits for the server, unlike everyday writes: a coordinator needs to
  /// know that a new school or account really exists.
  Future<T> _onServer<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AdminException(AdminFailure.offline);
    } on FirebaseException catch (e) {
      throw AdminException(switch (e.code) {
        'unavailable' || 'network-request-failed' => AdminFailure.offline,
        _ => AdminFailure.notAllowed,
      });
    }
  }

  @override
  Future<List<School>> allSchools() async => [
    for (final d in (await _db.collection(_schools).get()).docs)
      School.fromMap({...d.data(), 'id': d.id}),
  ]..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<School> saveSchool(School school) async {
    final ref = school.id.isEmpty
        ? _db.collection(_schools).doc()
        : _db.collection(_schools).doc(school.id);
    final data = {...school.toMap(), 'id': ref.id};
    final uid = _auth.currentUser?.uid;
    await _onServer(
      () => ref.set({
        ...data,
        Audit.field: {
          // Merged, so an existing school keeps its creation stamp.
          if (school.id.isEmpty) ...{
            'createdAt': FieldValue.serverTimestamp(),
            'createdBy': uid,
          },
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
          'deviceAt': DateTime.now().toIso8601String(),
        },
      }, SetOptions(merge: true)),
    );
    _record(school.id.isEmpty ? 'create' : 'update', _schools, ref.id, data);
    return School.fromMap(data);
  }

  @override
  Future<List<Educator>> allEducators() async => [
    for (final d in (await _db.collection(_educators).get()).docs)
      Educator.fromMap({...d.data(), 'id': d.id}),
  ]..sort((a, b) => a.fullName.compareTo(b.fullName));

  @override
  Future<Educator> createEducator(
    Educator draft, {
    required String password,
  }) async {
    final username = draft.username.trim().toLowerCase();
    if (!isAcceptablePassword(password)) {
      throw const AdminException(AdminFailure.weakPassword);
    }
    final same = await _onServer(
      () => _db
          .collection(_educators)
          .where('username', isEqualTo: username)
          .limit(1)
          .get(),
    );
    if (same.docs.isNotEmpty) {
      throw const AdminException(AdminFailure.usernameTaken);
    }

    // Creating a login signs that person in. A second, throwaway connection
    // keeps the coordinator signed in on the main one.
    FirebaseApp? app;
    try {
      app = await Firebase.initializeApp(
        name: 'account-maker-${DateTime.now().microsecondsSinceEpoch}',
        options: Firebase.app().options,
      );
      final auth = fb.FirebaseAuth.instanceFor(app: app);
      final emulator = authEmulator;
      if (emulator != null) {
        await auth.useAuthEmulator(emulator.host, emulator.port);
      }
      final cred = await auth
          .createUserWithEmailAndPassword(
            email: loginEmailFor(username),
            password: password,
          )
          .timeout(const Duration(seconds: 20));
      final uid = cred.user!.uid;
      await auth.signOut();

      final data = {
        ...draft.toMap(),
        'id': uid,
        'username': username,
        'active': true,
        'mustChangePassword': true,
      };
      await _onServer(
        () => _profile(
          uid,
        ).set({...data, Audit.field: Audit.stamp(uid: _auth.currentUser?.uid)}),
      );
      _record('create', _educators, uid, data);
      return Educator.fromMap(data);
    } on TimeoutException {
      throw const AdminException(AdminFailure.offline);
    } on fb.FirebaseAuthException catch (e) {
      throw AdminException(switch (e.code) {
        'email-already-in-use' => AdminFailure.usernameTaken,
        'weak-password' => AdminFailure.weakPassword,
        'network-request-failed' => AdminFailure.offline,
        'operation-not-allowed' ||
        'admin-restricted-operation' => AdminFailure.signUpDisabled,
        _ => AdminFailure.notAllowed,
      });
    } finally {
      await app?.delete();
    }
  }

  @override
  Future<Educator> updateEducator(Educator educator) async {
    await _onServer(
      () => _profile(educator.id).update({
        'firstName': educator.firstName,
        'lastName': educator.lastName,
        'email': educator.email,
        'phone': educator.phone,
        'role': educator.role.name,
        'schoolIds': educator.schoolIds,
        'active': educator.active,
        ..._touched(),
      }),
    );
    _record('update', _educators, educator.id, {
      'firstName': educator.firstName,
      'lastName': educator.lastName,
      'role': educator.role.name,
      'schoolIds': educator.schoolIds,
      'active': educator.active,
    });
    return educator;
  }
}

void _log(Object e) => debugPrint('Firestore write failed: $e');

/// [DocStore] on Cloud Firestore.
///
/// Writes return as soon as they are saved on the phone. Firestore queues
/// them and sends them when there is a connection, so teachers are never
/// left waiting on a signal. A write the server later refuses (for example
/// by the security rules) is logged and rolled back by Firestore.
///
/// Every write is stamped and logged; see [Audit]. "Deleting" marks the
/// record as removed instead of erasing it.
class FirestoreDocStore implements DocStore {
  FirestoreDocStore({FirebaseFirestore? db, fb.FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? fb.FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final fb.FirebaseAuth _auth;

  String? get _uid => _auth.currentUser?.uid;

  @override
  Stream<List<Json>> watch(
    String collection, {
    Map<String, Object?> where = const {},
  }) {
    Query<Json> q = _db.collection(collection);
    where.forEach((field, value) => q = q.where(field, isEqualTo: value));
    return q.snapshots().map(
      (snap) => [
        for (final d in snap.docs)
          if (!Audit.isRemoved(d.data())) {...d.data(), 'id': d.id},
      ],
    );
  }

  /// The record's current `audit` field from the copy kept on the phone, or
  /// null when the phone has never seen the record (so it is new). Never
  /// waits on the network.
  Future<Object?> _existingAudit(DocumentReference<Json> ref) async {
    try {
      // A time the server has not confirmed yet is estimated, not blank,
      // so a record made offline keeps its creation time when edited.
      final snap = await ref.get(
        const GetOptions(
          source: Source.cache,
          serverTimestampBehavior: ServerTimestampBehavior.estimate,
        ),
      );
      return snap.data()?[Audit.field];
    } on FirebaseException {
      return null;
    }
  }

  void _add(
    WriteBatch batch,
    String collection,
    String id,
    Json data,
    Object? existing,
  ) {
    final uid = _uid;
    final saved = {...data, 'id': id};
    batch.set(_db.collection(collection).doc(id), {
      ...saved,
      Audit.field: Audit.stamp(uid: uid, existing: existing),
    });
    batch.set(
      _db.collection(Audit.activityLog).doc(),
      Audit.entry(
        uid: uid,
        action: existing == null ? 'create' : 'update',
        collection: collection,
        docId: id,
        data: saved,
      ),
    );
  }

  @override
  Future<void> put(String collection, String id, Json data) async {
    final existing = await _existingAudit(_db.collection(collection).doc(id));
    final batch = _db.batch();
    _add(batch, collection, id, data, existing);
    unawaited(batch.commit().catchError(_log));
  }

  @override
  Future<void> putAll(String collection, Map<String, Json> docs) async {
    final entries = docs.entries.toList();
    final existing = await Future.wait([
      for (final e in entries)
        _existingAudit(_db.collection(collection).doc(e.key)),
    ]);
    // A batch holds at most 500 writes; each record is two (itself and its
    // log entry).
    for (var i = 0; i < entries.length; i += 200) {
      final batch = _db.batch();
      for (var j = i; j < entries.length && j < i + 200; j++) {
        _add(batch, collection, entries[j].key, entries[j].value, existing[j]);
      }
      unawaited(batch.commit().catchError(_log));
    }
  }

  @override
  Future<void> delete(String collection, String id) {
    final uid = _uid;
    final batch = _db.batch()
      ..update(_db.collection(collection).doc(id), Audit.removal(uid))
      ..set(
        _db.collection(Audit.activityLog).doc(),
        Audit.entry(
          uid: uid,
          action: 'remove',
          collection: collection,
          docId: id,
        ),
      );
    unawaited(batch.commit().catchError(_log));
    return Future.value();
  }
}
