import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class FacultyApprovalService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Retrieve pending faculty accounts
  Stream<QuerySnapshot<Map<String, dynamic>>> getPendingFaculty() {
    debugPrint('[FACULTY] Starting request listener');

    return _firestore
        .collection('users')
        .where('role', isEqualTo: 'faculty_pending')
        .snapshots()
        .map((snapshot) {
          debugPrint('[FACULTY] Pending requests: ${snapshot.docs.length}');

          debugPrint('[FACULTY] From cache: ${snapshot.metadata.isFromCache}');

          return snapshot;
        });
  }

  // Approve faculty using a secure transaction
  Future<void> approveFaculty(String uid) async {
    final stopwatch = Stopwatch()..start();

    final reference = _firestore.collection('users').doc(uid);

    try {
      await _firestore.runTransaction((transaction) async {
        final document = await transaction.get(reference);

        if (!document.exists) {
          throw StateError('Faculty account not found.');
        }

        if (document.data()?['role'] != 'faculty_pending') {
          throw StateError('Account is not pending approval.');
        }

        transaction.update(reference, {'role': 'faculty'});
      });

      debugPrint('[FACULTY] Account approved successfully');
    } finally {
      stopwatch.stop();

      debugPrint(
        '[PERFORMANCE] Faculty approval: '
        '${stopwatch.elapsedMilliseconds} ms',
      );
    }
  }
}
