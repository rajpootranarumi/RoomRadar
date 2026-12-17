import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

import '../models/academic_record.dart';
import '../repositories/academic_repository.dart';
import '../utils/academic_types.dart';

class AcademicController extends GetxController {
  final AcademicRepository _repository = AcademicRepository();

  final String uid;
  final String role;

  final isSaving = false.obs;

  AcademicController({required this.uid, required this.role});

  // Check management permissions
  bool get canManage {
    return role == 'faculty' || role == 'admin';
  }

  bool canEdit(AcademicRecord record) {
    return role == 'admin' || (role == 'faculty' && record.authorUid == uid);
  }

  // ==========================================
  // RETRIEVE RECORDS
  // ==========================================

  Stream<List<AcademicRecord>> primaryStream() {
    if (role == 'admin') {
      return _repository.watchAll();
    }

    if (role == 'faculty') {
      return _repository.watchAuthored(uid);
    }

    return _repository.watchPublic();
  }

  Stream<List<AcademicRecord>> personalStream() {
    return _repository.watchPersonal(uid);
  }

  // ==========================================
  // CREATE OR UPDATE RECORD
  // ==========================================

  Future<String?> save({
    AcademicRecord? existing,
    required String type,
    required String title,
    required String course,
    required String details,
    required String studentUid,
    required DateTime eventAt,
  }) async {
    if (!canManage || (existing != null && !canEdit(existing))) {
      return 'You are not authorized.';
    }

    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      return 'Your session has changed.';
    }

    title = title.trim();
    course = course.trim();
    details = details.trim();

    if (!AcademicTypes.labels.containsKey(type)) {
      return 'Invalid record type.';
    }

    if (title.isEmpty || title.length > 120) {
      return 'Enter a valid title.';
    }

    if (course.isEmpty || course.length > 100) {
      return 'Enter a valid course.';
    }

    if (details.isEmpty || details.length > 2000) {
      return 'Enter valid details.';
    }

    final audience = AcademicTypes.isPrivate(type) ? studentUid.trim() : 'all';

    // Private attendance and results
    if (AcademicTypes.isPrivate(type) &&
        (audience.isEmpty ||
            audience == 'all' ||
            audience.contains('/') ||
            audience.length > 128)) {
      return 'Enter the exact Firebase UID of a student.';
    }

    // Prevent changing record type or recipient
    if (existing != null &&
        (existing.type != type || existing.audience != audience)) {
      return 'Record type and recipient cannot be changed.';
    }

    final record = AcademicRecord(
      id: existing?.id ?? '',
      type: type,
      title: title,
      course: course,
      details: details,
      audience: audience,
      authorUid: existing?.authorUid ?? uid,
      eventAt: eventAt,
    );

    return _perform(() async {
      if (existing == null) {
        await _repository.create(record);
      } else {
        await _repository.update(record);
      }
    });
  }

  // ==========================================
  // DELETE RECORD
  // ==========================================

  Future<String?> delete(AcademicRecord record) async {
    if (!canEdit(record) || FirebaseAuth.instance.currentUser?.uid != uid) {
      return 'You are not authorized to delete this record.';
    }

    return _perform(() => _repository.delete(record.id));
  }

  // ==========================================
  // COMMON ERROR HANDLER
  // ==========================================

  Future<String?> _perform(Future<void> Function() operation) async {
    if (isSaving.value) {
      return 'Another operation is in progress.';
    }

    isSaving.value = true;

    try {
      await operation();

      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. Check your role, '
            'student UID and Firestore rules.';
      }

      return e.message ?? 'Database operation failed.';
    } catch (_) {
      return 'Operation failed. Please try again.';
    } finally {
      isSaving.value = false;
    }
  }
}
