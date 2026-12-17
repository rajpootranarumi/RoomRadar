import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/classroom_model.dart';
import '../models/timetable_model.dart';
import '../models/timetable_version.dart';

import '../services/timetable_publication_service.dart';

import 'classroom_repository.dart';

class TimetableRepository {
  TimetableRepository._();

  static final TimetableRepository instance = TimetableRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final ClassroomRepository classroomRepository = ClassroomRepository.instance;

  final TimetablePublicationService publicationService =
      TimetablePublicationService.instance;

  CollectionReference<Map<String, dynamic>> get versions =>
      _db.collection('timetable_versions');

  DocumentReference<Map<String, dynamic>> get activeConfig =>
      _db.collection('app_config').doc('active_timetable');

  // ==========================================
  // VERIFY CURRENT ADMINISTRATOR
  // ==========================================

  Future<String> requireAdmin() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Administrator login required.');
    }

    if (!user.emailVerified) {
      throw Exception('Email verification required.');
    }

    final snapshot = await _db
        .collection('users')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));

    if (!snapshot.exists || snapshot.data()?['role'] != 'admin') {
      throw Exception('Administrator access required.');
    }

    verifySession(user.uid);

    return user.uid;
  }

  void verifySession(String uid) {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw Exception('Your login session has changed.');
    }
  }

  // ==========================================
  // DETECT CLASSROOM TYPE
  // ==========================================

  String detectRoomType(String name) {
    final normalized = name.trim().toLowerCase();

    if (normalized.startsWith('clab')) {
      return 'Computer Lab';
    }

    if (normalized.contains('seminar')) {
      return 'Seminar Room';
    }

    if (normalized.contains('lab')) {
      return 'Other';
    }

    return 'Lecture Room';
  }

  // ==========================================
  // REGISTER NEW CLASSROOMS
  // ==========================================

  Future<int> configureClassrooms(TimetableDraft draft) async {
    final uid = await requireAdmin();

    final existing = await classroomRepository.existingRoomNames();

    int created = 0;

    for (final entry in draft.rooms.entries) {
      verifySession(uid);

      final name = entry.key.trim();

      final normalized = name.toUpperCase();

      // Preserve existing classrooms and admin edits.

      if (existing.contains(normalized)) {
        continue;
      }

      final classroom = ClassroomModel(
        id: classroomRepository.roomId(name),

        buildingId: null,

        buildingName: null,

        roomNumber: name,

        floor: null,

        roomType: detectRoomType(name),

        capacity: entry.value,

        equipment: classroomRepository.defaultEquipment(name),

        status: 'unverified',
      );

      final success = await classroomRepository.createIfMissing(classroom);

      if (success) {
        created++;
      }

      existing.add(normalized);
    }

    return created;
  }

  // ==========================================
  // CHECK PUBLICATION CONFLICTS
  // ==========================================

  Future<TimetablePublicationResult> checkPublicationConflicts(
    String versionId,
  ) async {
    final uid = await requireAdmin();

    final result = await publicationService.preview(versionId);

    verifySession(uid);

    return result;
  }

  // ==========================================
  // ENSURE PUBLICATION IS SAFE
  // ==========================================

  Future<void> ensurePublicationIsSafe(String versionId) async {
    final result = await checkPublicationConflicts(versionId);

    if (!result.canPublish) {
      throw TimetablePublicationException(result);
    }
  }

  // ==========================================
  // PUBLISH NEW TIMETABLE VERSION
  // ==========================================

  Future<String> publishTimetable(TimetableDraft draft) async {
    // Validate the extracted PDF timetable.

    draft.validate();

    final uid = await requireAdmin();

    final versionRef = versions.doc();

    verifySession(uid);

    // STEP 1:
    // Store the candidate version without activating it.

    await versionRef.set({
      ...draft.toMap(),

      'eventCount': draft.lectures.length,

      'createdBy': uid,

      'createdAt': FieldValue.serverTimestamp(),
    });

    verifySession(uid);

    // STEP 2:
    // Check approved reservations before configuring rooms.

    await ensurePublicationIsSafe(versionRef.id);

    verifySession(uid);

    // STEP 3:
    // Register any newly introduced classrooms.

    await configureClassrooms(draft);

    verifySession(uid);

    // STEP 4:
    // The trusted backend performs another conflict check
    // and activates the version in a Firestore transaction.

    await publicationService.activate(versionRef.id);

    return versionRef.id;
  }

  // ==========================================
  // RESTORE PREVIOUS TIMETABLE
  // ==========================================

  Future<void> restoreVersion(String versionId) async {
    final uid = await requireAdmin();

    // Load the requested timetable from the server.

    final snapshot = await versions
        .doc(versionId)
        .get(const GetOptions(source: Source.server));

    if (!snapshot.exists) {
      throw Exception('Timetable version does not exist.');
    }

    final version = TimetableVersion.fromFirestore(snapshot);

    version.draft.validate();

    verifySession(uid);

    // A previous version may conflict with reservations
    // that were approved after it was originally published.

    await ensurePublicationIsSafe(versionId);

    verifySession(uid);

    // Restore missing classroom registrations without
    // overwriting existing administrator configurations.

    await configureClassrooms(version.draft);

    verifySession(uid);

    // Activate only through the protected backend.

    await publicationService.activate(versionId);
  }

  // ==========================================
  // PRESERVE OLD FALL 2026 TIMETABLE
  // ==========================================

  Future<TimetableVersion?> loadLegacyTimetable() async {
    final snapshot = await _db
        .collection('weekly_timetables')
        .where('semester', isEqualTo: 'FA26')
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    final lectures = <TimetableModel>[];

    for (final document in snapshot.docs) {
      final data = document.data();

      for (final item in data['events'] as List) {
        lectures.add(
          TimetableModel.fromMap(Map<String, dynamic>.from(item as Map)),
        );
      }
    }

    final knownRooms = await _db.collection('rooms').get();

    final capacities = <String, int?>{};

    for (final room in knownRooms.docs) {
      final data = room.data();

      final name = data['roomNumber'].toString().trim().toUpperCase();

      capacities[name] = data['capacity'] as int?;
    }

    final draft = TimetableDraft(
      semester: 'FA26',

      source: 'Previously imported CS timetable',

      rooms: {
        for (final lecture in lectures)
          lecture.room: capacities[lecture.room.trim().toUpperCase()],
      },

      lectures: lectures,

      warnings: const [],
    );

    draft.validate();

    return TimetableVersion(id: 'legacy', draft: draft, createdAt: null);
  }

  // ==========================================
  // REAL-TIME ACTIVE TIMETABLE
  // ==========================================

  Stream<TimetableVersion?> watchActiveTimetable() {
    return activeConfig.snapshots().asyncMap((snapshot) async {
      // Preserve legacy timetable support.

      if (!snapshot.exists) {
        return loadLegacyTimetable();
      }

      final id = snapshot.data()!['versionId'] as String;

      final version = await versions.doc(id).get();

      if (!version.exists) {
        throw Exception('Active timetable version is missing.');
      }

      return TimetableVersion.fromFirestore(version);
    });
  }

  // ==========================================
  // RETRIEVE ACTIVE LECTURES
  // ==========================================

  Stream<List<TimetableModel>> watchTimetable() {
    return watchActiveTimetable().map(
      (version) => version?.draft.lectures ?? <TimetableModel>[],
    );
  }

  // ==========================================
  // TIMETABLE VERSION HISTORY
  // ==========================================

  Stream<List<TimetableVersion>> watchHistory() {
    return versions
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map(TimetableVersion.fromFirestore).toList();
        });
  }
}
