import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models/models.dart';

/// Collection names. One place so the local store and Firestore agree.
abstract final class Col {
  static const classes = 'classes';
  static const students = 'students';
  static const groups = 'groups';
  static const objectives = 'objectives';
  static const activities = 'activities';
  static const studentAttendance = 'studentAttendance';
  static const teacherAttendance = 'teacherAttendance';
  static const lessonOff = 'lessonOffRequests';
  static const assessments = 'assessments';
  static const progressNotes = 'progressNotes';
  static const comments = 'comments';
  static const notifications = 'notifications';
  static const observations = 'observations';
}

/// The storage the app writes through. It is shaped like Firestore on
/// purpose: named collections of documents, live queries, and writes that
/// succeed immediately on the phone and sync later.
///
/// [LocalDocStore] keeps everything on the device. The Firestore
/// implementation will map each method one-to-one.
abstract interface class DocStore {
  /// Live contents of [collection], re-emitted after every write.
  /// [where] keeps documents whose fields equal the given values.
  Stream<List<Json>> watch(String collection, {Map<String, Object?> where});

  Future<void> put(String collection, String id, Json data);
  Future<void> putAll(String collection, Map<String, Json> docs);
  Future<void> delete(String collection, String id);
}

final _rng = Random.secure();
const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

/// Ids are made on the phone so records can be created offline.
String newId() =>
    List.generate(20, (_) => _alphabet[_rng.nextInt(_alphabet.length)]).join();

/// On-device store. Each collection is one JSON string in SharedPreferences,
/// which is plenty for one teacher's data during development.
class LocalDocStore implements DocStore {
  LocalDocStore(this._prefs);

  static const _prefix = 'doc.';
  final SharedPreferences _prefs;
  final _cache = <String, Map<String, Json>>{};
  final _changes = StreamController<String>.broadcast();

  Map<String, Json> _col(String collection) =>
      _cache.putIfAbsent(collection, () {
        final raw = _prefs.getString('$_prefix$collection');
        if (raw == null) return {};
        return (jsonDecode(raw) as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, (v as Map).cast<String, Object?>()),
        );
      });

  Future<void> _save(String collection) async {
    await _prefs.setString('$_prefix$collection', jsonEncode(_col(collection)));
    _changes.add(collection);
  }

  List<Json> _query(String collection, Map<String, Object?> where) => [
    for (final d in _col(collection).values)
      if (where.entries.every((e) => d[e.key] == e.value)) d,
  ];

  bool isEmpty(String collection) => _col(collection).isEmpty;

  @override
  Stream<List<Json>> watch(
    String collection, {
    Map<String, Object?> where = const {},
  }) {
    late StreamController<List<Json>> out;
    StreamSubscription<String>? sub;
    out = StreamController<List<Json>>(
      onListen: () {
        out.add(_query(collection, where));
        sub = _changes.stream
            .where((c) => c == collection)
            .listen((_) => out.add(_query(collection, where)));
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<void> put(String collection, String id, Json data) {
    _col(collection)[id] = {...data, 'id': id};
    return _save(collection);
  }

  @override
  Future<void> putAll(String collection, Map<String, Json> docs) {
    docs.forEach((id, data) => _col(collection)[id] = {...data, 'id': id});
    return _save(collection);
  }

  @override
  Future<void> delete(String collection, String id) {
    _col(collection).remove(id);
    return _save(collection);
  }
}
