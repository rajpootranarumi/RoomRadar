import 'package:get/get.dart';

import '../models/classroom_model.dart';
import '../repositories/classroom_repository.dart';

class ClassroomController extends GetxController {
  final ClassroomRepository repository = ClassroomRepository.instance;

  final isLoading = false.obs;

  static const roomTypes = [
    'Lecture Room',
    'Computer Lab',
    'Seminar Room',
    'Other',
  ];

  static const roomStatuses = ['active', 'maintenance', 'unverified'];

  // Import actual CS timetable classrooms.

  Future<int> importRooms() async {
    if (isLoading.value) {
      throw Exception('Another operation is in progress.');
    }

    isLoading.value = true;

    try {
      return await repository.importTimetableRooms();
    } finally {
      isLoading.value = false;
    }
  }

  // Add or edit classroom information.

  Future<void> saveClassroom({
    ClassroomModel? existing,
    required String roomNumber,
    required String? buildingId,
    required String? buildingName,
    required int? floor,
    required int? floorCount,
    required String roomType,
    required String capacity,
    required Map<String, bool?> equipment,
    required String status,
  }) async {
    if (isLoading.value) {
      throw Exception('Another operation is in progress.');
    }

    final number = existing?.roomNumber ?? roomNumber.trim();

    // Validate classroom name.

    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9. ()-]{0,79}$').hasMatch(number)) {
      throw Exception('Enter a valid classroom name.');
    }

    // Validate optional seating capacity.

    final seats = capacity.trim().isEmpty
        ? null
        : int.tryParse(capacity.trim());

    if (capacity.trim().isNotEmpty &&
        (seats == null || seats < 1 || seats > 1000)) {
      throw Exception('Enter a valid seating capacity.');
    }

    // Validate room type.

    if (!roomTypes.contains(roomType)) {
      throw Exception('Invalid classroom type.');
    }

    // Validate operational status.

    if (!roomStatuses.contains(status)) {
      throw Exception('Invalid classroom status.');
    }

    // Building and floor information is optional.

    if (buildingId != null) {
      if (buildingName == null ||
          buildingName.trim().isEmpty ||
          floorCount == null ||
          floorCount < 1) {
        throw Exception('Invalid building information.');
      }

      if (floor != null && (floor < 0 || floor >= floorCount)) {
        throw Exception('Select a valid floor.');
      }
    } else if (buildingName != null || floor != null) {
      throw Exception('Select a building before assigning a floor.');
    }

    // Active classrooms no longer require
    // complete location or capacity information.

    isLoading.value = true;

    try {
      final classroom = ClassroomModel(
        id: existing?.id ?? repository.roomId(number),

        buildingId: buildingId,

        buildingName: buildingName,

        roomNumber: number,

        floor: floor,

        roomType: roomType,

        capacity: seats,

        equipment: Map<String, bool?>.from(equipment),

        status: status,
      );

      if (existing == null) {
        await repository.addClassroom(classroom);
      } else {
        await repository.updateClassroom(classroom);
      }
    } finally {
      isLoading.value = false;
    }
  }
}
