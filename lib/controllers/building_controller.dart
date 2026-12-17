import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/building_model.dart';
import '../repositories/building_repository.dart';

class BuildingController {
  final BuildingRepository _repository = BuildingRepository();

  // Get buildings in real time
  Stream<List<BuildingModel>> get buildingStream {
    return _repository.watchBuildings();
  }

  // ==========================================
  // SAVE BUILDING
  // ==========================================

  Future<String?> saveBuilding({
    String? id,
    required String name,
    required int floorCount,
  }) async {
    final buildingName = name.trim();

    if (buildingName.isEmpty || buildingName.length > 100) {
      return 'Enter a valid building name.';
    }

    if (floorCount < 1 || floorCount > 20) {
      return 'Floor count must be between 1 and 20.';
    }

    try {
      final building = BuildingModel(
        id: id ?? '',
        name: buildingName,
        floorCount: floorCount,
        isActive: true,
      );

      if (id == null) {
        await _repository.addBuilding(building);
      } else {
        await _repository.updateBuilding(building);
      }

      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Database operation failed.';
    } catch (_) {
      return 'Unable to save building.';
    }
  }

  // ==========================================
  // ARCHIVE OR RESTORE BUILDING
  // ==========================================

  Future<String?> changeStatus(String id, bool isActive) async {
    try {
      await _repository.setBuildingStatus(id, isActive);

      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Unable to update building.';
    } catch (_) {
      return 'Building status update failed.';
    }
  }
}
