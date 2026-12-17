import 'timetable_model.dart';
import 'confirmed_booking.dart';

enum AvailabilityStatus {
  free,
  occupied,
  reserved,
  maintenance,
  unverified,
  inactiveBuilding,
  unknown,
}

extension AvailabilityStatusLabel on AvailabilityStatus {
  String get label {
    switch (this) {
      case AvailabilityStatus.free:
        return 'Free in Schedule';

      case AvailabilityStatus.occupied:
        return 'Occupied - Lecture';

      case AvailabilityStatus.reserved:
        return 'Reserved - Makeup Lecture';

      case AvailabilityStatus.maintenance:
        return 'Under Maintenance';

      case AvailabilityStatus.unverified:
        return 'Unverified';

      case AvailabilityStatus.inactiveBuilding:
        return 'Building Inactive';

      case AvailabilityStatus.unknown:
        return 'Availability Unknown';
    }
  }
}

// ==========================================
// CLASSROOM INFORMATION
// ==========================================

class AvailabilityRoom {
  final String id;
  final String roomNumber;

  final String? buildingId;
  final String? buildingName;

  final int? floor;

  final String roomType;

  final int? capacity;

  final String status;

  final Map<String, bool?> equipment;

  const AvailabilityRoom({
    required this.id,
    required this.roomNumber,
    required this.buildingId,
    required this.buildingName,
    required this.floor,
    required this.roomType,
    required this.capacity,
    required this.status,
    required this.equipment,
  });

  String get floorLabel {
    if (floor == null) {
      return 'Floor not assigned';
    }

    if (floor == 0) {
      return 'Ground Floor';
    }

    return 'Floor $floor';
  }
}

// ==========================================
// BUILDING INFORMATION
// ==========================================

class AvailabilityBuilding {
  final String id;
  final String name;
  final bool? isActive;

  const AvailabilityBuilding({
    required this.id,
    required this.name,
    required this.isActive,
  });
}

// ==========================================
// CLASSROOM AVAILABILITY RESULT
// ==========================================

class RoomAvailability {
  final AvailabilityRoom room;

  final AvailabilityStatus status;

  final List<TimetableModel> conflicts;

  final List<ConfirmedBooking> bookings;

  final String reason;

  const RoomAvailability({
    required this.room,
    required this.status,
    required this.conflicts,
    required this.reason,

    this.bookings = const [],
  });

  bool get isAvailable => status == AvailabilityStatus.free;
}

// ==========================================
// FIRESTORE DATA FRESHNESS
// ==========================================

class AvailabilityFeed<T> {
  final T data;

  final bool fresh;

  const AvailabilityFeed({required this.data, required this.fresh});
}
