import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import 'admin_common.dart';

class ClassReport {
  const ClassReport({
    required this.schoolClass,
    required this.teacherName,
    required this.present,
    required this.recorded,
  });
  final SchoolClass schoolClass;
  final String teacherName;
  final int present;
  final int recorded;

  /// Null until some attendance has been recorded.
  double? get rate => recorded == 0 ? null : present / recorded;
}

class SchoolReport {
  const SchoolReport({
    required this.classes,
    required this.students,
    required this.teachers,
    required this.lessonOffDays,
  });
  final List<ClassReport> classes;
  final int students;
  final int teachers;

  /// School days of approved lesson-off requests.
  final int lessonOffDays;

  int get present => classes.fold(0, (n, c) => n + c.present);
  int get recorded => classes.fold(0, (n, c) => n + c.recorded);
  double? get rate => recorded == 0 ? null : present / recorded;
}

String percent(double? rate) => rate == null ? '–' : '${(rate * 100).round()}%';

/// Figures for one school, built from records the supervisor may read.
final schoolReportProvider = Provider.family<SchoolReport, String>((
  ref,
  schoolId,
) {
  final directory = ref.watch(educatorDirectoryProvider);
  final classes =
      ref.watch(schoolClassesProvider(schoolId)).value ?? const <SchoolClass>[];
  return SchoolReport(
    classes: [
      for (final c in classes)
        () {
          final records =
              ref.watch(attendanceProvider(c.id)).value ??
              const <StudentAttendance>[];
          return ClassReport(
            schoolClass: c,
            teacherName: directory[c.teacherId]?.fullName ?? 'Unknown teacher',
            present: records
                .where((a) => a.status == AttendanceStatus.present)
                .length,
            recorded: records.length,
          );
        }(),
    ],
    students:
        (ref.watch(schoolStudentsProvider(schoolId)).value ?? const <Student>[])
            .length,
    teachers: ref.watch(schoolTeachersProvider(schoolId)).length,
    lessonOffDays:
        (ref.watch(schoolLessonOffProvider(schoolId)).value ??
                const <LessonOffRequest>[])
            .where((r) => r.status == LessonOffStatus.approved)
            .fold(0, (n, r) => n + r.schoolDays),
  );
});

/// Figma: "Lead teacher view / school report" (Attendance and Class tabs).
/// The daily calendar and report comments in the design are not built yet.
class SchoolReportScreen extends ConsumerStatefulWidget {
  const SchoolReportScreen({super.key});

  @override
  ConsumerState<SchoolReportScreen> createState() => _SchoolReportState();
}

class _SchoolReportState extends ConsumerState<SchoolReportScreen> {
  bool _classTab = false;

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(adminSchoolProvider);
    if (school == null) {
      return const HeaderScaffold(
        title: 'School report',
        body: SchoolPickerCard(),
      );
    }
    final report = ref.watch(schoolReportProvider(school.id));

    Widget ring(double? rate, Color color) => SizedBox(
      width: 76,
      height: 76,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: CircularProgressIndicator(
              value: rate ?? 0,
              strokeWidth: 8,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.neutral200,
              color: color,
            ),
          ),
          Text(percent(rate), style: AppText.body(AppText.medium)),
        ],
      ),
    );

    Widget stat(String number, String label) => Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$number ', style: AppText.small(AppText.medium)),
          TextSpan(
            text: label,
            style: AppText.small().copyWith(color: AppColors.neutral500),
          ),
        ],
      ),
    );

    final attendance = [
      Text('Overview', style: AppText.h5()),
      const SizedBox(height: 12),
      AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Student (${report.students})',
                    key: const Key('report-students'),
                    style: AppText.body(AppText.medium),
                  ),
                  const SizedBox(height: 4),
                  stat(percent(report.rate), 'Avg attendance rate'),
                  stat('${report.recorded}', 'Attendance records'),
                ],
              ),
            ),
            ring(
              report.rate,
              report.rate == null
                  ? AppColors.neutral300
                  : attendanceColor(report.rate!),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Teacher (${report.teachers})',
              style: AppText.body(AppText.medium),
            ),
            const SizedBox(height: 4),
            stat('${report.classes.length}', 'Current classes'),
            stat('${report.lessonOffDays}', 'Lesson-off days approved'),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        '90% or higher is green, 80 to 90% yellow, below 80% red.',
        style: AppText.xSmall().copyWith(color: AppColors.neutral500),
      ),
    ];

    final classes = [
      if (report.classes.isEmpty)
        Text('No classes at this school yet.', style: AppText.body()),
      for (final c in report.classes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            key: Key('report-class-${c.schoolClass.id}'),
            onTap: () {
              ref.read(viewedClassProvider.notifier).open(c.schoolClass);
              context.go('/home');
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    c.schoolClass.subject == Subject.literacy
                        ? const IconBadge.green(
                            icon: Symbols.menu_book_rounded,
                            size: 40,
                          )
                        : const IconBadge.pink(
                            icon: Symbols.calculate_rounded,
                            size: 40,
                          ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c.schoolClass.subject.label} '
                            '(${c.schoolClass.session.shortLabel})',
                            style: AppText.body(AppText.medium),
                          ),
                          if (c.schoolClass.levels.isNotEmpty)
                            Text(
                              c.schoolClass.levels.join(', '),
                              style: AppText.small().copyWith(
                                color: AppColors.neutral500,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Symbols.chevron_right_rounded),
                  ],
                ),
                const SizedBox(height: 12),
                stat('Teacher', c.teacherName),
                Row(
                  children: [
                    Text(
                      'Avg attendance rate ',
                      style: AppText.small(AppText.medium),
                    ),
                    Text(
                      percent(c.rate),
                      style: AppText.small(AppText.bold).copyWith(
                        color: c.rate == null
                            ? AppColors.neutral500
                            : attendanceColor(c.rate!),
                      ),
                    ),
                    Text(
                      ' (${c.schoolClass.studentIds.length} students)',
                      style: AppText.small().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];

    return HeaderScaffold(
      title: 'School report',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SchoolPickerCard(),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Attendance')),
              ButtonSegment(value: true, label: Text('Class')),
            ],
            selected: {_classTab},
            onSelectionChanged: (s) => setState(() => _classTab = s.first),
          ),
          const SizedBox(height: 20),
          ...(_classTab ? classes : attendance),
        ],
      ),
    );
  }
}
