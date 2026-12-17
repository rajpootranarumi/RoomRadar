import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/reservation_model.dart';
import '../models/confirmed_booking.dart';
import '../models/timetable_version.dart';

import 'booking_schedule_repository.dart';

class ReservationRepository {
  ReservationRepository._();

  static final instance = ReservationRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final bookingRepository = BookingScheduleRepository.instance;

  static const serverOptions = GetOptions(source: Source.server);

  DocumentReference<Map<String, dynamic>> get activeConfig =>
      _db.collection('app_config').doc('active_timetable');

  CollectionReference<Map<String, dynamic>> get reservations =>
      _db.collection('reservations');

  // ==========================================
  // LOAD ACTIVE TIMETABLE
  // ==========================================

  Future<TimetableVersion> loadActiveTimetable() async {
    final config = await activeConfig.get(serverOptions);

    final versionId = config.data()?['versionId'] as String?;

    if (versionId == null) {
      throw Exception('No timetable has been published.');
    }

    final document = await _db
        .collection('timetable_versions')
        .doc(versionId)
        .get(serverOptions);

    if (!document.exists) {
      throw Exception('Active timetable is unavailable.');
    }

    final version = TimetableVersion.fromFirestore(document);

    if (document.data()?['eventCount'] != version.draft.lectures.length) {
      throw Exception('Active timetable is incomplete.');
    }

    return version;
  }

  // ==========================================
  // CHECK CONFIRMED TEACHER AND SECTION BOOKINGS
  // ==========================================

  void validateConfirmedBookings(
    ReservationPlan plan,
    List<ConfirmedBooking> bookings,
  ) {
    for (final booking in bookings) {
      if (!booking.overlaps(plan.startMinutes, plan.endMinutes)) {
        continue;
      }

      if (booking.matchesTeacher(plan.teacher)) {
        throw Exception(
          'Teacher already has a confirmed '
          'makeup reservation: ${booking.timeRange}.',
        );
      }

      if (booking.matchesSection(plan.section)) {
        throw Exception(
          'Student section already has a confirmed '
          'makeup reservation: ${booking.timeRange}.',
        );
      }
    }
  }

  // ==========================================
  // CHECK CONFIRMED CLASSROOM BOOKINGS
  // ==========================================

  bool roomIsNotReserved(
    ReservationPlan plan,
    ReservationRoom room,
    List<ConfirmedBooking> bookings,
  ) {
    return !bookings.any(
      (booking) =>
          booking.matchesRoom(room.id, room.name) &&
          booking.overlaps(plan.startMinutes, plan.endMinutes),
    );
  }

  // ==========================================
  // FIND SUITABLE CLASSROOMS
  // ==========================================

  Future<List<ReservationRoom>> findRooms(ReservationPlan plan) async {
    final version = await loadActiveTimetable();

    // Validate against regular university lectures.

    plan.validateSchedule(version);

    // Retrieve confirmed bookings for this exact date.

    final bookings = await bookingRepository.loadBookings(
      campusTime(plan.startAt),
    );

    // Reject busy teachers or student sections.

    validateConfirmedBookings(plan, bookings);

    final roomSnapshot = await _db.collection('rooms').get(serverOptions);

    final buildingSnapshot = await _db
        .collection('buildings')
        .get(serverOptions);

    final buildings = {
      for (final document in buildingSnapshot.docs)
        document.id: document.data()['isActive'] == true,
    };

    final rooms = roomSnapshot.docs.map(ReservationRoom.fromFirestore).toList();

    final roomCounts = <String, int>{};

    for (final room in rooms) {
      final name = normalizeReservationText(room.name);

      roomCounts[name] = (roomCounts[name] ?? 0) + 1;
    }

    final suitable = rooms.where((room) {
      // Operational status and capacity.

      if (!room.fits(plan.attendees)) {
        return false;
      }

      // Check unique classroom name.

      final name = normalizeReservationText(room.name);

      if (roomCounts[name] != 1) {
        return false;
      }

      // Check building status.

      if (room.buildingId != null && buildings[room.buildingId] != true) {
        return false;
      }

      // Check regular timetable conflicts.

      if (!plan.roomIsFree(version, room.name)) {
        return false;
      }

      // NEW: Check confirmed makeup reservations.

      if (!roomIsNotReserved(plan, room, bookings)) {
        return false;
      }

      return true;
    }).toList();

    // Recommend the smallest suitable room first.

    suitable.sort((a, b) {
      final comparison = a.capacity!.compareTo(b.capacity!);

      if (comparison != 0) {
        return comparison;
      }

      return a.name.compareTo(b.name);
    });

    return suitable;
  }

