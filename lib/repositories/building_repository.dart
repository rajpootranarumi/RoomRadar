import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/building_model.dart';

class BuildingRepository {
  // Singleton repository
  static final BuildingRepository _instance = BuildingRepository._internal();

  factory BuildingRepository() => _instance;

  BuildingRepository._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get buildings =>
      _db.collection('buildings');

  // ==========================================
  // READ BUILDINGS IN REAL TIME
  // ==========================================

  Stream<List<BuildingModel>> watchBuildings() {
    return buildings.orderBy('name').snapshots().map((snapshot) {
      return snapshot.docs
          .map((document) => BuildingModel.fromFirestore(document))
          .toList();
    });
  }

  // ==========================================
  // CREATE BUILDING
  // ==========================================

  Future<void> addBuilding(BuildingModel building) async {
    await buildings.add(building.toMap());
  }

  // ==========================================
  // UPDATE BUILDING
  // ==========================================

  Future<void> updateBuilding(BuildingModel building) async {
    await buildings.doc(building.id).update({
      'name': building.name,
      'floorCount': building.floorCount,
    });
  }

  // ==========================================
  // ARCHIVE OR RESTORE BUILDING
  // ==========================================

  Future<void> setBuildingStatus(String id, bool isActive) async {
    await buildings.doc(id).update({'isActive': isActive});
  }
}
