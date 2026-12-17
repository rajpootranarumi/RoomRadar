import 'package:cloud_firestore/cloud_firestore.dart';

class BuildingModel {
  final String id;
  final String name;
  final int floorCount;
  final bool isActive;

  const BuildingModel({
    required this.id,
    required this.name,
    required this.floorCount,
    required this.isActive,
  });

  // Convert Firestore document into BuildingModel
  factory BuildingModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;

    return BuildingModel(
      id: document.id,
      name: data['name'] as String,
      floorCount: data['floorCount'] as int,
      isActive: data['isActive'] as bool,
    );
  }

  // Convert BuildingModel into Firestore data
  Map<String, dynamic> toMap() {
    return {'name': name, 'floorCount': floorCount, 'isActive': isActive};
  }

  // Generate floor names automatically
  List<String> get floors {
    return List.generate(floorCount, (index) {
      if (index == 0) {
        return 'Ground Floor';
      }

      return 'Floor $index';
    });
  }
}
