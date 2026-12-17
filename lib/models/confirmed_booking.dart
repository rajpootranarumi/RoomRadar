import 'timetable_model.dart';

// Generate a date ID using Pakistan calendar date.

String bookingDateKey(DateTime date) {
  final year = date.year.toString();

  final month = date.month.toString().padLeft(2, '0');

  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

String normalizeBookingText(String value) {
  return value.trim().toUpperCase();
}

class ConfirmedBooking {
  final String reservationId;
  final String roomId;
  final String roomNumber;
  final String teacher;
  final String section;

  final int start;
  final int end;

  const ConfirmedBooking({
    required this.reservationId,
    required this.roomId,
    required this.roomNumber,
    required this.teacher,
    required this.section,
    required this.start,
    required this.end,
  });

  factory ConfirmedBooking.fromMap(Map<String, dynamic> data) {
    String requiredText(String key) {
      final value = data[key];

      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid confirmed booking field: $key');
      }

      return value;
    }

    final start = data['start'];
    final end = data['end'];

    if (start is! int ||
        end is! int ||
        start < 0 ||
        end > 1440 ||
        start >= end) {
      throw const FormatException('Invalid confirmed booking timings.');
    }

    return ConfirmedBooking(
      reservationId: requiredText('reservationId'),

      roomId: requiredText('roomId'),

      roomNumber: requiredText('roomNumber'),

      teacher: requiredText('teacher'),

      section: requiredText('section'),

      start: start,

      end: end,
    );
  }

  String get timeRange {
    return '${TimetableModel.formatTime(start)}'
        ' – ${TimetableModel.formatTime(end)}';
  }

  bool overlaps(int requestedStart, int requestedEnd) {
    return start < requestedEnd && end > requestedStart;
  }

  bool matchesRoom(String id, String name) {
    return roomId == id ||
        normalizeBookingText(roomNumber) == normalizeBookingText(name);
  }

  bool matchesTeacher(String name) {
    return normalizeBookingText(teacher) == normalizeBookingText(name);
  }

  bool matchesSection(String name) {
    return normalizeBookingText(section) == normalizeBookingText(name);
  }
}
