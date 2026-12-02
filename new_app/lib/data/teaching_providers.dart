import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/models.dart';
import '../features/auth/auth_controller.dart';
import 'auth_repository.dart';
import 'doc_store.dart';
import 'providers.dart';
import 'teaching_repository.dart';

/// Overridden in `main.dart` and in tests.
final docStoreProvider = Provider<DocStore>(
  (ref) => throw UnimplementedError('docStoreProvider not overridden'),
);

final teachingRepositoryProvider = Provider<TeachingRepository>(
  (ref) => TeachingRepository(ref.watch(docStoreProvider)),
);

/// "Now", injectable so tests can pin the date.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The signed-in educator's classes that are not archived, newest first.
final myClassesProvider = StreamProvider<List<SchoolClass>>((ref) {
  final educator = ref.watch(currentEducatorProvider);
  if (educator == null) return Stream.value(const []);
  return ref
      .watch(teachingRepositoryProvider)
      .classesOf(educator.id)
      .map((all) => all.where((c) => !c.archived).toList());
});

/// Classes the educator has archived, newest first.
final myPastClassesProvider = StreamProvider<List<SchoolClass>>((ref) {
  final educator = ref.watch(currentEducatorProvider);
  if (educator == null) return Stream.value(const []);
  return ref
      .watch(teachingRepositoryProvider)
      .classesOf(educator.id)
      .map((all) => all.where((c) => c.archived).toList());
});

class SelectedClassId extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String id) => state = id;
}

/// Which class the tabs are showing. Null means "the newest one".
final selectedClassIdProvider = NotifierProvider<SelectedClassId, String?>(
  SelectedClassId.new,
);

class ViewedClass extends Notifier<SchoolClass?> {
  @override
  SchoolClass? build() => null;
  void open(SchoolClass c) => state = c;
  void exit() => state = null;
}

/// A teacher's class a supervisor has opened in "view mode", or null.
final viewedClassProvider = NotifierProvider<ViewedClass, SchoolClass?>(
  ViewedClass.new,
);

/// True while a supervisor is looking at someone else's class. The tabs then
/// show that class, read-only apart from attendance (to cover an absence).
final isViewModeProvider = Provider<bool>(
  (ref) => ref.watch(viewedClassProvider) != null,
);

/// The class the tabs are showing: the one being viewed, else your own.
final currentClassProvider = Provider<SchoolClass?>((ref) {
  final viewed = ref.watch(viewedClassProvider);
  if (viewed != null) {
    // Follow live changes to the class while it is being viewed.
    final live = ref.watch(schoolClassesProvider(viewed.schoolId)).value;
    return live?.where((c) => c.id == viewed.id).firstOrNull ?? viewed;
  }
  final classes = ref.watch(myClassesProvider).value ?? const <SchoolClass>[];
  if (classes.isEmpty) return null;
  final id = ref.watch(selectedClassIdProvider);
  return classes.firstWhere((c) => c.id == id, orElse: () => classes.first);
});

final schoolClassesProvider = StreamProvider.family<List<SchoolClass>, String>(
  (ref, schoolId) =>
      ref.watch(teachingRepositoryProvider).classesOfSchool(schoolId),
);

/// A teacher's observations as a supervisor of [schoolId] sees them.
final observationsProvider =
    StreamProvider.family<
      List<Observation>,
      ({String teacherId, String schoolId})
    >(
      (ref, key) => ref
          .watch(teachingRepositoryProvider)
          .observationsOf(key.teacherId, schoolId: key.schoolId),
    );

/// The signed-in educator's own observation and coaching records.
final myObservationsProvider = StreamProvider<List<Observation>>((ref) {
  final e = ref.watch(currentEducatorProvider);
  if (e == null) return Stream.value(const []);
  return ref.watch(teachingRepositoryProvider).observationsOf(e.id);
});

final schoolLessonOffProvider =
    StreamProvider.family<List<LessonOffRequest>, String>(
      (ref, schoolId) =>
          ref.watch(teachingRepositoryProvider).lessonOffOfSchool(schoolId),
    );

class AdminSchoolId extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String id) => state = id;
}

/// The school a supervisor's admin pages are showing. Null means "my first".
final adminSchoolIdProvider = NotifierProvider<AdminSchoolId, String?>(
  AdminSchoolId.new,
);

final adminSchoolProvider = Provider<School?>((ref) {
  final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
  if (schools.isEmpty) return null;
  final id = ref.watch(adminSchoolIdProvider);
  return schools.firstWhere((s) => s.id == id, orElse: () => schools.first);
});

/// Every school, inactivated ones included. Program coordinators only.
final allSchoolsProvider = FutureProvider<List<School>>((ref) {
  if (ref.watch(currentEducatorProvider) == null) return const [];
  return ref.watch(schoolRepositoryProvider).allSchools();
});

/// Every educator, inactivated ones included. Program coordinators only.
final allEducatorsProvider = FutureProvider<List<Educator>>((ref) {
  if (ref.watch(currentEducatorProvider) == null) return const [];
  return ref.watch(schoolRepositoryProvider).allEducators();
});

/// Call after a coordinator changes a school or an account, so every list
/// that shows schools or people is read again.
void refreshDirectory(WidgetRef ref) {
  ref.invalidate(allSchoolsProvider);
  ref.invalidate(allEducatorsProvider);
  ref.invalidate(mySchoolsProvider);
  ref.invalidate(colleaguesProvider);
}

