import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';

import '../models/timetable_model.dart';
import '../models/timetable_version.dart';
import '../repositories/timetable_repository.dart';

class TimetableController extends GetxController {
  final TimetableRepository repository = TimetableRepository.instance;

  final isImporting = false.obs;

  static const backendUrl = String.fromEnvironment(
    'TIMETABLE_API_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );

  static const int maxFileSize = 10 * 1024 * 1024;

  // ==========================================
  // UPLOAD PDF OR JSON TIMETABLE
  // ==========================================

  Future<TimetableDraft?> uploadTimetable() async {
    if (isImporting.value) {
      return null;
    }

    isImporting.value = true;

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'json'],
      );

      // User cancelled file selection.

      if (file == null) {
        return null;
      }

      // Read file contents.

      final bytes = await file.readAsBytes();

      // FIXED: Validate size using bytes.length
      // instead of the unsupported file.size getter.

      if (bytes.isEmpty) {
        throw Exception('The selected file is empty.');
      }

      if (bytes.length > maxFileSize) {
        throw Exception('Maximum file size is 10 MB.');
      }

      final filename = file.name.trim().toLowerCase();

      dynamic data;

      // ======================================
      // PROCESS JSON DIRECTLY
      // ======================================

      if (filename.endsWith('.json')) {
        data = jsonDecode(utf8.decode(bytes));
      }
      // ======================================
      // SEND PDF TO PYTHON BACKEND
      // ======================================
      else if (filename.endsWith('.pdf')) {
        if (!kIsWeb && !backendUrl.startsWith('https://')) {
          throw Exception(
            'Use RoomRadar in Edge for local PDF uploads. '
            'Android PDF uploads require a deployed '
            'HTTPS backend.',
          );
        }

        final user = FirebaseAuth.instance.currentUser;

        final token = await user?.getIdToken();

        if (token == null || token.isEmpty) {
          throw Exception('Administrator login required.');
        }

        final uri = Uri.parse('$backendUrl/parse-timetable')
            .replace(queryParameters: {'filename': file.name});

        debugPrint('Uploading timetable: ${file.name}');

        debugPrint('File size: ${bytes.length} bytes');

        final response = await http
            .post(
              uri,

              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/pdf',
              },

              body: bytes,
            )
            .timeout(const Duration(minutes: 2));

        debugPrint('Backend response: ${response.statusCode}');

        dynamic result;

        try {
          result = jsonDecode(utf8.decode(response.bodyBytes));
        } on FormatException {
          throw Exception(
            'Backend returned an unexpected response. '
            'HTTP status: ${response.statusCode}',
          );
        }

        if (response.statusCode != 200) {
          throw Exception(
            result is Map
                ? result['error'] ?? 'PDF processing failed.'
                : 'PDF processing failed.',
          );
        }

        data = result;
      }
      // Unsupported file.
      else {
        throw Exception('Only PDF and JSON files are supported.');
      }

      // ======================================
      // VALIDATE EXTRACTED TIMETABLE
      // ======================================

      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid timetable data.');
      }

      final draft = TimetableDraft.fromMap(data);

      debugPrint('====================================');

      debugPrint('Timetable processed successfully');

      debugPrint('Semester: ${draft.semester}');

      debugPrint('Classrooms: ${draft.rooms.length}');

      debugPrint('Lecture entries: ${draft.lectures.length}');

      debugPrint('Warnings: ${draft.warnings.length}');

      debugPrint('====================================');

      return draft;
    } finally {
      isImporting.value = false;
    }
  }

  // ==========================================
  // DETECT SCHEDULING CONFLICTS
  // ==========================================

  List<String> findConflicts(TimetableDraft draft) {
    final issues = <String>{};

    final lectures = draft.lectures;

    for (int i = 0; i < lectures.length; i++) {
      final first = lectures[i];

      for (int j = i + 1; j < lectures.length; j++) {
        final second = lectures[j];

        // Compare lectures on the same day.

        if (first.day != second.day) {
          continue;
        }

        // Check overlapping lecture timings.

        if (!first.overlaps(second.start, second.end)) {
          continue;
        }

        final sameRoom =
            first.room.trim().toUpperCase() == second.room.trim().toUpperCase();

        final sameTeacher =
            first.teacher.trim().toLowerCase() ==
            second.teacher.trim().toLowerCase();

        final sameSection =
            first.section.trim().toUpperCase() ==
            second.section.trim().toUpperCase();

        final sameSubject =
            first.subject.trim().toLowerCase() ==
            second.subject.trim().toLowerCase();

        // Allow shared lectures for multiple sections.

        final sharedLecture =
            !sameSection &&
            sameRoom &&
            sameTeacher &&
            sameSubject &&
            first.start == second.start &&
            first.end == second.end;

        if (sharedLecture) {
          continue;
        }

        final details =
            '${first.day}: '
            '${first.subject} (${first.section}) '
            '${first.timeRange} overlaps '
            '${second.subject} (${second.section}) '
            '${second.timeRange}';

        // Classroom conflict.

        if (sameRoom) {
          issues.add('Room conflict ${first.room}: $details');
        }

        // Teacher conflict.

        if (sameTeacher) {
          issues.add('Teacher conflict ${first.teacher}: $details');
        }

        // Student section conflict.

        if (sameSection) {
          issues.add('Section conflict ${first.section}: $details');
        }
      }
    }

    return issues.toList();
  }

  // ==========================================
  // FILTER TIMETABLE LECTURES
  // ==========================================

  List<TimetableModel> filterLectures({
    required List<TimetableModel> lectures,
    required String day,
    required String section,
    required String search,
  }) {
    final query = search.trim().toLowerCase();

    final filtered = lectures.where((lecture) {
      final matchesDay = day == 'All Days' || lecture.day == day;

      final matchesSection =
          section == 'All Sections' || lecture.section == section;

      final matchesSearch =
          lecture.subject.toLowerCase().contains(query) ||
          lecture.teacher.toLowerCase().contains(query) ||
          lecture.room.toLowerCase().contains(query) ||
          lecture.section.toLowerCase().contains(query);

      return matchesDay && matchesSection && matchesSearch;
    }).toList();

    // Sort lectures by day and starting time.

    filtered.sort((a, b) {
      final dayCompare = TimetableModel.weekdays
          .indexOf(a.day)
          .compareTo(TimetableModel.weekdays.indexOf(b.day));

      if (dayCompare != 0) {
        return dayCompare;
      }

      return a.start.compareTo(b.start);
    });

    return filtered;
  }
}
