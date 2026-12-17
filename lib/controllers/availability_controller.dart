import 'package:get/get.dart';

import '../models/availability_model.dart';
import '../models/confirmed_booking.dart';
import '../models/timetable_model.dart';
import '../models/timetable_version.dart';

import '../repositories/availability_repository.dart';

class AvailabilityController extends GetxController {
  final repository = AvailabilityRepository();

  static const equipmentLabels = <String, String>{
    'projector': 'Projector',
    'airConditioning': 'Air Conditioning',
    'whiteboard': 'Whiteboard',
    'computers': 'Computers',
  };

  // ==========================================
  // PAKISTAN CAMPUS TIME
  // ==========================================

  DateTime get campusNow {
    return DateTime.now().toUtc().add(const Duration(hours: 5));
  }

  String? get currentDay {
    final weekday = campusNow.weekday;

    if (weekday > 5) return null;

    return TimetableModel.weekdays[weekday - 1];
  }

  String normalize(String value) {
    return value.trim().toUpperCase();
  }

  // ==========================================
  // CALCULATE LIVE CLASSROOM AVAILABILITY
  // ==========================================

  List<RoomAvailability> calculateAvailability({
    required List<AvailabilityRoom> rooms,
    required List<AvailabilityBuilding> buildings,
    required TimetableVersion version,
    required List<ConfirmedBooking> bookings,
    required String day,
    required int start,
    required int end,
    required bool fresh,
  }) {
    if (!TimetableModel.weekdays.contains(day) ||
        start < 0 ||
        end > 1440 ||
        end <= start) {
      throw ArgumentError('Invalid day or time range.');
    }

    final buildingMap = {
      for (final building in buildings) building.id: building,
    };

    final scheduledRoomNames = version.draft.rooms.keys.map(normalize).toSet();

    final hasDayCoverage = version.draft.lectures.any(
      (lecture) => lecture.day == day,
    );

    final roomCounts = <String, int>{};

    final conflictsByRoom = <String, List<TimetableModel>>{};

    for (final room in rooms) {
      final name = normalize(room.roomNumber);

      roomCounts[name] = (roomCounts[name] ?? 0) + 1;
    }

    // Find regular lecture conflicts.

    for (final lecture in version.draft.lectures) {
      if (lecture.day != day) continue;

      if (!lecture.overlaps(start, end)) continue;

      final name = normalize(lecture.room);

      conflictsByRoom.putIfAbsent(name, () => []).add(lecture);
    }

    final overlappingBookings = bookings
        .where((booking) => booking.overlaps(start, end))
        .toList();

    final results = <RoomAvailability>[];

    for (final room in rooms) {
      final roomName = normalize(room.roomNumber);

      final conflicts = conflictsByRoom[roomName] ?? <TimetableModel>[];

      final roomBookings = overlappingBookings
          .where((booking) => booking.matchesRoom(room.id, room.roomNumber))
          .toList();

      final building = buildingMap[room.buildingId];

      late AvailabilityStatus status;

      late String reason;

      // ======================================
      // DATA FRESHNESS
      // ======================================

      if (!fresh) {
        status = AvailabilityStatus.unknown;

        reason = 'Waiting for server-confirmed scheduling data.';
      }
      // ======================================
      // OPERATIONAL CLASSROOM STATUS
      // ======================================
      else if (room.status == 'maintenance') {
        status = AvailabilityStatus.maintenance;

        reason = 'Classroom is under maintenance.';
      } else if (room.status == 'unverified') {
        status = AvailabilityStatus.unverified;

        reason = 'Administrator verification required.';
      } else if (room.status != 'active') {
        status = AvailabilityStatus.unknown;

        reason = 'Unknown operational status.';
      } else if ((roomCounts[roomName] ?? 0) > 1) {
        status = AvailabilityStatus.unknown;

        reason = 'Duplicate classroom names require review.';
      } else if (building?.isActive == false) {
        status = AvailabilityStatus.inactiveBuilding;

        reason = 'The assigned building is inactive.';
      } else if (room.buildingId != null && building?.isActive != true) {
        status = AvailabilityStatus.unknown;

        reason = 'Building status could not be verified.';
      }
      // ======================================
      // CONFIRMED RESERVATION CONFLICT
      // ======================================
      else if (roomBookings.isNotEmpty) {
        status = AvailabilityStatus.reserved;

        reason = conflicts.isNotEmpty
            ? 'Warning: Confirmed booking and regular lecture '
                  'overlap. Administrator review required.'
            : 'Classroom has a confirmed makeup reservation.';
      }
      // ======================================
      // REGULAR TIMETABLE CONFLICT
      // ======================================
      else if (conflicts.isNotEmpty) {
        status = AvailabilityStatus.occupied;

        reason = 'Regular lecture overlaps the selected time.';
      } else if (!hasDayCoverage || !scheduledRoomNames.contains(roomName)) {
        status = AvailabilityStatus.unknown;

        reason = 'Classroom schedule coverage is incomplete.';
      }
      // ======================================
      // FREE CLASSROOM
      // ======================================
      else {
        status = AvailabilityStatus.free;

        reason =
            'No regular lecture or confirmed reservation '
            'overlaps the selected time.';
      }

      results.add(
        RoomAvailability(
          room: room,

          status: status,

          conflicts: conflicts,

          bookings: roomBookings,

          reason: reason,
        ),
      );
    }

    results.sort((a, b) {
      final comparison = a.status.index.compareTo(b.status.index);

      if (comparison != 0) {
        return comparison;
      }

      return a.room.roomNumber.compareTo(b.room.roomNumber);
    });

    return results;
  }

  // ==========================================
  // INTELLIGENT CLASSROOM FILTERS
  // ==========================================

  List<RoomAvailability> filterRooms({
    required List<RoomAvailability> rooms,
    required String search,
    required String buildingId,
    required String floor,
    required int minimumCapacity,
    required Set<String> requiredEquipment,
    required AvailabilityStatus? selectedStatus,
  }) {
    final query = search.trim().toLowerCase();

    return rooms.where((result) {
      final room = result.room;

      final matchesSearch =
          room.roomNumber.toLowerCase().contains(query) ||
          (room.buildingName ?? '').toLowerCase().contains(query) ||
          room.roomType.toLowerCase().contains(query);

      final matchesBuilding =
          buildingId == 'all' ||
          (buildingId == 'unassigned' && room.buildingId == null) ||
          room.buildingId == buildingId;

      final matchesFloor =
          floor == 'all' ||
          (floor == 'unassigned' && room.floor == null) ||
          room.floor?.toString() == floor;

      final matchesCapacity =
          minimumCapacity == 0 ||
          (room.capacity != null && room.capacity! >= minimumCapacity);

      final matchesEquipment = requiredEquipment.every(
        (key) => room.equipment[key] == true,
      );

      final matchesStatus =
          selectedStatus == null || result.status == selectedStatus;

      return matchesSearch &&
          matchesBuilding &&
          matchesFloor &&
          matchesCapacity &&
          matchesEquipment &&
          matchesStatus;
    }).toList();
  }
}