String adminFailureMessage(AdminFailure failure) => switch (failure) {
  AdminFailure.usernameTaken => 'This username already exist. Please modify.',
  AdminFailure.weakPassword => 'Use at least 8 characters.',
  AdminFailure.offline => 'You need an internet connection to do this.',
  AdminFailure.signUpDisabled =>
    'Creating accounts is switched off for this project. Ask the person '
        'who manages the SomaSawa database to switch it on.',
  AdminFailure.notAllowed => 'Only a program coordinator can do this.',
};

/// Everyone the signed-in educator can look up, including themselves,
/// by id.
final educatorDirectoryProvider = Provider<Map<String, Educator>>((ref) {
  final me = ref.watch(currentEducatorProvider);
  final others = ref.watch(colleaguesProvider).value ?? const <Educator>[];
  final byId = {for (final e in others) e.id: e};
  if (me != null) byId[me.id] = me;
  return byId;
});

/// Teachers and lead teachers of a school, sorted by name.
final schoolTeachersProvider = Provider.family<List<Educator>, String>((
  ref,
  schoolId,
) {
  final all = ref.watch(educatorDirectoryProvider).values;
  return all
      .where(
        (e) =>
            (e.role == Role.teacher || e.role == Role.leadTeacher) &&
            e.schoolIds.contains(schoolId),
      )
      .toList()
    ..sort((a, b) => a.fullName.compareTo(b.fullName));
});

final schoolStudentsProvider = StreamProvider.family<List<Student>, String>(
  (ref, schoolId) =>
      ref.watch(teachingRepositoryProvider).studentsOfSchool(schoolId),
);

/// Students enrolled in the current class, sorted by name.
final classStudentsProvider = Provider<List<Student>>((ref) {
  final c = ref.watch(currentClassProvider);
  if (c == null) return const [];
  final all =
      ref.watch(schoolStudentsProvider(c.schoolId)).value ?? const <Student>[];
  final ids = c.studentIds.toSet();
  return all.where((s) => ids.contains(s.id)).toList();
});

final objectivesProvider = StreamProvider.family<List<WeeklyObjective>, String>(
  (ref, classId) => ref.watch(teachingRepositoryProvider).objectivesOf(classId),
);

final groupsProvider = StreamProvider.family<List<StudentGroup>, String>(
  (ref, classId) => ref.watch(teachingRepositoryProvider).groupsOf(classId),
);

final activitiesProvider = StreamProvider.family<List<DailyActivity>, String>(
  (ref, classId) => ref.watch(teachingRepositoryProvider).activitiesOf(classId),
);

final attendanceProvider =
    StreamProvider.family<List<StudentAttendance>, String>(
      (ref, classId) =>
          ref.watch(teachingRepositoryProvider).attendanceOf(classId),
    );

final myHoursProvider = StreamProvider<List<TeacherAttendance>>((ref) {
  final e = ref.watch(currentEducatorProvider);
  if (e == null) return Stream.value(const []);
  return ref.watch(teachingRepositoryProvider).hoursOf(e.id);
});

final myLessonOffProvider = StreamProvider<List<LessonOffRequest>>((ref) {
  final e = ref.watch(currentEducatorProvider);
  if (e == null) return Stream.value(const []);
  return ref.watch(teachingRepositoryProvider).lessonOffOf(e.id);
});

final assessmentsProvider = StreamProvider.family<List<Assessment>, String>(
  (ref, classId) =>
      ref.watch(teachingRepositoryProvider).assessmentsOf(classId),
);

final progressNotesProvider = StreamProvider.family<List<ProgressNote>, String>(
  (ref, classId) =>
      ref.watch(teachingRepositoryProvider).progressNotesOf(classId),
);

final commentsProvider =
    StreamProvider.family<List<Comment>, ({String classId, String targetId})>(
      (ref, key) => ref
          .watch(teachingRepositoryProvider)
          .commentsOn(key.classId, key.targetId),
    );

final myNotificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final e = ref.watch(currentEducatorProvider);
  if (e == null) return Stream.value(const []);
  return ref.watch(teachingRepositoryProvider).notificationsOf(e.id);
});

/// Other educators who can be @tagged, sorted by name.
final colleaguesProvider = FutureProvider<List<Educator>>((ref) {
  final e = ref.watch(currentEducatorProvider);
  if (e == null) return const [];
  return ref.watch(schoolRepositoryProvider).colleaguesOf(e);
});

/// The teacher's own past wording, offered as suggestions while typing.
final objectivePhrasesProvider = Provider<List<String>>((ref) {
  final classes = ref.watch(myClassesProvider).value ?? const <SchoolClass>[];
  final seen = <String>{};
  for (final c in classes) {
    for (final o
        in ref.watch(objectivesProvider(c.id)).value ??
            const <WeeklyObjective>[]) {
      seen.add(o.text);
    }
  }
  return seen.toList()..sort();
});

final activityPhrasesProvider = Provider<List<String>>((ref) {
  final classes = ref.watch(myClassesProvider).value ?? const <SchoolClass>[];
  final seen = <String>{};
  for (final c in classes) {
    for (final a
        in ref.watch(activitiesProvider(c.id)).value ??
            const <DailyActivity>[]) {
      seen.add(a.text);
    }
  }
  return seen.toList()..sort();
});
