import 'package:flutter/material.dart';

import '../ui/ui_palette.dart';

class AuthLayout extends StatelessWidget {
  final Widget child;

  const AuthLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 900;

          return Row(
            children: [
              if (isDesktop) Expanded(flex: 5, child: brandingPanel(context)),

              Expanded(
                flex: 6,
                child: Container(
                  color: UiPalette.of(context).background,

                  padding: EdgeInsets.all(isDesktop ? 32 : 16),

                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),

                      child: Container(
                        width: double.infinity,

                        decoration: BoxDecoration(
                          color: UiPalette.of(context).surface,
                          borderRadius: BorderRadius.circular(26),

                          border: Border.all(
                            color: UiPalette.of(context).outline,
                          ),

                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 30,
                              offset: Offset(0, 12),
                            ),
                          ],
                        ),

                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget brandingPanel(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,

      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [
            UiPalette.of(context).primary,
            UiPalette.of(context).gradientEnd,
          ],
        ),
      ),

      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(48),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                padding: const EdgeInsets.all(18),

                decoration: BoxDecoration(
                  color: UiPalette.of(context).selection,

                  borderRadius: BorderRadius.circular(22),
                ),

                child: Icon(
                  Icons.calendar_month_rounded,
                  color: UiPalette.of(context).onPrimary,
                  size: 55,
                ),
              ),

              const SizedBox(height: 30),

              Text(
                'RoomRadar Pro',

                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  color: UiPalette.of(context).onPrimary,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Schedule Smarter.\nLearn Better.',

                style: TextStyle(
                  fontSize: 25,
                  color: UiPalette.of(context).onPrimary,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 28),

              Text(
                'Your intelligent academic scheduling '
                'and classroom reservation platform.',

                style: TextStyle(
                  color: UiPalette.of(context).onPrimary,
                  fontSize: 16,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 36),

              featureRow(
                context,
                Icons.calendar_view_week,
                'Smart Weekly Timetable',
              ),

              featureRow(
                context,
                Icons.meeting_room_outlined,
                'Classroom Availability',
              ),

              featureRow(
                context,
                Icons.event_available,
                'Makeup Lecture Scheduling',
              ),

              featureRow(
                context,
                Icons.notifications_active_outlined,
                'Real-Time Academic Updates',
              ),

              const SizedBox(height: 30),

              Divider(
                color: UiPalette.of(context).onPrimary.withValues(alpha: 0.16),
              ),

              const SizedBox(height: 15),

              Text(
                'COMSATS University Islamabad\n'
                'Sahiwal Campus',

                style: TextStyle(
                  fontSize: 16,
                  color: UiPalette.of(context).onPrimary
                      .withValues(alpha: 0.88),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget featureRow(BuildContext context, IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),

      child: Row(
        children: [
          Icon(icon, color: UiPalette.of(context).onPrimary, size: 25),

          const SizedBox(width: 15),

          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: UiPalette.of(context).onPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
