import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_colors.dart';
import 'domain/models/models.dart';
import 'features/admin/educators_admin_screens.dart';
import 'features/admin/lesson_off_admin_screens.dart';
import 'features/admin/school_report_screen.dart';
import 'features/admin/schools_admin_screens.dart';
import 'features/admin/send_notification_screen.dart';
import 'features/admin/students_admin_screens.dart';
import 'features/admin/teachers_admin_screens.dart';
import 'features/agenda/add_activity_screen.dart';
import 'features/agenda/agenda_screen.dart';
import 'features/attendance/attendance_screen.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/new_password_screen.dart';
import 'features/curriculum/curriculum_screen.dart';
import 'features/curriculum/edit_class_screen.dart';
import 'features/curriculum/edit_students_screen.dart';
import 'features/curriculum/setup_class_screen.dart';
import 'features/curriculum/week_objectives_screen.dart';
import 'features/home/admin_screen.dart';
import 'features/home/home_screen.dart';
import 'features/home/lesson_off_screen.dart';
import 'features/home/notifications_screen.dart';
import 'features/home/profile_screen.dart';
import 'features/observation/observation_screens.dart';
import 'features/shell/app_shell.dart';
import 'features/student/roster_screen.dart';
import 'features/student/student_profile_screen.dart';

/// Where the signed-in state sends someone who is on [location].
/// Returns null to stay put. Kept pure so the rules can be unit-tested.
String? authRedirect({
  required String location,
  required bool restoring,
  required bool signedIn,
  required bool mustChangePassword,
  required bool isSupervisor,
  bool isCoordinator = false,
}) {
  if (restoring) return location == '/splash' ? null : '/splash';
  if (!signedIn) return location == '/login' ? null : '/login';
  if (mustChangePassword) {
    return location == '/new-password' ? null : '/new-password';
  }
  const signedOutOnly = ['/splash', '/login', '/new-password'];
  if (signedOutOnly.contains(location)) return '/home';
  // The admin area is for lead teachers, mentors and coordinators only.
  if (location.startsWith('/home/admin') && !isSupervisor) return '/home';
  // Schools and accounts are managed by program coordinators only.
  const coordinatorOnly = [
    '/home/admin/schools',
    '/home/admin/mentors',
    '/home/admin/educators',
  ];
  if (!isCoordinator && coordinatorOnly.any(location.startsWith)) {
    return '/home/admin';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final educator = auth.value;
      return authRedirect(
        location: state.matchedLocation,
        restoring: auth.isLoading && !auth.hasValue,
        signedIn: educator != null,
        mustChangePassword: educator?.mustChangePassword ?? false,
        isSupervisor: educator?.role.isSupervisor ?? false,
        isCoordinator: educator?.role == Role.programCoordinator,
      );
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/new-password',
        builder: (_, _) => const NewPasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'profile',
                    builder: (_, _) => const ProfileScreen(),
                    routes: [
                      GoRoute(
                        path: 'coaching/:obsId',
                        builder: (_, s) => ObservationViewScreen(
                          observationId: s.pathParameters['obsId']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'admin',
                    builder: (_, _) => const AdminScreen(),
                    routes: [
                      GoRoute(
                        path: 'schools',
                        builder: (_, _) => const SchoolListsScreen(),
                        routes: [
                          GoRoute(
                            path: 'new',
                            builder: (_, _) => const SchoolFormScreen(),
                          ),
                          GoRoute(
                            path: ':id',
                            builder: (_, s) => SchoolProfileScreen(
                              schoolId: s.pathParameters['id']!,
                            ),
                            routes: [
                              GoRoute(
                                path: 'edit',
                                builder: (_, s) => SchoolFormScreen(
                                  schoolId: s.pathParameters['id'],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'mentors',
                        builder: (_, _) => const MentorListsScreen(),
                      ),
                      GoRoute(
                        path: 'educators/new',
                        builder: (_, _) => const CreateEducatorScreen(),
                      ),
                      GoRoute(
                        path: 'educators/:id',
                        builder: (_, s) => EducatorProfileScreen(
                          educatorId: s.pathParameters['id']!,
                        ),
                        routes: [
                          GoRoute(
                            path: 'edit',
                            builder: (_, s) => EducatorEditScreen(
                              educatorId: s.pathParameters['id']!,
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'students',
                        builder: (_, _) => const StudentListsScreen(),
                        routes: [
                          GoRoute(
                            path: 'new',
                            builder: (_, _) => const CreateStudentScreen(),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'teachers',
                        builder: (_, _) => const TeacherListsScreen(),
                        routes: [
                          GoRoute(
                            path: ':id',
                            builder: (_, s) => TeacherProfileScreen(
                              teacherId: s.pathParameters['id']!,
                            ),
                            routes: [
                              GoRoute(
                                path: 'observe',
                                builder: (_, s) => ObservationFormScreen(
                                  teacherId: s.pathParameters['id']!,
                                ),
                              ),
                              GoRoute(
                                path: 'observations/:obsId',
                                builder: (_, s) => ObservationViewScreen(
                                  teacherId: s.pathParameters['id']!,
                                  observationId: s.pathParameters['obsId']!,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'lesson-off',
                        builder: (_, _) => const LessonOffRequestsScreen(),
                        routes: [
                          GoRoute(
                            path: ':id',
                            builder: (_, s) => LessonOffDetailScreen(
                              requestId: s.pathParameters['id']!,
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'report',
                        builder: (_, _) => const SchoolReportScreen(),
                      ),
                      GoRoute(
                        path: 'notify',
                        builder: (_, _) => const SendNotificationScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'lesson-off',
                    builder: (_, _) => const LessonOffScreen(),
                  ),
                  GoRoute(
                    path: 'notifications',
                    builder: (_, _) => const NotificationsScreen(),
                  ),
                  GoRoute(
                    path: 'attendance',
                    builder: (_, _) => const AttendanceScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/agenda',
                builder: (_, _) => const AgendaScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (_, state) => AddActivityScreen(
                      groupId: state.uri.queryParameters['group'],
                      objectiveId: state.uri.queryParameters['objective'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/curriculum',
                builder: (_, _) => const CurriculumScreen(),
                routes: [
                  GoRoute(
                    path: 'setup',
                    builder: (_, _) => const SetupClassScreen(),
                  ),
                  GoRoute(
                    path: 'edit',
                    builder: (_, _) => const EditClassScreen(),
                  ),
                  GoRoute(
                    path: 'students',
                    builder: (_, _) => const EditStudentsScreen(),
                  ),
                  GoRoute(
                    path: 'week/:n',
                    builder: (_, state) => WeekObjectivesScreen(
                      week: int.tryParse(state.pathParameters['n'] ?? '') ?? 0,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student',
                builder: (_, _) => const RosterScreen(),
                routes: [
                  GoRoute(
                    path: 'all',
                    builder: (_, _) =>
                        const StudentListsScreen(base: '/student/all'),
                    routes: [
                      GoRoute(
                        path: 'new',
                        builder: (_, _) =>
                            const CreateStudentScreen(base: '/student/all'),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'profile/:id',
                    builder: (_, s) => StudentProfileScreen(
                      studentId: s.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'attendance',
                        builder: (_, s) => StudentAttendanceScreen(
                          studentId: s.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: 'assessments',
                        builder: (_, s) => StudentAssessmentsScreen(
                          studentId: s.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: 'progress',
                        builder: (_, s) => StudentProgressScreen(
                          studentId: s.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppColors.primary500,
    body: Center(child: CircularProgressIndicator(color: AppColors.white)),
  );
}
