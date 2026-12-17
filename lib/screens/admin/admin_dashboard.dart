import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/faculty_approval_controller.dart';

import '../../ui/appearance_theme.dart';
import '../../ui/service_illustration.dart';

import 'manage_buildings_screen.dart';
import 'manage_classrooms_screen.dart';
import 'bulk_classroom_screen.dart';
import 'manage_timetable_screen.dart';
import 'manage_reservations_screen.dart';

import '../common/classroom_availability_screen.dart';
import '../common/campus_services_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final controller = FacultyApprovalController();

  final AuthController authController = Get.find<AuthController>();

  late Stream<QuerySnapshot<Map<String, dynamic>>> facultyStream;

  String? approvingUid;

  bool isLoggingOut = false;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    facultyStream = controller.pendingFaculty;
  }

  // ==========================================
  // REFRESH DASHBOARD
  // ==========================================

  Future<void> refreshDashboard() async {
    if (!mounted) return;

    setState(() {
      facultyStream = controller.pendingFaculty;
    });
  }

  // ==========================================
  // MESSAGE HANDLER
  // ==========================================

  void showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),

        backgroundColor: error
            ? const Color(0xFFB91C1C)
            : const Color(0xFF15803D),

        behavior: SnackBarBehavior.floating,

        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ==========================================
  // THEME-AWARE CONFIRMATION DIALOG
  // ==========================================

  Future<bool> confirm({
    required BuildContext dialogSource,
    required String title,
    required String message,
    required String button,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: dialogSource,

      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          title: Text(title),

          content: Text(message),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },

              child: const Text('Cancel'),
            ),

            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: scheme.error,

                      foregroundColor: scheme.onError,
                    )
                  : null,

              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              child: Text(button),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ==========================================
  // FACULTY APPROVAL
  // ==========================================

  Future<void> approveFaculty(
    BuildContext dialogSource,
    String uid,
    String name,
  ) async {
    if (approvingUid != null || isLoggingOut) {
      return;
    }

    final confirmed = await confirm(
      dialogSource: dialogSource,

      title: 'Approve Faculty',

      message:
          'Do you want to approve $name and allow '
          'access to the Faculty Portal?',

      button: 'Approve',
    );

    if (!confirmed || !mounted || approvingUid != null || isLoggingOut) {
      return;
    }

    setState(() {
      approvingUid = uid;
    });

    try {
      await controller.approveFaculty(uid);

      showMessage('$name approved successfully.');
    } catch (_) {
      showMessage('Faculty approval failed. Please try again.', error: true);
    } finally {
      if (mounted) {
        setState(() {
          approvingUid = null;
        });
      }
    }
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  Future<void> logout(BuildContext dialogSource) async {
    if (isLoggingOut || approvingUid != null) {
      return;
    }

    final confirmed = await confirm(
      dialogSource: dialogSource,

      title: 'Logout',

      message:
          'Are you sure you want to log out '
          'of your administrator account?',

      button: 'Logout',

      destructive: true,
    );

    if (!confirmed || !mounted || isLoggingOut || approvingUid != null) {
      return;
    }

    setState(() {
      isLoggingOut = true;
    });

    try {
      await authController.logout();

      if (!mounted) return;

      if (FirebaseAuth.instance.currentUser != null) {
        showMessage('Logout was not completed. Please try again.', error: true);
      }
    } catch (_) {
      showMessage('Logout failed. Please try again.', error: true);
    } finally {
      if (mounted) {
        setState(() {
          isLoggingOut = false;
        });
      }
    }
  }

  // ==========================================
  // SCREEN NAVIGATION
  // ==========================================

  void openScreen(Widget screen) {
    if (isLoggingOut) return;

    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  // ==========================================
  // THEME-AWARE WELCOME BANNER
  // ==========================================

  Widget welcomeCard(BuildContext context) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final gradientEnd = Color.lerp(
      scheme.primary,

      dark ? Colors.white : Colors.black,

      0.12,
    )!;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(26),

      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, gradientEnd],

          begin: Alignment.topLeft,

          end: Alignment.bottomRight,
        ),

        borderRadius: BorderRadius.circular(24),
      ),

      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 600;

          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),

                      decoration: BoxDecoration(
                        color: scheme.onPrimary.withValues(alpha: 0.12),

                        borderRadius: BorderRadius.circular(10),
                      ),

                      child: Row(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          Icon(
                            Icons.admin_panel_settings_outlined,

                            color: scheme.onPrimary,

                            size: 20,
                          ),

                          const SizedBox(width: 8),

                          Flexible(
                            child: Text(
                              'Administrator Workspace',

                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onPrimary,

                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Text(
                      'Welcome, Administrator!',

                      style: theme.textTheme.headlineLarge?.copyWith(
                        color: scheme.onPrimary,

                        fontSize: wide ? 30 : 24,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      'Manage university classrooms, '
                      'dynamic timetables, faculty accounts '
                      'and classroom reservations.',

                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimary,

                        height: 1.6,
                      ),
                    ),

                    const SizedBox(height: 18),

                    Text(
                      'Intelligent Campus Space Management',

                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimary,

                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 22),

                    Wrap(
                      spacing: 12,
                      runSpacing: 10,

                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.onPrimary,

                            side: BorderSide(
                              color: scheme.onPrimary.withValues(alpha: 0.6),
                            ),
                          ),

                          onPressed: isLoggingOut ? null : refreshDashboard,

                          icon: const Icon(Icons.refresh),

                          label: const Text('Refresh Dashboard'),
                        ),

                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.onPrimary,

                            side: BorderSide(
                              color: scheme.onPrimary.withValues(alpha: 0.6),
                            ),
                          ),

                          onPressed: isLoggingOut || approvingUid != null
                              ? null
                              : () => logout(context),

                          icon: const Icon(Icons.logout),

                          label: Text(
                            isLoggingOut ? 'Logging out...' : 'Logout',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (wide) ...[
                const SizedBox(width: 24),

                const ServiceIllustration(
                  assetPath: RoomRadarAssets.classroom,

                  fallbackIcon: Icons.admin_panel_settings,

                  size: 170,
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
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 16),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 5,

            height: 38,

            decoration: BoxDecoration(
              color: scheme.primary,

              borderRadius: BorderRadius.circular(5),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(title, style: theme.textTheme.titleLarge),

                const SizedBox(height: 5),

                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CAMPUS MANAGEMENT SERVICES
  // ==========================================

  Widget campusManagement(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return CampusServiceGrid(
      children: [
        // BUILDINGS AND FLOORS

        CampusServiceCard(
          title: 'Buildings & Floors',

          subtitle:
              'Manage university buildings '
              'and campus floors.',

          icon: Icons.apartment_outlined,

          color: scheme.primary,

          onTap: () => openScreen(ManageBuildingsScreen()),
        ),

        // ADD CLASSROOM
        CampusServiceCard(
          title: 'Add Classroom',

          subtitle: 'Register a new university classroom.',

          icon: Icons.add_business_outlined,

          assetPath: RoomRadarAssets.classroom,

          color: const Color(0xFF059669),

          onTap: () => openScreen(const ClassroomEditorScreen()),
        ),

        // CLASSROOM MANAGEMENT
        CampusServiceCard(
          title: 'Classroom Management',

          subtitle:
              'View classrooms and configure '
              'capacity and equipment.',

          icon: Icons.meeting_room_outlined,

          assetPath: RoomRadarAssets.classroom,

          color: scheme.primary,

          onTap: () => openScreen(const ManageClassroomsScreen()),
        ),

        // BULK CONFIGURATION
        CampusServiceCard(
          title: 'Bulk Classroom Configuration',

          subtitle:
              'Configure classroom locations, '
              'equipment and availability status.',

          icon: Icons.settings_suggest_outlined,

          color: scheme.tertiary,

          onTap: () => openScreen(const BulkClassroomScreen()),
        ),
      ],
    );
  }

  // ==========================================
  // SCHEDULING AND RESERVATIONS
  // ==========================================

  Widget schedulingManagement(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return CampusServiceGrid(
      children: [
        // TIMETABLE MANAGEMENT

        CampusServiceCard(
          title: 'Timetable Management',

          subtitle:
              'Upload PDF timetables, publish '
              'and manage timetable versions.',

          icon: Icons.calendar_month_outlined,

          assetPath: RoomRadarAssets.timetable,

          color: scheme.primary,

          onTap: () => openScreen(const ManageTimetableScreen()),
        ),

        // CLASSROOM AVAILABILITY
        CampusServiceCard(
          title: 'Classroom Availability',

          subtitle:
              'Monitor free, occupied, reserved '
              'and unavailable classrooms.',

          icon: Icons.meeting_room_outlined,

          assetPath: RoomRadarAssets.classroom,

          color: const Color(0xFF059669),

          onTap: () => openScreen(const ClassroomAvailabilityScreen()),
        ),

        // ROOM RESERVATIONS
        CampusServiceCard(
          title: 'Room Reservations',

          subtitle:
              'Review, approve and reject '
              'classroom reservation requests.',

          icon: Icons.event_available_outlined,

          assetPath: RoomRadarAssets.reservation,

          color: const Color(0xFFB45309),

          onTap: () => openScreen(const ManageReservationsScreen()),
        ),
      ],
    );
  }

  // ==========================================
  // LOADING STATE
  // ==========================================

  Widget loadingPanel(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(30),

      decoration: AppearanceTheme.panel(context),

      child: Column(
        children: [
          const CircularProgressIndicator(),

          const SizedBox(height: 15),

          Text('Loading faculty requests...', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget errorPanel(BuildContext context) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(24),

      decoration: AppearanceTheme.panel(context),

      child: Column(
        children: [
          Icon(Icons.error_outline, color: scheme.error, size: 45),

          const SizedBox(height: 12),

          Text(
            'Unable to load faculty requests.',

            style: theme.textTheme.titleMedium,

            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 15),

          OutlinedButton.icon(
            onPressed: refreshDashboard,

            icon: const Icon(Icons.refresh),

            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY FACULTY REQUESTS
  // ==========================================

  Widget emptyFacultyRequests(BuildContext context) {
    final theme = Theme.of(context);

    final dark = theme.brightness == Brightness.dark;

    final successColor = dark
        ? const Color(0xFF86EFAC)
        : const Color(0xFF15803D);

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(28),

      decoration: AppearanceTheme.panel(context),

      child: Column(
        children: [
          Container(
            width: 80,

            height: 80,

            decoration: BoxDecoration(
              color: successColor.withValues(alpha: 0.12),

              shape: BoxShape.circle,
            ),

            child: Icon(
              Icons.check_circle_outline,

              color: successColor,

              size: 45,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            'No Pending Faculty Requests',

            textAlign: TextAlign.center,

            style: theme.textTheme.titleLarge,
          ),

          const SizedBox(height: 8),

          Text(
            'All current faculty approval requests '
            'have been processed.',

            textAlign: TextAlign.center,

            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // INDIVIDUAL FACULTY REQUEST CARD
  // ==========================================

  Widget facultyRequestCard(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final data = document.data();

    final name = data['fullName']?.toString() ?? 'Faculty Member';

    final email = data['email']?.toString() ?? 'No email';

    final isApproving = approvingUid == document.id;

    final warningColor = dark
        ? const Color(0xFFFCD34D)
        : const Color(0xFFB45309);

    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(bottom: 14),

      padding: const EdgeInsets.all(20),

      decoration: AppearanceTheme.panel(context),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              CircleAvatar(
                radius: 27,

                backgroundColor: scheme.primaryContainer,

                child: Icon(
                  Icons.person_outline,

                  size: 28,

                  color: scheme.onPrimaryContainer,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(name, style: theme.textTheme.titleMedium),

                    const SizedBox(height: 6),

                    Text(email, style: theme.textTheme.bodySmall),

                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,

                        vertical: 6,
                      ),

                      decoration: BoxDecoration(
                        color: warningColor.withValues(alpha: 0.12),

                        borderRadius: BorderRadius.circular(8),
                      ),

                      child: Text(
                        'Pending Approval',

                        style: TextStyle(
                          color: warningColor,

                          fontSize: 12,

                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          const Divider(),

          const SizedBox(height: 18),

          SizedBox(
            width: double.infinity,

            child: FilledButton.icon(
              onPressed: approvingUid != null || isLoggingOut
                  ? null
                  : () => approveFaculty(context, document.id, name),

              icon: isApproving
                  ? const SizedBox(
                      width: 18,

                      height: 18,

                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.verified_outlined),

              label: Text(isApproving ? 'Approving...' : 'Approve Faculty'),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // REAL-TIME FACULTY APPROVAL REQUESTS
  // ==========================================

  Widget facultyRequests() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: facultyStream,

      builder: (context, snapshot) {
        final theme = Theme.of(context);

        if (snapshot.hasError) {
          return errorPanel(context);
        }

        if (!snapshot.hasData) {
          return loadingPanel(context);
        }

        final faculty = snapshot.data!.docs;

        final cached =
            snapshot.data!.metadata.isFromCache ||
            snapshot.data!.metadata.hasPendingWrites;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            if (cached)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),

                child: Text(
                  'Showing cached faculty records. '
                  'The latest status may not be available.',

                  style: theme.textTheme.bodySmall,
                ),
              ),

            if (faculty.isEmpty)
              if (cached)
                Container(
                  width: double.infinity,

                  padding: const EdgeInsets.all(20),

                  decoration: AppearanceTheme.panel(context),

                  child: const Text(
                    'Unable to verify whether any faculty '
                    'requests are currently pending.',
                  ),
                )
              else
                emptyFacultyRequests(context)
            else
              for (final document in faculty)
                facultyRequestCard(context, document),
          ],
        );
      },
    );
  }

  // ==========================================
  // COMPLETE ADMIN DASHBOARD CONTENT
  // ==========================================

  Widget buildDashboard(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: theme.scaffoldBackgroundColor,

      child: SizedBox.expand(
        child: RefreshIndicator(
          onRefresh: refreshDashboard,

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),

              child: LayoutBuilder(
                builder: (context, constraints) {
                  final padding = constraints.maxWidth >= 700 ? 24.0 : 14.0;

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),

                    padding: EdgeInsets.all(padding),

                    children: [
                      // ==================================
                      // WELCOME BANNER
                      // ==================================

                      welcomeCard(context),

                      // ==================================
                      // CAMPUS MANAGEMENT
                      // ==================================
                      sectionHeading(
                        context,

                        'Campus Management',

                        'Manage buildings, classrooms '
                            'and equipment.',
                      ),

                      campusManagement(context),

                      // ==================================
                      // SCHEDULING
                      // ==================================
                      sectionHeading(
                        context,

                        'Scheduling & Reservations',

                        'Manage timetables, availability '
                            'and reservation requests.',
                      ),

                      schedulingManagement(context),

                      // ==================================
                      // FACULTY APPROVALS
                      // ==================================
                      sectionHeading(
                        context,

                        'Faculty Approval Requests',

                        'Review and approve '
                            'registered faculty accounts.',
                      ),

                      facultyRequests(),

                      const SizedBox(height: 30),

                      Center(
                        child: Text(
                          'RoomRadar Pro • Administration Portal',

                          textAlign: TextAlign.center,

                          style: theme.textTheme.bodySmall,
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // REACTIVE APPEARANCE INTEGRATION
  // ==========================================

  @override
  Widget build(BuildContext context) => buildDashboard(context);
}
