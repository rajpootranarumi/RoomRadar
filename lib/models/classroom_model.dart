import 'package:cloud_firestore/cloud_firestore.dart';

class ClassroomModel {
  final String id;
  final String? buildingId;
  final String? buildingName;
  final String roomNumber;
  final int? floor;
  final String roomType;
  final int? capacity;
  final Map<String, bool?> equipment;
  final String status;

  static const Map<String, bool?> unknownEquipment = {
    'projector': null,
    'airConditioning': null,
    'whiteboard': null,
    'computers': null,
  };

  ClassroomModel({
    required this.id,
    required this.buildingId,
    required this.buildingName,
    required this.roomNumber,
    required this.floor,
    required this.roomType,
    required this.capacity,
    required this.equipment,
    required this.status,
  });

  factory ClassroomModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data()!;

    return ClassroomModel(
      id: doc.id,
      buildingId: data['buildingId'] as String?,
      buildingName: data['buildingName'] as String?,
      roomNumber: data['roomNumber'] as String,
      floor: data['floor'] as int?,
      roomType: data['roomType'] as String,
      capacity: data['capacity'] as int?,
      equipment: {
        ...unknownEquipment,
        ...Map<String, bool?>.from(data['equipment'] ?? {}),
      },
      status: data['status'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'buildingId': buildingId,
      'buildingName': buildingName,
      'roomNumber': roomNumber,
      'floor': floor,
      'roomType': roomType,
      'capacity': capacity,
      'equipment': equipment,
      'status': status,
    };
  }
}
