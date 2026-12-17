import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/faculty_approval_service.dart';

class FacultyApprovalController extends GetxController {
  final FacultyApprovalService _service = FacultyApprovalService();

  final isLoading = false.obs;

  // Retrieve real-time pending faculty requests
  Stream<QuerySnapshot<Map<String, dynamic>>> get pendingFaculty {
    return _service.getPendingFaculty();
  }

  // Approve selected faculty account
  Future<void> approveFaculty(String uid) async {
    if (isLoading.value) {
      throw StateError('Another approval is in progress.');
    }

    try {
      isLoading.value = true;

      await _service.approveFaculty(uid);
    } finally {
      isLoading.value = false;
    }
  }
}
