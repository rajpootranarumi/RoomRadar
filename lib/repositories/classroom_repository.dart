import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/classroom_model.dart';
import '../data/cs_room_catalog.dart';

class ClassroomRepository {
  ClassroomRepository._();

  static final ClassroomRepository instance = ClassroomRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  // ==========================================
  // DEFAULT CLASSROOM EQUIPMENT
  // ==========================================

  Map<String, bool?> defaultEquipment(String roomNumber) {
    final isComputerLab = roomNumber.trim().toUpperCase().startsWith('CLAB-');

    return {
      'projector': true,
      'airConditioning': true,
      'whiteboard': true,
      'computers': isComputerLab,
    };
  }

  // ==========================================
  // GENERATE CLASSROOM ID
  // ==========================================

  String roomId(String roomNumber) {
    return 'room_${roomNumber.trim().toUpperCase()}';
  }

  // ==========================================
  // RETRIEVE BUILDINGS
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>> watchBuildings() {
    return _db.collection('buildings').snapshots();
  }

  // ==========================================
  // REAL-TIME CLASSROOM RETRIEVAL
  // ==========================================

  Stream<List<ClassroomModel>> watchClassrooms() {
    return _rooms.snapshots().map((snapshot) {
      final rooms = snapshot.docs.map(ClassroomModel.fromFirestore).toList();

      rooms.sort((a, b) => a.roomNumber.compareTo(b.roomNumber));

      return rooms;
    });
  }

  // ==========================================
  // RETRIEVE EXISTING CLASSROOM NAMES
  // ==========================================

  Future<Set<String>> existingRoomNames() async {
    final snapshot = await _rooms.get(const GetOptions(source: Source.server));

    return snapshot.docs.map((doc) {
      return doc.data()['roomNumber'].toString().trim().toUpperCase();
    }).toSet();
  }

  // ==========================================
  // CREATE CLASSROOM WITHOUT DUPLICATES
  // ==========================================

  Future<bool> createIfMissing(ClassroomModel classroom) async {
    final ref = _rooms.doc(classroom.id);

    return _db.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(ref);

      if (snapshot.exists) {
        return false;
      }

      transaction.set(ref, classroom.toMap());

      return true;
    });
  }

  // ==========================================
  // MANUALLY ADD CLASSROOM
  // ==========================================

  Future<void> addClassroom(ClassroomModel classroom) async {
    final existing = await existingRoomNames();

    if (existing.contains(classroom.roomNumber.trim().toUpperCase())) {
      throw Exception('This classroom already exists.');
    }

    final created = await createIfMissing(classroom);

    if (!created) {
      throw Exception('This classroom already exists.');
    }
  }

  // ==========================================
  // EDIT EXISTING CLASSROOM
  // ==========================================

  Future<void> updateClassroom(ClassroomModel classroom) async {
    final data = classroom.toMap();

    // Preserve classroom identity.

    data.remove('roomNumber');

    await _rooms.doc(classroom.id).update(data);
  }

  // ==========================================
  // CONFIGURE EXISTING CLASSROOM EQUIPMENT
  // ==========================================

  Future<bool> configureExistingEquipment({
    required String documentId,
    required String roomNumber,
  }) async {
    final ref = _rooms.doc(documentId);

    return _db.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists) {
        return false;
      }

      final data = snapshot.data()!;

      final currentEquipment = Map<String, dynamic>.from(
        data['equipment'] ?? {},
      );

      final defaults = defaultEquipment(roomNumber);

      final Map<String, dynamic> changes = {};

      for (final entry in defaults.entries) {
        // Only configure unknown equipment.
        // Preserve existing administrator changes.

        if (currentEquipment[entry.key] == null) {
          changes['equipment.${entry.key}'] = entry.value;
        }
      }

      if (changes.isEmpty) {
        return false;
      }

      transaction.update(ref, changes);

      return true;
    });
  }

  // ==========================================
  // IMPORT AND CONFIGURE CS TIMETABLE ROOMS
  // ==========================================

  Future<int> importTimetableRooms() async {
    final snapshot = await _rooms.get(const GetOptions(source: Source.server));

    final Map<String, String> existingRooms = {};

    // Store existing room names and document IDs.

    for (final doc in snapshot.docs) {
      final name = doc.data()['roomNumber'].toString().trim().toUpperCase();

      existingRooms[name] = doc.id;
    }

    int imported = 0;
    int configured = 0;

    for (final entry in CsRoomCatalog.rooms.entries) {
      final name = entry.key.trim().toUpperCase();

      // Configure previously imported classrooms.

      if (existingRooms.containsKey(name)) {
        final updated = await configureExistingEquipment(
          documentId: existingRooms[name]!,
          roomNumber: entry.key,
        );

        if (updated) {
          configured++;
        }

        continue;
      }

      // Register new classrooms with default equipment.

      final classroom = ClassroomModel(
        id: roomId(entry.key),

        buildingId: null,

        buildingName: null,

        roomNumber: entry.key,

        floor: null,

        roomType: CsRoomCatalog.roomType(entry.key),

        capacity: entry.value,

        equipment: defaultEquipment(entry.key),

        status: 'unverified',
      );

      final created = await createIfMissing(classroom);

      if (created) {
        imported++;
      } else {
        final updated = await configureExistingEquipment(
          documentId: classroom.id,
          roomNumber: entry.key,
        );

        if (updated) {
          configured++;
        }
      }
    }

    debugPrint('====================================');

    debugPrint('RoomRadar Classroom Configuration');

    debugPrint('New classrooms imported: $imported');

    debugPrint('Existing classrooms configured: $configured');

    debugPrint('====================================');

    return imported;
  }
}
