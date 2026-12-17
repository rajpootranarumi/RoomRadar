import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/classroom_model.dart';

class BulkClassroomRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> updateRoom({
    required ClassroomModel room,
    required String? buildingId,
    required int? floor,
    required Map<String, bool?> equipmentChanges,
    required String? status,
  }) async {
    final roomRef = _db.collection('rooms').doc(room.id);

    await _db.runTransaction<void>((transaction) async {
      final roomSnapshot = await transaction.get(roomRef);

      if (!roomSnapshot.exists) {
        throw Exception('Classroom no longer exists.');
      }

      final current = roomSnapshot.data()!;

      final Map<String, dynamic> changes = {};

      String? finalBuildingId = current['buildingId'] as String?;

      int? finalFloor = current['floor'] as int?;

      final String finalStatus = status ?? (current['status'] as String);

      // Validate operational status.

      if (!['active', 'maintenance', 'unverified'].contains(finalStatus)) {
        throw Exception('Invalid classroom status.');
      }

      // Assign a new location only when requested.

      if (buildingId != null) {
        if (floor == null) {
          throw Exception('Please select a floor.');
        }

        finalBuildingId = buildingId;
        finalFloor = floor;
      }

      // Validate assigned buildings when available.

      if (finalBuildingId != null) {
        final buildingRef = _db.collection('buildings').doc(finalBuildingId);

        final buildingSnapshot = await transaction.get(buildingRef);

        if (!buildingSnapshot.exists) {
          throw Exception('Selected building does not exist.');
        }

        final building = buildingSnapshot.data()!;

        final floorCount = building['floorCount'] as int;

        if (finalFloor != null &&
            (finalFloor < 0 || finalFloor >= floorCount)) {
          throw Exception('Invalid classroom floor.');
        }

        if (finalStatus == 'active' && building['isActive'] != true) {
          throw Exception('The assigned building is inactive.');
        }

        if (buildingId != null) {
          changes['buildingId'] = finalBuildingId;
          changes['buildingName'] = building['name'];
          changes['floor'] = finalFloor;
        }
      }

      // IMPORTANT:
      // Missing building, floor or seating capacity
      // no longer prevents classroom activation.

      // Update only selected equipment fields.

      const allowedEquipment = [
        'projector',
        'airConditioning',
        'whiteboard',
        'computers',
      ];

      for (final entry in equipmentChanges.entries) {
        if (!allowedEquipment.contains(entry.key)) {
          throw Exception('Invalid equipment field.');
        }

        changes['equipment.${entry.key}'] = entry.value;
      }

      // Update operational status.

      if (status != null) {
        changes['status'] = status;
      }

      if (changes.isEmpty) {
        throw Exception('No changes selected.');
      }

      // Save changes to Firestore.

      transaction.update(roomRef, changes);
    });
  }
}
