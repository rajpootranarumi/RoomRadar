import 'package:flutter/material.dart';

import '../../ui/service_illustration.dart';

import 'weekly_timetable_screen.dart';
import 'classroom_availability_screen.dart';
import 'reservation_request_screen.dart';
import 'my_reservations_screen.dart';

// ==========================================
// CAMPUS SERVICES SCREEN
// ==========================================

class CampusServicesScreen extends StatelessWidget {
  final String role;

  final bool embedded;

  const CampusServicesScreen({
    super.key,
    required this.role,
    this.embedded = false,
  });

  bool get isFaculty => role == 'faculty';

  // ==========================================
  // OPEN EXISTING SCREENS
  // ==========================================

  void openScreen(BuildContext context, Widget screen) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  // ==========================================
  // PROFESSIONAL WELCOME BANNER
  // ==========================================

  Widget welcomeBanner(BuildContext context) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    final gradientEnd = Color.lerp(
      scheme.primary,

      theme.brightness == Brightness.dark ? Colors.white : Colors.black,

      0.15,
    )!;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(28),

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
                    Text(
                      isFaculty ? 'Faculty Workspace' : 'Student Workspace',

                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimary,

                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 18),

                    Text(
                      'Explore Your Campus',

                      style: theme.textTheme.headlineLarge?.copyWith(
                        color: scheme.onPrimary,

                        fontSize: wide ? 30 : 24,

                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      'Find available classrooms, explore '
                      'weekly timetables and schedule '
                      'makeup lectures with RoomRadar Pro.',

                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimary,

                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),

              if (wide) ...[
                const SizedBox(width: 25),

                const ServiceIllustration(
                  assetPath: RoomRadarAssets.classroom,

                  fallbackIcon: Icons.apartment_rounded,

                  size: 165,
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

            height: 34,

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
  // MAIN CAMPUS CONTENT
  // ==========================================

  Widget buildContent(BuildContext context) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    return ColoredBox(
      color: theme.scaffoldBackgroundColor,

      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),

          child: ListView(
            padding: const EdgeInsets.all(20),

            children: [
              welcomeBanner(context),

              // ==================================
              // TIMETABLE AND CLASSROOM SERVICES
              // ==================================
              sectionHeading(
                context,

                'Timetables & Classrooms',

                'Explore your campus academic resources',
              ),

              CampusServiceGrid(
                children: [
                  CampusServiceCard(
                    title: 'Weekly Timetable',

                    subtitle:
                        'Search lectures by teacher, '
                        'section, subject or classroom.',

                    icon: Icons.calendar_month_outlined,

                    assetPath: RoomRadarAssets.timetable,

                    color: scheme.primary,

                    onTap: () =>
                        openScreen(context, WeeklyTimetableScreen(role: role)),
                  ),

                  CampusServiceCard(
                    title: 'Intelligent Classroom Finder',

                    subtitle:
                        'Find classrooms by capacity, '
                        'equipment, location and availability.',

                    icon: Icons.meeting_room_outlined,

                    assetPath: RoomRadarAssets.classroom,

                    color: const Color(0xFF059669),

                    onTap: () => openScreen(
                      context,

                      const ClassroomAvailabilityScreen(),
                    ),
                  ),
                ],
              ),

              // ==================================
              // RESERVATION SERVICES
              // ==================================
              sectionHeading(
                context,

                'Scheduling & Reservations',

                'Manage makeup lectures and classroom bookings',
              ),

              CampusServiceGrid(
                children: [
                  CampusServiceCard(
                    title: 'Makeup Lecture Request',

                    subtitle:
                        'Find a suitable classroom and '
                        'submit a reservation request.',

                    icon: Icons.event_available_outlined,

                    assetPath: RoomRadarAssets.reservation,

                    color: const Color(0xFFB45309),

                    onTap: () =>
                        openScreen(context, const ReservationRequestScreen()),
                  ),

                  CampusServiceCard(
                    title: 'My Reservations',

                    subtitle:
                        'Track, review and cancel your '
                        'classroom reservations.',

                    icon: Icons.bookmark_outline,

                    assetPath: RoomRadarAssets.booking,

                    color: scheme.primary,

                    onTap: () =>
                        openScreen(context, const MyReservationsScreen()),
                  ),
                ],
              ),

              const SizedBox(height: 35),

              Center(
                child: Text(
                  'RoomRadar Pro • Intelligent Campus Space Finder',

                  textAlign: TextAlign.center,

                  style: theme.textTheme.bodySmall,
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // EMBEDDED OR STANDALONE PAGE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    if (embedded) {
      return buildContent(context);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Campus Services')),
      body: buildContent(context),
    );
  }
}

// ==========================================
// RESPONSIVE SERVICE GRID
// ==========================================

class CampusServiceGrid extends StatelessWidget {
  final List<Widget> children;

  const CampusServiceGrid({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final preferredColumns = width >= 1250
            ? 3
            : width >= 680
            ? 2
            : 1;

        final columns = preferredColumns > children.length
            ? children.length
            : preferredColumns;

        const gap = 18.0;

        final cardWidth = (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,

          runSpacing: gap,

          children: [
            for (final child in children)
              SizedBox(width: cardWidth, child: child),
          ],
        );
      },
    );
  }
}

// ==========================================
// PROFESSIONAL ILLUSTRATED SERVICE CARD
// ==========================================

class CampusServiceCard extends StatefulWidget {
  final String title;

  final String subtitle;

  final IconData icon;

  final Color color;

  final String? assetPath;

  final VoidCallback onTap;

  const CampusServiceCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.assetPath,
  });

  @override
  State<CampusServiceCard> createState() => _CampusServiceCardState();
}

class _CampusServiceCardState extends State<CampusServiceCard> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final disableAnimations = MediaQuery.of(context).disableAnimations;

    final iconColor = dark
        ? Color.lerp(widget.color, Colors.white, 0.50)!
        : widget.color;

    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return MouseRegion(
      cursor: SystemMouseCursors.click,

      onEnter: (_) {
        setState(() {
          hovered = true;
        });
      },

      onExit: (_) {
        setState(() {
          hovered = false;
        });
      },

      child: AnimatedContainer(
        duration: duration,

        curve: Curves.easeInOut,

        decoration: BoxDecoration(
          color: scheme.surface,

          borderRadius: BorderRadius.circular(22),

          border: Border.all(
            color: hovered ? scheme.primary : scheme.outlineVariant,

            width: 1.2,
          ),

          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(
                alpha: hovered
                    ? 0.12
                    : dark
                    ? 0
                    : 0.045,
              ),

              blurRadius: hovered ? 22 : 14,

              offset: const Offset(0, 5),
            ),
          ],
        ),

        child: Material(
          color: Colors.transparent,

          borderRadius: BorderRadius.circular(22),

          clipBehavior: Clip.antiAlias,

          child: InkWell(
            borderRadius: BorderRadius.circular(22),

            onTap: widget.onTap,

            child: Padding(
              padding: const EdgeInsets.all(17),

              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 280;

                  final illustrationSize = compact
                      ? 76.0
                      : constraints.maxWidth >= 480
                      ? 135.0
                      : 105.0;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,

                    children: [
                      // ==========================
                      // REALISTIC 3D ILLUSTRATION
                      // ==========================

                      AnimatedScale(
                        scale: hovered && !disableAnimations ? 1.04 : 1,

                        duration: duration,

                        child: ServiceIllustration(
                          assetPath: widget.assetPath,

                          fallbackIcon: widget.icon,

                          color: iconColor,

                          size: illustrationSize,
                        ),
                      ),

                      SizedBox(width: compact ? 10 : 18),

                      // ==========================
                      // SERVICE INFORMATION
                      // ==========================
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          mainAxisSize: MainAxisSize.min,

                          children: [
                            Text(
                              widget.title,

                              style: theme.textTheme.titleMedium?.copyWith(
                                fontSize: compact ? 13 : 16,

                                fontWeight: FontWeight.w600,

                                color: scheme.onSurface,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              widget.subtitle,

                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.5,

                                color: scheme.onSurfaceVariant,
                              ),
                            ),

                            const SizedBox(height: 14),

                            // ======================
                            // OPEN ACTION LABEL
                            // ======================
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,

                                vertical: 9,
                              ),

                              decoration: BoxDecoration(
                                color: scheme.primary,

                                borderRadius: BorderRadius.circular(20),
                              ),

                              child: Row(
                                mainAxisSize: MainAxisSize.min,

                                children: [
                                  Flexible(
                                    child: Text(
                                      'Open',

                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: scheme.onPrimary,

                                            fontSize: 12,

                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),

                                  const SizedBox(width: 6),

                                  Icon(
                                    Icons.arrow_forward_rounded,

                                    size: 15,

                                    color: scheme.onPrimary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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
}
