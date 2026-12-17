import '../../services/supabase_service.dart';

import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../../controllers/auth_controller.dart';
import '../../models/user_model.dart';
import 'personal_notes_screen.dart';
import '../common/weekly_timetable_screen.dart';
import '../common/classroom_availability_screen.dart';
import '../common/reservation_request_screen.dart';
import '../common/notification_center_screen.dart';
import '../../views/academic/academic_portal_view.dart';
import '../common/campus_services_screen.dart';
import '../common/my_reservations_screen.dart';

class StudentDashboard extends StatelessWidget {
  final UserModel user;

  const StudentDashboard({super.key, required this.user});

  Future<void> logout(BuildContext context) async {
    final controller = Get.find<AuthController>();

    final error = await controller.logout();

    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void open(BuildContext context, Widget screen) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),

          child: ListView(
            padding: const EdgeInsets.all(20),

            children: [
              // Welcome section
              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(25),

                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      UiPalette.of(context).primary,
                      UiPalette.of(context).gradientEnd,
                    ],
                  ),

                  borderRadius: BorderRadius.circular(22),
                ),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Icon(
                      Icons.school_rounded,
                      size: 45,
                      color: UiPalette.of(context).onPrimary,
                    ),

                    const SizedBox(height: 15),

                    Text(
                      'Welcome back,',

                      style: TextStyle(
                        fontSize: 18,
                        color: UiPalette.of(context).onPrimary
                            .withValues(alpha: 0.88),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      user.fullName,

                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: UiPalette.of(context).onPrimary,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      user.email,

                      style: TextStyle(
                        color: UiPalette.of(context).onPrimary
                            .withValues(alpha: 0.88),
                      ),
                    ),

                    const SizedBox(height: 18),

                    Row(
                      children: [
                        Icon(
                          Icons.verified_user,
                          color: UiPalette.of(context).onPrimary,
                          size: 20,
                        ),

                        SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            'Verified Student Account',

                            style: TextStyle(
                              color: UiPalette.of(context).onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              const Text(
                'Academic Services',

                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 6),

              Text(
                'Manage your academic activities',
                style: TextStyle(color: UiPalette.of(context).muted),
              ),

              const SizedBox(height: 20),

              // Weekly Timetable
              serviceCard(
                context,
                'Weekly Timetable',
                'Monday to Friday class schedule',
                Icons.calendar_month,
                onTap: () =>
                    open(context, WeeklyTimetableScreen(role: 'student')),
              ),

              // Makeup Lectures
              serviceCard(
                context,
                'Makeup Lectures',
                'Request a room for a makeup lecture',
                Icons.event_available,
                onTap: () => open(context, const ReservationRequestScreen()),
              ),

              // Classroom Finder
              serviceCard(
                context,
                'Classroom Finder',
                'Find available classrooms',
                Icons.meeting_room_outlined,
                onTap: () => open(context, const ClassroomAvailabilityScreen()),
              ),

              // Notifications
              serviceCard(
                context,
                'Notifications',
                'Academic updates and announcements',
                Icons.notifications_outlined,
                onTap: () => open(
                  context,
                  NotificationCenterScreen(
                    uid: user.uid,
                    role: 'student',
                    onOpenAcademics: () {
                      if (!context.mounted) return;
                      open(
                        context,
                        Scaffold(
                          appBar: AppBar(title: const Text('Academics')),
                          body: AcademicPortalView(
                            uid: user.uid,
                            role: 'student',
                            embedded: true,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              serviceCard(
                context,
                'My Reservations',
                'Track and cancel bookings',
                Icons.bookmark_outline,
                onTap: () => open(context, const MyReservationsScreen()),
              ),

              // Personal Notes - SQLite
              serviceCard(
                context,
                'Personal Notes',
                'Create and manage offline academic notes',
                Icons.note_alt_outlined,

                onTap: () {
                  Navigator.push(
                    context,

                    MaterialPageRoute(
                      builder: (context) =>
                          PersonalNotesScreen(userId: user.uid),
                    ),
                  );
                },
              ),

              const SizedBox(height: 25),

              // Supabase secure connection test
              ElevatedButton.icon(
                onPressed: () async {
                  await SupabaseService().testAuthenticatedConnection();
                },
                icon: const Icon(Icons.cloud_done_outlined),
                label: const Text('Test Secure Connection'),
              ),

              const SizedBox(height: 15),

              // Logout button
              Obx(
                () => ElevatedButton.icon(
                  onPressed: controller.isLoading.value
                      ? null
                      : () => logout(context),

                  icon: const Icon(Icons.logout),

                  label: const Text('Logout'),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // Reusable Dashboard Card
  Widget serviceCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CampusServiceCard(
        title: title,
        subtitle: subtitle,
        icon: icon,
        color: Theme.of(context).colorScheme.primary,
        onTap:
            onTap ??
            () {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('$title is unavailable.')));
            },
      ),
    );
  }
}
