import 'package:cloud_firestore/cloud_firestore.dart';

class AcademicRecord {
  final String id;
  final String type;
  final String title;
  final String course;
  final String details;
  final String audience;
  final String authorUid;

  final DateTime eventAt;

  const AcademicRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.course,
    required this.details,
    required this.audience,
    required this.authorUid,
    required this.eventAt,
  });

  // Convert Firestore document into a Dart object
  factory AcademicRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data()!;

    return AcademicRecord(
      id: doc.id,
      type: data['type'] as String,
      title: data['title'] as String,
      course: data['course'] as String,
      details: data['details'] as String,
      audience: data['audience'] as String,
      authorUid: data['authorUid'] as String,
      eventAt: (data['eventAt'] as Timestamp).toDate(),
    );
  }

  // Fields that can be modified
  Map<String, dynamic> editableFields() {
    return {
      'title': title,
      'course': course,
      'details': details,
      'eventAt': Timestamp.fromDate(eventAt),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  // Fields required when creating a record
  Map<String, dynamic> createFields() {
    return {
      ...editableFields(),
      'type': type,
      'audience': audience,
      'authorUid': authorUid,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
