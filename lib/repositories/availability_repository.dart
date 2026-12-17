import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/availability_model.dart';
import '../models/timetable_version.dart';

class AvailabilityRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Check that the snapshot is server-confirmed.

  bool isFresh(SnapshotMetadata metadata) {
    return !metadata.isFromCache && !metadata.hasPendingWrites;
  }

  // ==========================================
  // WATCH CURRENT ACTIVE TIMETABLE ID
  // ==========================================

  Stream<AvailabilityFeed<String?>> watchActiveId() {
    return _db
        .collection('app_config')
        .doc('active_timetable')
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final id = snapshot.data()?['versionId'] as String?;

          return AvailabilityFeed<String?>(
            data: id,
            fresh: isFresh(snapshot.metadata),
          );
        });
  }

  // ==========================================
  // WATCH SELECTED TIMETABLE VERSION
  // ==========================================

  Stream<AvailabilityFeed<TimetableVersion?>> watchVersion(String versionId) {
    return _db
        .collection('timetable_versions')
        .doc(versionId)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          if (!snapshot.exists) {
            return AvailabilityFeed<TimetableVersion?>(
              data: null,
              fresh: isFresh(snapshot.metadata),
            );
          }

          final version = TimetableVersion.fromFirestore(snapshot);

          if (snapshot.data()!['eventCount'] != version.draft.lectures.length) {
            throw const FormatException('Incomplete timetable version.');
          }

          return AvailabilityFeed<TimetableVersion?>(
            data: version,
            fresh: isFresh(snapshot.metadata),
          );
        });
  }

  // ==========================================
  // WATCH REGISTERED CLASSROOMS
  // ==========================================

  Stream<AvailabilityFeed<List<AvailabilityRoom>>> watchRooms() {
    return _db.collection('rooms').snapshots(includeMetadataChanges: true).map((
      snapshot,
    ) {
      final rooms = snapshot.docs.map((document) {
        final data = document.data();

        final equipment = data['equipment'] is Map
            ? Map<String, dynamic>.from(data['equipment'] as Map)
            : <String, dynamic>{};

        bool? equipmentValue(String key) {
          final value = equipment[key];

          return value is bool ? value : null;
        }

        return AvailabilityRoom(
          id: document.id,

          roomNumber: data['roomNumber'] as String? ?? document.id,

          buildingId: data['buildingId'] as String?,

          buildingName: data['buildingName'] as String?,

          floor: data['floor'] as int?,

          roomType: data['roomType'] as String? ?? 'Other',

          capacity: data['capacity'] as int?,

          status: data['roomNumber'] == null
              ? 'unknown'
              : data['status'] as String? ?? 'unknown',

          equipment: {
            'projector': equipmentValue('projector'),

            'airConditioning': equipmentValue('airConditioning'),

            'whiteboard': equipmentValue('whiteboard'),

            'computers': equipmentValue('computers'),
          },
        );
      }).toList();

      rooms.sort((a, b) => a.roomNumber.compareTo(b.roomNumber));

      return AvailabilityFeed<List<AvailabilityRoom>>(
        data: rooms,

        fresh: isFresh(snapshot.metadata),
      );
    });
  }

  // ==========================================
  // WATCH UNIVERSITY BUILDINGS
  // ==========================================

  Stream<AvailabilityFeed<List<AvailabilityBuilding>>> watchBuildings() {
    return _db
        .collection('buildings')
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final buildings = snapshot.docs.map((document) {
            final data = document.data();

            return AvailabilityBuilding(
              id: document.id,

              name: data['name'] as String? ?? document.id,

              isActive: data['isActive'] as bool?,
            );
          }).toList();

          buildings.sort((a, b) => a.name.compareTo(b.name));

          return AvailabilityFeed<List<AvailabilityBuilding>>(
            data: buildings,

            fresh: isFresh(snapshot.metadata),
          );
        });
  }
}
