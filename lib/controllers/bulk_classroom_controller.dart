import 'package:get/get.dart';

import '../models/classroom_model.dart';
import '../repositories/bulk_classroom_repository.dart';

class BulkUpdateResult {
  final Set<String> successfulIds;
  final Map<String, String> failures;

  BulkUpdateResult({required this.successfulIds, required this.failures});
}

class BulkClassroomController extends GetxController {
  final repository = BulkClassroomRepository();

  final isLoading = false.obs;

  final completed = 0.obs;

  final total = 0.obs;

  Future<BulkUpdateResult> updateClassrooms({
    required List<ClassroomModel> rooms,
    required String? buildingId,
    required int? floor,
    required Map<String, String> equipmentOptions,
    required String? status,
  }) async {
    if (isLoading.value) {
      throw Exception('Another update is in progress.');
    }

    if (rooms.isEmpty) {
      throw Exception('Please select classrooms.');
    }

    if (buildingId != null && floor == null) {
      throw Exception('Please select a floor.');
    }

    final Map<String, bool?> equipmentChanges = {};

    for (final entry in equipmentOptions.entries) {
      switch (entry.value) {
        case 'yes':
          equipmentChanges[entry.key] = true;
          break;

        case 'no':
          equipmentChanges[entry.key] = false;
          break;

        case 'unknown':
          equipmentChanges[entry.key] = null;
          break;

        case 'keep':
          break;
      }
    }

    if (buildingId == null && equipmentChanges.isEmpty && status == null) {
      throw Exception('Please select at least one change.');
    }

    isLoading.value = true;

    completed.value = 0;
    total.value = rooms.length;

    final Set<String> successfulIds = {};
    final Map<String, String> failures = {};

    try {
      for (final room in rooms) {
        try {
          await repository.updateRoom(
            room: room,
            buildingId: buildingId,
            floor: floor,
            equipmentChanges: equipmentChanges,
            status: status,
          );

          successfulIds.add(room.id);
        } catch (e) {
          failures[room.roomNumber] = e.toString();
        } finally {
          completed.value++;
        }
      }

      return BulkUpdateResult(successfulIds: successfulIds, failures: failures);
    } finally {
      isLoading.value = false;
    }
  }
}
