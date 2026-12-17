import 'package:flutter/material.dart';

import '../../ui/appearance_theme.dart';
import '../../ui/service_illustration.dart';
import '../../ui/ui_palette.dart';

import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../controllers/auth_controller.dart';

import '../../ui/roomradar_design.dart';

import '../../views/academic/academic_portal_view.dart';

import '../common/campus_services_screen.dart';
import '../common/weekly_timetable_screen.dart';
import '../common/classroom_availability_screen.dart';
import '../common/reservation_request_screen.dart';
import '../common/my_reservations_screen.dart';
import '../common/academic_profile_screen.dart';
import '../common/notification_center_screen.dart';

class FacultyDashboard extends StatelessWidget {
  const FacultyDashboard({super.key});

  // ==========================================
  // OPEN EXISTING FEATURE SCREEN
  // ==========================================

  void openScreen(BuildContext context, Widget screen) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  // ==========================================
  // OPEN WEEKLY TIMETABLE
  // ==========================================

  void openTimetable(BuildContext context) {
    openScreen(context, WeeklyTimetableScreen(role: 'faculty'));
  }

  // ==========================================
  // OPEN CLASSROOM FINDER
  // ==========================================

  void openClassroomFinder(BuildContext context) {
    openScreen(context, const ClassroomAvailabilityScreen());
  }

  // ==========================================
  // OPEN RESERVATION REQUEST
  // ==========================================

  void openReservationRequest(BuildContext context) {
    openScreen(context, const ReservationRequestScreen());
  }

  // ==========================================
  // OPEN MY RESERVATIONS
  // ==========================================

  void openMyReservations(BuildContext context) {
    openScreen(context, const MyReservationsScreen());
  }

  // ==========================================
  // OPEN ACADEMIC SERVICES
  // ==========================================

  void openAcademicServices(BuildContext context, String uid) {
    if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }

