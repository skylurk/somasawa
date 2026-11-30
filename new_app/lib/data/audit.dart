import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/models/models.dart';

/// Who changed what, and when.
///
/// Two things are kept:
///
/// 1. An `audit` field on every record: who created it and when, who last
///    changed it and when, and, for records that are "removed", who removed
///    it and when. Removed records stay in the database so they can be
///    traced and restored; the app simply stops showing them.
/// 2. One entry in the [activityLog] collection for every change, holding
///    the record as it was saved. The previous entry for the same record is
///    its "before"; the first entry is its creation.
///
/// Times: `at`, `createdAt`, `updatedAt` and `deletedAt` are set by the
/// server, so a phone with the wrong date cannot falsify them. Because
/// teachers work offline, the server's time is when the change reached it,
/// which can be hours after it was made; `deviceAt` records the phone's own
/// clock at the moment of the change. Only admins can read the log
/// (firestore.rules).
abstract final class Audit {
  static const field = 'audit';
  static const activityLog = 'activityLog';
  static const signIns = 'signIns';

  static String get platform => kIsWeb
      ? 'web'
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'android',
          TargetPlatform.iOS => 'ios',
          _ => 'other',
        };

  /// The `audit` field for a save. [existing] is the record's current
  /// `audit` field, if the record already exists.
  static Json stamp({required String? uid, Object? existing}) {
    final was = existing is Map ? existing : const {};
    final isNew = was['createdAt'] == null && was['createdBy'] == null;
    return {
      'createdAt': isNew ? FieldValue.serverTimestamp() : was['createdAt'],
      'createdBy': isNew ? uid : was['createdBy'],
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
      'deviceAt': DateTime.now().toIso8601String(),
    };
  }

  /// True when a record has been removed (see [removal]).
  static bool isRemoved(Json data) {
    final a = data[field];
    return a is Map && a['deletedBy'] != null;
  }

  /// The field updates that mark a record as removed.
  static Map<String, Object?> removal(String? uid) => {
    '$field.deletedAt': FieldValue.serverTimestamp(),
    '$field.deletedBy': uid ?? 'unknown',
    '$field.updatedAt': FieldValue.serverTimestamp(),
    '$field.updatedBy': uid,
    '$field.deviceAt': DateTime.now().toIso8601String(),
  };

  /// A log entry. [action] is `create`, `update` or `remove`.
  static Json entry({
    required String? uid,
    required String action,
    required String collection,
    required String docId,
    Json? data,
  }) => {
    'at': FieldValue.serverTimestamp(),
    'deviceAt': DateTime.now().toIso8601String(),
    'by': uid,
    'platform': platform,
    'action': action,
    'collection': collection,
    'docId': docId,
    // Lets the log be filtered by school or class without opening `data`.
    'schoolId': ?data?['schoolId'],
    'classId': ?data?['classId'],
    'data': ?data,
  };
}
