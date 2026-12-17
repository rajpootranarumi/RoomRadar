import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// ==========================================
// PUBLICATION CONFLICT MODEL
// ==========================================

class TimetablePublicationConflict {
  final String reservationId;

  final String date;

  final String room;

  final String teacher;

  final String section;

  final String reservationTime;

  final String type;

  final String message;

  final String lectureSubject;

  final String lectureRoom;

  final String lectureTime;

  const TimetablePublicationConflict({
    required this.reservationId,
    required this.date,
    required this.room,
    required this.teacher,
    required this.section,
    required this.reservationTime,
    required this.type,
    required this.message,
    required this.lectureSubject,
    required this.lectureRoom,
    required this.lectureTime,
  });

  factory TimetablePublicationConflict.fromJson(Map<String, dynamic> data) {
    return TimetablePublicationConflict(
      reservationId: data['reservationId']?.toString() ?? '',

      date: data['date']?.toString() ?? '',

      room: data['room']?.toString() ?? '',

      teacher: data['teacher']?.toString() ?? '',

      section: data['section']?.toString() ?? '',

      reservationTime: data['reservationTime']?.toString() ?? '',

      type: data['type']?.toString() ?? '',

      message: data['message']?.toString() ?? '',

      lectureSubject: data['lectureSubject']?.toString() ?? '',

      lectureRoom: data['lectureRoom']?.toString() ?? '',

      lectureTime: data['lectureTime']?.toString() ?? '',
    );
  }

  String get label {
    switch (type) {
      case 'room_conflict':
        return 'Classroom Conflict';

      case 'teacher_conflict':
        return 'Teacher Conflict';

      case 'section_conflict':
        return 'Section Conflict';

      case 'missing_room':
        return 'Missing Classroom';

      case 'missing_teacher':
        return 'Missing Teacher';

      case 'missing_section':
        return 'Missing Section';

      default:
        return 'Timetable Conflict';
    }
  }

  String get description {
    return [
      label,
      message,
      'Date: $date',
      'Room: $room',
      'Teacher: $teacher',
      'Section: $section',
      'Reservation: $reservationTime PKT',

      if (lectureSubject.isNotEmpty) 'Conflicting lecture: $lectureSubject',

      if (lectureRoom.isNotEmpty) 'Lecture room: $lectureRoom',

      if (lectureTime.isNotEmpty) 'Lecture time: $lectureTime PKT',
    ].join('\n');
  }
}

// ==========================================
// PUBLICATION RESULT MODEL
// ==========================================

class TimetablePublicationResult {
  final bool canPublish;

  final String status;

  final String versionId;

  final String message;

  final int checkedBookings;

  final int conflictCount;

  final List<TimetablePublicationConflict> conflicts;

  const TimetablePublicationResult({
    required this.canPublish,
    required this.status,
    required this.versionId,
    required this.message,
    required this.checkedBookings,
    required this.conflictCount,
    required this.conflicts,
  });

  factory TimetablePublicationResult.fromJson(Map<String, dynamic> data) {
    final rawConflicts = data['conflicts'];

    final conflicts = <TimetablePublicationConflict>[];

    if (rawConflicts is List) {
      for (final item in rawConflicts) {
        if (item is Map) {
          conflicts.add(
            TimetablePublicationConflict.fromJson(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }

    return TimetablePublicationResult(
      canPublish: data['canPublish'] == true,

      status: data['status']?.toString() ?? '',

      versionId: data['versionId']?.toString() ?? '',

      message: data['message']?.toString() ?? 'Timetable publication result.',

      checkedBookings: (data['checkedBookings'] as num?)?.toInt() ?? 0,

      conflictCount: (data['conflictCount'] as num?)?.toInt() ?? 0,

      conflicts: conflicts,
    );
  }
}

// ==========================================
// PUBLICATION EXCEPTION
// ==========================================

class TimetablePublicationException implements Exception {
  final TimetablePublicationResult result;

  const TimetablePublicationException(this.result);

  @override
  String toString() {
    final buffer = StringBuffer();

    buffer.writeln(result.message);

    buffer.writeln('Total conflicts: ${result.conflictCount}');

    // Keep general error messages concise.

    for (final conflict in result.conflicts.take(3)) {
      buffer.writeln();

      buffer.writeln(conflict.description);
    }

    final remaining = result.conflictCount - 3;

    if (remaining > 0) {
      buffer.writeln();

      buffer.writeln('$remaining additional conflict(s).');
    }

    return buffer.toString().trim();
  }
}

// ==========================================
// TIMETABLE PUBLICATION SERVICE
// ==========================================

class TimetablePublicationService {
  TimetablePublicationService._();

  static final instance = TimetablePublicationService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const backendUrl = String.fromEnvironment(
    'TIMETABLE_API_URL',

    defaultValue: 'http://127.0.0.1:5000',
  );

  // ========================================
  // AUTHENTICATED BACKEND REQUEST
  // ========================================

  Future<TimetablePublicationResult> request({
    required String versionId,
    required String action,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Administrator login required.');
    }

    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(versionId)) {
      throw Exception('Invalid timetable version ID.');
    }

    if (!['preview', 'activate'].contains(action)) {
      throw Exception('Invalid timetable operation.');
    }

    if (!kIsWeb && !backendUrl.startsWith('https://')) {
      throw Exception(
        'Mobile timetable publication requires '
        'a deployed HTTPS backend.',
      );
    }

    final token = await user.getIdToken();

    if (token == null || _auth.currentUser?.uid != user.uid) {
      throw Exception('Your login session has changed.');
    }

    final baseUrl = backendUrl.replaceFirst(RegExp(r'/+$'), '');

    final uri = Uri.parse('$baseUrl/timetables/$versionId/$action');

    final response = await http
        .post(
          uri,

          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },

          body: jsonEncode({}),
        )
        .timeout(const Duration(seconds: 90));

    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'Unexpected backend response: '
        '${response.statusCode}',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid backend response.');
    }

    // HTTP 409 indicates a scheduling conflict.

    if (response.statusCode == 409 && decoded['status'] == 'blocked') {
      return TimetablePublicationResult.fromJson(decoded);
    }

    if (response.statusCode != 200) {
      throw Exception(
        decoded['error']?.toString() ?? 'Timetable publication failed.',
      );
    }

    return TimetablePublicationResult.fromJson(decoded);
  }

  // ========================================
  // PREVIEW CONFLICTS
  // ========================================

  Future<TimetablePublicationResult> preview(String versionId) {
    return request(versionId: versionId, action: 'preview');
  }

  // ========================================
  // ACTIVATE TIMETABLE SAFELY
  // ========================================

  Future<TimetablePublicationResult> activate(String versionId) async {
    final result = await request(versionId: versionId, action: 'activate');

    if (!result.canPublish) {
      throw TimetablePublicationException(result);
    }

    if (result.status != 'published' || result.versionId != versionId) {
      throw Exception('Unable to confirm timetable activation.');
    }

    return result;
  }
}