    openScreen(
      context,

      Scaffold(
        appBar: AppBar(
          title: const Text('Academic Services'),

          backgroundColor: UiPalette.of(context).primary,

          foregroundColor: UiPalette.of(context).onPrimary,
        ),

        body: AcademicPortalView(uid: uid, role: 'faculty', embedded: true),
      ),
    );
  }

  // ==========================================
  // OPEN NOTIFICATION CENTER
  // ==========================================

  void openNotifications(BuildContext context, String uid) {
    openScreen(
      context,

      NotificationCenterScreen(
        uid: uid,

        role: 'faculty',

        onOpenAcademics: () {
          if (!context.mounted) return;

          openAcademicServices(context, uid);
        },
      ),
    );
  }

  // ==========================================
  // OPEN FACULTY ACADEMIC PROFILE
  // ==========================================

  void openProfile(BuildContext context, String uid) {
    openScreen(context, AcademicProfileScreen(uid: uid, role: 'faculty'));
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  Future<void> logout(BuildContext context, AuthController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),

          content: const Text(
            'Are you sure you want to log out '
            'of your faculty account?',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },

              child: const Text('Cancel'),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: UiPalette.of(context).error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),

              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await controller.logout();

      if (!context.mounted) return;

      if (FirebaseAuth.instance.currentUser != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logout was not completed. Please try again.'),
          ),
        );
      }
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFB91C1C),

          content: Text(
            'Unable to log out. Please try again.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  // ==========================================
  // FACULTY WELCOME BANNER
  // ==========================================

  Widget welcomeBanner(BuildContext context, String uid) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(25),

      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            UiPalette.of(context).gradientEnd,
            UiPalette.of(context).primary,
            UiPalette.of(context).gradientEnd,
          ],

          begin: Alignment.topLeft,

          end: Alignment.bottomRight,
        ),

        borderRadius: BorderRadius.circular(RoomRadarDesign.radiusLG),
      ),

      child: LayoutBuilder(
        builder: (context, constraints) {
          final showIllustration = constraints.maxWidth >= 650;

          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),

                      decoration: BoxDecoration(
                        color: UiPalette.of(context).onPrimary
                            .withValues(alpha: 0.12),

                        borderRadius: BorderRadius.circular(8),
                      ),

                      child: Row(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          Icon(
                            Icons.verified,

                            color: UiPalette.of(context).onPrimary,

                            size: 18,
                          ),

                          SizedBox(width: 7),

                          Flexible(
                            child: Text(
                              'Approved Faculty',

                              style: TextStyle(
                                color: UiPalette.of(context).onPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 17),

                    Text(
                      'Welcome, Faculty!',

                      style: TextStyle(
                        color: UiPalette.of(context).onPrimary,

                        fontSize: 28,

                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      'Manage your teaching schedule, '
                      'academic services and campus '
                      'classroom reservations.',

                      style: TextStyle(
                        color: UiPalette.of(context).onPrimary
                            .withValues(alpha: 0.88),

                        fontSize: 14,

                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 20),

                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: UiPalette.of(context).onPrimary,

                        side: BorderSide(
                          color: UiPalette.of(context).onPrimary
                              .withValues(alpha: 0.6),
                        ),
                      ),

                      onPressed: () => openProfile(context, uid),

                      icon: const Icon(Icons.person_outline),

                      label: const Text('My Academic Profile'),
                    ),
                  ],
                ),
              ),

              if (showIllustration) ...[
                const SizedBox(width: 25),

                const ServiceIllustration(
                  assetPath: RoomRadarAssets.classroom,
                  fallbackIcon: Icons.co_present_outlined,
                  size: 150,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  // ==========================================
  // SECTION HEADING
  // ==========================================

  Widget sectionHeading(BuildContext context, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 27, bottom: 15),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            title,

            style: TextStyle(
              color: UiPalette.of(context).text,

              fontSize: 21,

              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            subtitle,

            style: TextStyle(fontSize: 13, color: UiPalette.of(context).muted),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ACCOUNT AND LOGOUT PANEL
  // ==========================================

  Widget accountPanel(
    BuildContext context,
    AuthController controller,
    User user,
  ) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: AppearanceTheme.panel(context),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'Account Information',

            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),

          const SizedBox(height: 15),

          Row(
            children: [
              CircleAvatar(
                radius: 23,

                backgroundColor: UiPalette.of(context).tint,

                child: Icon(
                  Icons.person_outline,

                  color: UiPalette.of(context).primary,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Text(
                      'Faculty Account',

                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      user.email ?? 'Email unavailable',

                      style: TextStyle(
                        color: UiPalette.of(context).muted,

                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          const Divider(),

          const SizedBox(height: 18),

          Obx(
            () => OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: UiPalette.of(context).error,
              ),

              onPressed: controller.isLoading.value
                  ? null
                  : () => logout(context, controller),

              icon: controller.isLoading.value
                  ? const SizedBox(
                      width: 18,

                      height: 18,

                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout),

              label: Text(
                controller.isLoading.value ? 'Logging out...' : 'Logout',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MAIN FACULTY DASHBOARD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(
        child: Text('Your session has expired. Please log in again.'),
      );
    }

    final uid = user.uid;

    // The main AcademicHomeShell already provides
    // the application header and navigation.
    //
    // Therefore, no additional AppBar is needed here.

    return ColoredBox(
      color: UiPalette.of(context).background,

      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),

          child: ListView(
            padding: const EdgeInsets.all(20),

            children: [
              welcomeBanner(context, uid),

              // ==================================
              // CAMPUS AND TEACHING SERVICES
              // ==================================
              sectionHeading(
                context,
                'Teaching & Campus Services',

                'Access your daily teaching resources',
              ),

              CampusServiceGrid(
                children: [
                  CampusServiceCard(
                    title: 'Weekly Timetable',

                    subtitle:
                        'View and search the active '
                        'weekly teaching timetable.',

                    icon: Icons.calendar_month_outlined,

                    color: UiPalette.of(context).primary,

                    onTap: () => openTimetable(context),
                  ),

                  CampusServiceCard(
                    title: 'Available Rooms',

                    subtitle:
                        'Find available classrooms '
                        'using intelligent search filters.',

                    icon: Icons.meeting_room_outlined,

                    color: UiPalette.of(context).success,

                    onTap: () => openClassroomFinder(context),
                  ),

                  CampusServiceCard(
                    title: 'Reserve Classroom',

                    subtitle:
                        'Schedule makeup lectures and '
                        'request suitable classrooms.',

                    icon: Icons.event_available_outlined,

                    color: UiPalette.of(context).warning,

                    onTap: () => openReservationRequest(context),
                  ),

                  CampusServiceCard(
                    title: 'My Reservations',

                    subtitle:
                        'Track, review and cancel '
                        'your classroom reservations.',

                    icon: Icons.bookmark_outline,

                    color: UiPalette.of(context).primary,

                    onTap: () => openMyReservations(context),
                  ),

                  CampusServiceCard(
                    title: 'Campus Services',

                    subtitle:
                        'Explore all campus space '
                        'management services.',

                    icon: Icons.apartment_outlined,
                    assetPath: RoomRadarAssets.classroom,

                    color: UiPalette.of(context).secondary,

                    onTap: () => openScreen(
                      context,

                      const CampusServicesScreen(role: 'faculty'),
                    ),
                  ),
                ],
              ),

              // ==================================
              // ACADEMIC MANAGEMENT SERVICES
              // ==================================
              sectionHeading(
                context,
                'Academic Management',

                'Manage academic activities and updates',
              ),

              CampusServiceGrid(
                children: [
                  CampusServiceCard(
                    title: 'Academic Services',

                    subtitle:
                        'Manage assignments, announcements, '
                        'attendance, results and exam schedules.',

                    icon: Icons.school_outlined,

                    color: UiPalette.of(context).primary,

                    onTap: () => openAcademicServices(context, uid),
                  ),

                  CampusServiceCard(
                    title: 'Notifications',

                    subtitle:
                        'View academic and reservation '
                        'notification history.',

                    icon: Icons.notifications_outlined,

                    color: UiPalette.of(context).secondary,

                    onTap: () => openNotifications(context, uid),
                  ),

                  CampusServiceCard(
                    title: 'My Academic Profile',

                    subtitle:
                        'Update department, designation '
                        'and personalized teaching schedule.',

                    icon: Icons.badge_outlined,

                    color: UiPalette.of(context).secondary,

                    onTap: () => openProfile(context, uid),
                  ),
                ],
              ),

              // ==================================
              // ACCOUNT MANAGEMENT
              // ==================================
              sectionHeading(
                context,
                'Account Settings',
                'Manage your faculty session',
              ),

              accountPanel(context, controller, user),

              const SizedBox(height: 30),

              Center(
                child: Text(
                  'RoomRadar Pro • Faculty Portal',

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 12,

                    color: UiPalette.of(context).muted,
                  ),
                ),
              ),

              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }
}
