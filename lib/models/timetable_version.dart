import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'timetable_model.dart';

// ==========================================
// UNPUBLISHED TIMETABLE DRAFT
// ==========================================

class TimetableDraft {
  final String semester;
  final String source;

  final Map<String, int?> rooms;

  final List<TimetableModel> lectures;

  final List<String> warnings;

  const TimetableDraft({
    required this.semester,
    required this.source,
    required this.rooms,
    required this.lectures,
    required this.warnings,
  });

  // ==========================================
  // CONVERT UPLOADED DATA INTO TIMETABLE
  // ==========================================

  factory TimetableDraft.fromMap(Map<String, dynamic> data) {
    final semester = (data['semester'] as String).trim();

    final source = (data['source'] as String).trim();

    final rooms = <String, int?>{};

    // Extract classroom names and capacities.

    for (final item in data['rooms'] as List) {
      final room = Map<String, dynamic>.from(item as Map);

      final name = (room['id'] as String).trim();

      final capacity = room['capacity'];

      // Validate classroom names.

      if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9. ()-]{0,79}$').hasMatch(name)) {
        throw FormatException('Invalid classroom name: $name');
      }

      // Validate classroom capacity.

      if (capacity != null &&
          (capacity is! int || capacity < 1 || capacity > 1000)) {
        throw FormatException('Invalid classroom capacity: $name');
      }

      // Prevent duplicate classroom names.

      if (rooms.keys.any((key) => key.toUpperCase() == name.toUpperCase())) {
        throw FormatException('Duplicate classroom: $name');
      }

      rooms[name] = capacity as int?;
    }

    // Extract lecture information.

    final lectures = (data['events'] as List)
        .map(
          (event) =>
              TimetableModel.fromMap(Map<String, dynamic>.from(event as Map)),
        )
        .toList();

    final draft = TimetableDraft(
      semester: semester,

      source: source,

      rooms: rooms,

      lectures: lectures,

      warnings: List<String>.from(data['warnings'] ?? []),
    );

    draft.validate();

    return draft;
  }

  // ==========================================
  // VALIDATE COMPLETE TIMETABLE
  // ==========================================

  void validate() {
    // Validate semester dynamically.

    if (!RegExp(r'^[A-Z]{2}[0-9]{2}$').hasMatch(semester)) {
      throw const FormatException('Invalid semester format.');
    }

    // Validate timetable source.

    if (source.isEmpty || source.length > 200) {
      throw const FormatException('Invalid timetable source.');
    }

    // Validate timetable size.

    if (lectures.isEmpty ||
        lectures.length > 2000 ||
        rooms.isEmpty ||
        rooms.length > 500 ||
        warnings.length > 2000) {
      throw const FormatException('Invalid timetable size.');
    }

    final identities = <String>{};

    final days = <String>{};

    for (final lecture in lectures) {
      // Validate individual lecture information.

      TimetableModel.fromMap(lecture.toMap());

      // Verify classroom reference.

      if (!rooms.containsKey(lecture.room)) {
        throw FormatException('Unknown classroom: ${lecture.room}');
      }

      // Validate lecture information length.

      if (lecture.subject.length > 250 ||
          lecture.teacher.length > 200 ||
          lecture.section.length > 100) {
        throw const FormatException('Lecture information is too long.');
      }

      days.add(lecture.day);

      // Prevent duplicate lecture records.

      final identity = jsonEncode([
        lecture.day,
        lecture.section,
        lecture.subject,
        lecture.teacher,
        lecture.room,
        lecture.start,
        lecture.end,
      ]);

      if (!identities.add(identity)) {
        throw FormatException(
          'Duplicate lecture: '
          '${lecture.section} ${lecture.subject}',
        );
      }
    }

    // Verify all working days.

    if (!TimetableModel.weekdays.every(days.contains)) {
      throw const FormatException('Timetable must contain all five weekdays.');
    }

    // Restrict version document size.

    final size = utf8.encode(jsonEncode(toMap())).length;

    if (size > 400000) {
      throw const FormatException('Timetable is too large.');
    }
  }

  // ==========================================
  // CONVERT TIMETABLE INTO FIRESTORE DATA
  // ==========================================

  Map<String, dynamic> toMap() {
    return {
      'semester': semester,

      'source': source,

      'rooms': rooms.entries.map((entry) {
        return {'id': entry.key, 'capacity': entry.value};
      }).toList(),

      'events': lectures.map((lecture) => lecture.toMap()).toList(),

      'warnings': warnings,
    };
  }

  // ==========================================
  // EDIT INDIVIDUAL LECTURE
  // ==========================================

  TimetableDraft replaceLecture(int index, TimetableModel lecture) {
    final updated = List<TimetableModel>.from(lectures);

    updated[index] = lecture;

    final draft = TimetableDraft(
      semester: semester,

      source: source,

      rooms: rooms,

      lectures: updated,

      warnings: warnings,
    );

    draft.validate();

    return draft;
  }
}

// ==========================================
// PUBLISHED TIMETABLE VERSION
// ==========================================

class TimetableVersion {
  final String id;

  final TimetableDraft draft;

  final DateTime? createdAt;

  const TimetableVersion({
    required this.id,
    required this.draft,
    required this.createdAt,
  });

  factory TimetableVersion.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;

    return TimetableVersion(
      id: document.id,

      draft: TimetableDraft.fromMap(data),

      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
