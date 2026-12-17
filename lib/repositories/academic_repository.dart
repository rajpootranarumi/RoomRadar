import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/academic_record.dart';

class AcademicRepository {
  // Singleton repository
  static final AcademicRepository _instance = AcademicRepository._internal();

  factory AcademicRepository() => _instance;

  AcademicRepository._internal();

  final _records = FirebaseFirestore.instance.collection('academic_updates');

  // ==========================================
  // REAL-TIME DATA RETRIEVAL
  // ==========================================

  Stream<List<AcademicRecord>> _watch(Query<Map<String, dynamic>> query) {
    return query.snapshots().map((snapshot) {
      final records = snapshot.docs.map(AcademicRecord.fromFirestore).toList();

      // Sort locally to avoid additional indexes
      records.sort((a, b) => b.eventAt.compareTo(a.eventAt));

      return records;
    });
  }

  // Public updates for students
  Stream<List<AcademicRecord>> watchPublic() {
    return _watch(_records.where('audience', isEqualTo: 'all'));
  }

  // Private attendance and results
  Stream<List<AcademicRecord>> watchPersonal(String uid) {
    return _watch(_records.where('audience', isEqualTo: uid));
  }

  // Faculty can view their own published records
  Stream<List<AcademicRecord>> watchAuthored(String uid) {
    return _watch(_records.where('authorUid', isEqualTo: uid));
  }

  // Administrator can view all records
  Stream<List<AcademicRecord>> watchAll() {
    return _watch(_records);
  }

  // ==========================================
  // CREATE
  // ==========================================

  Future<void> create(AcademicRecord record) async {
    await _records.add(record.createFields());
  }

  // ==========================================
  // UPDATE
  // ==========================================

  Future<void> update(AcademicRecord record) async {
    await _records.doc(record.id).update(record.editableFields());
  }

  // ==========================================
  // DELETE
  // ==========================================

  Future<void> delete(String id) async {
    await _records.doc(id).delete();
  }
}
