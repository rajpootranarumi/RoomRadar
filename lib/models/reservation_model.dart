import 'package:cloud_firestore/cloud_firestore.dart';

import 'timetable_model.dart';
import 'timetable_version.dart';

// Pakistan campus time.

DateTime campusTime(DateTime value) {
  return value.toUtc().add(const Duration(hours: 5));
}

String reservationDate(DateTime value) {
  final date = campusTime(value);

  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}

String reservationClock(DateTime value) {
  final date = campusTime(value);

  return TimetableModel.formatTime(date.hour * 60 + date.minute);
}

String normalizeReservationText(String value) {
  return value.trim().toUpperCase();
}

// ==========================================
// RESERVATION REQUEST PLAN
// ==========================================

class ReservationPlan {
  final String versionId;
  final String subject;
  final String teacher;
  final String section;
  final String reason;

  final int attendees;

  final DateTime startAt;
  final DateTime endAt;

  const ReservationPlan({
    required this.versionId,
    required this.subject,
    required this.teacher,
    required this.section,
    required this.reason,
    required this.attendees,
    required this.startAt,
    required this.endAt,
  });

  String get day {
    return TimetableModel.weekdays[campusTime(startAt).weekday - 1];
  }

  int get startMinutes {
    final time = campusTime(startAt);
    return time.hour * 60 + time.minute;
  }

  int get endMinutes {
    final time = campusTime(endAt);
    return time.hour * 60 + time.minute;
  }

  // Validate reservation information.

  void validate() {
    final now = DateTime.now().toUtc();

    if (subject.trim().isEmpty ||
        subject.length > 200 ||
        teacher.trim().isEmpty ||
        teacher.length > 200 ||
        section.trim().isEmpty ||
        section.length > 100 ||
        reason.trim().isEmpty ||
        reason.length > 1000) {
      throw Exception('Complete all reservation information.');
    }

    if (attendees < 1 || attendees > 1000) {
      throw Exception('Enter a valid number of students.');
    }

    if (!startAt.isAfter(now)) {
      throw Exception('Reservation must be in the future.');
    }

    if (startAt.isAfter(now.add(const Duration(days: 30)))) {
      throw Exception('Reservations are limited to the next 30 days.');
    }

    final start = campusTime(startAt);
    final end = campusTime(endAt);

    if (start.weekday > 5 ||
        start.year != end.year ||
        start.month != end.month ||
        start.day != end.day) {
      throw Exception('Select a single working day, Monday to Friday.');
    }

    final duration = endAt.difference(startAt).inMinutes;

    if (duration < 15 || duration > 240) {
      throw Exception('Reservation duration must be 15 minutes to 4 hours.');
    }
  }

  // Verify section and teacher schedules.

  void validateSchedule(TimetableVersion version) {
    validate();

    if (version.id != versionId) {
      throw Exception('The timetable has changed. Refresh and search again.');
    }

    final lectures = version.draft.lectures;

    final teacherExists = lectures.any((lecture) => lecture.teacher == teacher);

    final sectionExists = lectures.any((lecture) => lecture.section == section);

    if (!teacherExists || !sectionExists) {
      throw Exception('Teacher or section is not in the active timetable.');
    }

    final weekdayExists = lectures.any((lecture) => lecture.day == day);

    if (!weekdayExists) {
      throw Exception('No reliable timetable is available for this day.');
    }

    for (final lecture in lectures) {
      if (lecture.day != day || !lecture.overlaps(startMinutes, endMinutes)) {
        continue;
      }

      if (normalizeReservationText(lecture.teacher) ==
          normalizeReservationText(teacher)) {
        throw Exception(
          'Teacher is busy: ${lecture.subject}, '
          '${lecture.timeRange}.',
        );
      }

      if (normalizeReservationText(lecture.section) ==
          normalizeReservationText(section)) {
        throw Exception(
          'Section is busy: ${lecture.subject}, '
          '${lecture.timeRange}.',
        );
      }
    }
  }

  // Check classroom lecture conflicts.

  bool roomIsFree(TimetableVersion version, String room) {
    final name = normalizeReservationText(room);

    final covered = version.draft.rooms.keys.any(
      (value) => normalizeReservationText(value) == name,
    );

    if (!covered) return false;

    return !version.draft.lectures.any(
      (lecture) =>
          lecture.day == day &&
          normalizeReservationText(lecture.room) == name &&
          lecture.overlaps(startMinutes, endMinutes),
    );
  }
}

// ==========================================
// SUITABLE CLASSROOM
// ==========================================

class ReservationRoom {
  final String id;
  final String name;
  final String status;
  final String? buildingId;
  final String? buildingName;
  final int? capacity;

  const ReservationRoom({
    required this.id,
    required this.name,
    required this.status,
    required this.buildingId,
    required this.buildingName,
    required this.capacity,
  });

  factory ReservationRoom.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;

    return ReservationRoom(
      id: document.id,
      name: data['roomNumber'] as String,
      status: data['status'] as String,
      buildingId: data['buildingId'] as String?,
      buildingName: data['buildingName'] as String?,
      capacity: data['capacity'] as int?,
    );
  }

  bool fits(int attendees) {
    return status == 'active' && capacity != null && capacity! >= attendees;
  }
}

// ==========================================
// STORED RESERVATION RECORD
// ==========================================

class ReservationModel {
  final String id;
  final String roomNumber;
  final String subject;
  final String teacher;
  final String section;
  final String reason;
  final String status;

  final int attendees;

  final DateTime startAt;
  final DateTime endAt;

  final DateTime? createdAt;

  const ReservationModel({
    required this.id,
    required this.roomNumber,
    required this.subject,
    required this.teacher,
    required this.section,
    required this.reason,
    required this.status,
    required this.attendees,
    required this.startAt,
    required this.endAt,
    required this.createdAt,
  });

  factory ReservationModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;

    return ReservationModel(
      id: document.id,

      roomNumber: data['roomNumber'] as String,

      subject: data['subject'] as String,

      teacher: data['teacher'] as String,

      section: data['section'] as String,

      reason: data['reason'] as String,

      status: data['status'] as String,

      attendees: data['attendees'] as int,

      startAt: (data['startAt'] as Timestamp).toDate(),

      endAt: (data['endAt'] as Timestamp).toDate(),

      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
