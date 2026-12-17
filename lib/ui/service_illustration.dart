import 'package:flutter/material.dart';

// ==========================================
// CENTRALIZED ASSET PATHS
// ==========================================

class RoomRadarAssets {
  RoomRadarAssets._();

  static const String services = 'assets/illustrations/services';

  static const String timetable = '$services/timetable.webp';

  static const String classroom = '$services/classroom.webp';

  static const String reservation = '$services/reservation.webp';

  static const String booking = '$services/booking.webp';

  // Automatically recognize existing service icons.
  // This maintains compatibility with older dashboards.

  static String? forIcon(IconData icon) {
    if (icon == Icons.calendar_month_outlined ||
        icon == Icons.calendar_month ||
        icon == Icons.calendar_today_outlined) {
      return timetable;
    }

    if (icon == Icons.meeting_room_outlined ||
        icon == Icons.meeting_room ||
        icon == Icons.door_front_door_outlined) {
      return classroom;
    }

    if (icon == Icons.event_available_outlined ||
        icon == Icons.event_available) {
      return reservation;
    }

    if (icon == Icons.bookmark_outline ||
        icon == Icons.bookmark_border ||
        icon == Icons.bookmark) {
      return booking;
    }

    return null;
  }
}

// ==========================================
// REUSABLE SERVICE ILLUSTRATION
// ==========================================

class ServiceIllustration extends StatelessWidget {
  final String? assetPath;

  final IconData fallbackIcon;

  final Color? color;

  final double size;

  const ServiceIllustration({
    super.key,
    this.assetPath,
    required this.fallbackIcon,
    this.color,
    this.size = 100,
  });

  Widget fallback(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final iconColor = color ?? scheme.primary;

    return Center(
      child: Icon(fallbackIcon, color: iconColor, size: size * 0.42),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final path = assetPath ?? RoomRadarAssets.forIcon(fallbackIcon);

    return SizedBox(
      width: size,
      height: size,

      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primaryContainer,

          borderRadius: BorderRadius.circular(18),
        ),

        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),

          child: path == null
              ? fallback(context)
              : Image.asset(
                  path,

                  fit: BoxFit.contain,

                  filterQuality: FilterQuality.medium,

                  excludeFromSemantics: true,

                  errorBuilder: (context, error, stackTrace) {
                    return fallback(context);
                  },
                ),
        ),
      ),
    );
  }
}