  // ==========================================
  // SUBMIT RESERVATION REQUEST
  // ==========================================

  Future<String> submitRequest({
    required ReservationPlan plan,
    required ReservationRoom selectedRoom,
  }) async {
    plan.validate();

    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Login required.');
    }

    final requestRef = reservations.doc();

    await _db.runTransaction((transaction) async {
      // Check the latest active timetable version.

      final config = await transaction.get(activeConfig);

      final currentVersion = config.data()?['versionId'] as String?;

      if (currentVersion != plan.versionId) {
        throw Exception('Timetable changed. Search for classrooms again.');
      }

      final versionSnapshot = await transaction.get(
        _db.collection('timetable_versions').doc(plan.versionId),
      );

      if (!versionSnapshot.exists) {
        throw Exception('Timetable no longer exists.');
      }

      final version = TimetableVersion.fromFirestore(versionSnapshot);

      if (versionSnapshot.data()?['eventCount'] !=
          version.draft.lectures.length) {
        throw Exception('Active timetable is incomplete.');
      }

      // Verify requester role.

      final userSnapshot = await transaction.get(
        _db.collection('users').doc(user.uid),
      );

      final role = userSnapshot.data()?['role'];

      if (role != 'student' && role != 'faculty') {
        throw Exception(
          'Only students and approved faculty '
          'can submit reservation requests.',
        );
      }

      // Verify the selected classroom again.

      final roomSnapshot = await transaction.get(
        _db.collection('rooms').doc(selectedRoom.id),
      );

      if (!roomSnapshot.exists) {
        throw Exception('Selected classroom no longer exists.');
      }

      final room = ReservationRoom.fromFirestore(roomSnapshot);

      if (!room.fits(plan.attendees)) {
        throw Exception('Classroom is no longer suitable.');
      }

      if (room.buildingId != null) {
        final building = await transaction.get(
          _db.collection('buildings').doc(room.buildingId!),
        );

        if (building.data()?['isActive'] != true) {
          throw Exception('Classroom building is unavailable.');
        }
      }

      // NEW: Read confirmed bookings inside
      // the same transaction.

      final bookingDocument = await transaction.get(
        bookingRepository.documentForDate(campusTime(plan.startAt)),
      );

      final bookings = bookingRepository.parseBookings(bookingDocument);

      // Recheck regular lecture conflicts.

      plan.validateSchedule(version);

      if (!plan.roomIsFree(version, room.name)) {
        throw Exception('Classroom is occupied by a regular lecture.');
      }

      // Recheck confirmed teacher/section conflicts.

      validateConfirmedBookings(plan, bookings);

      // Recheck the selected classroom booking.

      if (!roomIsNotReserved(plan, room, bookings)) {
        throw Exception(
          'This classroom has already been reserved. '
          'Search for another classroom.',
        );
      }

      // All reads and checks are completed.
      // Create a pending reservation request.

      transaction.set(requestRef, {
        'requestedBy': user.uid,

        'requesterRole': role,

        'versionId': plan.versionId,

        'roomId': room.id,

        'roomNumber': room.name,

        'subject': plan.subject,

        'teacher': plan.teacher,

        'section': plan.section,

        'reason': plan.reason,

        'attendees': plan.attendees,

        'startAt': Timestamp.fromDate(plan.startAt),

        'endAt': Timestamp.fromDate(plan.endAt),

        'status': 'pending',

        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    return requestRef.id;
  }

  // ==========================================
  // PERSONAL RESERVATION HISTORY
  // ==========================================

  Stream<List<ReservationModel>> watchMyReservations() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream<List<ReservationModel>>.error(Exception('Login required.'));
    }

    return reservations
        .where('requestedBy', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
          final records = snapshot.docs
              .map(ReservationModel.fromFirestore)
              .toList();

          records.sort((a, b) {
            final first = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

            final second =
                b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

            return second.compareTo(first);
          });

          return records;
        });
  }
}
