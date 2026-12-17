import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../models/academic_profile_model.dart';
import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

import '../../repositories/academic_profile_repository.dart';
import '../../repositories/timetable_repository.dart';

import '../../screens/admin/manage_reservations_screen.dart';
import '../../screens/common/my_reservations_screen.dart';

typedef DataMap = Map<String, dynamic>;

class DashboardOverview extends StatefulWidget {
  final String uid;
  final String role;
  final int? unreadCount;

  final VoidCallback onOpenProfile;
  final VoidCallback onOpenDashboard;

  const DashboardOverview({
    super.key,
    required this.uid,
    required this.role,
    required this.unreadCount,
    required this.onOpenProfile,
    required this.onOpenDashboard,
  });

  @override
  State<DashboardOverview> createState() => _DashboardOverviewState();
}

class _DashboardOverviewState extends State<DashboardOverview> {
  final FirebaseFirestore db = FirebaseFirestore.instance;

  final timetableRepository = TimetableRepository.instance;

  final profileRepository = AcademicProfileRepository.instance;

  late final Stream<_DashboardSchedule> scheduleStream;

  Stream<AcademicProfileModel?>? profileStream;

  late final Stream<QuerySnapshot<DataMap>> reservationStream;

  Stream<QuerySnapshot<DataMap>>? usersStream;
  Stream<QuerySnapshot<DataMap>>? roomsStream;
  Stream<QuerySnapshot<DataMap>>? buildingsStream;

  late Stream<DocumentSnapshot<DataMap>> bookingStream;

  late DateTime now;

  Timer? timer;

  Color get primaryColor => UiPalette.of(context).primary;

  Color get backgroundColor => UiPalette.of(context).background;

  static const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  bool get isAdmin => widget.role == 'admin';

  bool get isStudent => widget.role == 'student';

  bool get isFaculty => widget.role == 'faculty';

  // ==========================================
  // INITIALIZE REAL-TIME STREAMS
  // ==========================================

  @override
  void initState() {
    super.initState();

    now = campusNow();

    scheduleStream = watchSchedule();

    Query<DataMap> query = db.collection('reservations');

    if (!isAdmin) {
      query = query.where('requestedBy', isEqualTo: widget.uid);
    }

    reservationStream = query.snapshots(includeMetadataChanges: true);

    if (isStudent || isFaculty) {
      profileStream = profileRepository.watchProfile(widget.uid);
    }

    if (isAdmin) {
      usersStream = db
          .collection('users')
          .snapshots(includeMetadataChanges: true);

      roomsStream = db
          .collection('rooms')
          .snapshots(includeMetadataChanges: true);

      buildingsStream = db
          .collection('buildings')
          .snapshots(includeMetadataChanges: true);
    }

    initializeBookingStream();

    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;

      final updatedTime = campusNow();

      final dateChanged = dateKey(updatedTime) != dateKey(now);

      setState(() {
        now = updatedTime;

        if (dateChanged) {
          initializeBookingStream();
        }
      });
    });
  }

  @override
  void dispose() {
    timer?.cancel();

    super.dispose();
  }

  // ==========================================
  // PAKISTAN STANDARD TIME
  // ==========================================

  DateTime campusNow() {
    return DateTime.now().toUtc().add(const Duration(hours: 5));
  }

  DateTime campusDate(DateTime value) {
    return DateTime.utc(value.year, value.month, value.day);
  }

  String dateKey(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');

    final day = value.day.toString().padLeft(2, '0');

    return '${value.year}-$month-$day';
  }

  int get currentMinute => now.hour * 60 + now.minute;

  String get today => weekdays[now.weekday - 1];

  String formatTime(int minutes) {
    final hour = minutes ~/ 60;

    final minute = (minutes % 60).toString().padLeft(2, '0');

    return '${hour.toString().padLeft(2, '0')}:$minute';
  }

  String timestampLabel(Timestamp timestamp) {
    final local = timestamp.toDate().toUtc().add(const Duration(hours: 5));

    return '${dateKey(local)} • '
        '${formatTime(local.hour * 60 + local.minute)} PKT';
  }

  String normalize(dynamic value) {
    return (value ?? '').toString().trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
  }

  bool matchesDay(String lectureDay, String day) {
    final first = normalize(lectureDay);

    final second = normalize(day);

    return first == second || first == second.substring(0, 3);
  }

  bool overlaps(int start, int end, int otherStart, int otherEnd) {
    return start < otherEnd && otherStart < end;
  }

  // ==========================================
  // REAL-TIME ACTIVE TIMETABLE
  // ==========================================

  Stream<_DashboardSchedule> watchSchedule() {
    return timetableRepository.activeConfig
        .snapshots(includeMetadataChanges: true)
        .asyncMap((pointer) async {
          if (!pointer.exists) {
            final legacy = await timetableRepository.loadLegacyTimetable();

            return _DashboardSchedule(version: legacy, fresh: false);
          }

          final id = pointer.data()?['versionId'];

          if (id is! String || id.isEmpty) {
            throw StateError('Invalid active timetable configuration.');
          }

          final versionSnapshot = await timetableRepository.versions
              .doc(id)
              .get();

          if (!versionSnapshot.exists) {
            throw StateError('Active timetable version is missing.');
          }

          final version = TimetableVersion.fromFirestore(versionSnapshot);

          version.draft.validate();

          final fresh =
              !pointer.metadata.isFromCache &&
              !pointer.metadata.hasPendingWrites &&
              !versionSnapshot.metadata.isFromCache;

          return _DashboardSchedule(version: version, fresh: fresh);
        });
  }

  // ==========================================
  // TODAY'S CONFIRMED BOOKING LEDGER
  // ==========================================

  void initializeBookingStream() {
    bookingStream = db
        .collection('reservation_day_locks')
        .doc(dateKey(now))
        .snapshots(includeMetadataChanges: true);
  }

  bool freshMetadata(SnapshotMetadata metadata) {
    return !metadata.isFromCache && !metadata.hasPendingWrites;
  }

  List<_DashboardBooking>? readBookings(DocumentSnapshot<DataMap> snapshot) {
    // Never claim availability from stale booking data.

    if (!freshMetadata(snapshot.metadata)) {
      return null;
    }

    if (!snapshot.exists) {
      return [];
    }

    final data = snapshot.data();

    if (data == null ||
        data['date'] != dateKey(now) ||
        data['bookings'] is! List) {
      return null;
    }

    final result = <_DashboardBooking>[];

    final seen = <String>{};

    for (final raw in data['bookings'] as List) {
      if (raw is! Map) return null;

      final id = raw['reservationId'];
      final roomId = raw['roomId'];
      final room = raw['roomNumber'];
      final teacher = raw['teacher'];
      final section = raw['section'];
      final start = raw['start'];
      final end = raw['end'];

      if (id is! String ||
          id.isEmpty ||
          !seen.add(id) ||
          roomId is! String ||
          roomId.isEmpty ||
          room is! String ||
          room.trim().isEmpty ||
          teacher is! String ||
          teacher.trim().isEmpty ||
          section is! String ||
          section.trim().isEmpty ||
          start is! int ||
          end is! int ||
          start < 0 ||
          end > 1440 ||
          start >= end) {
        return null;
      }

      result.add(
        _DashboardBooking(
          reservationId: id,
          roomId: roomId,
          room: room,
          teacher: teacher,
          section: section,
          start: start,
          end: end,
        ),
      );
    }

    return result;
  }

  // ==========================================
  // REUSABLE SECTION HEADING
  // ==========================================

  Widget heading(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          color: primaryColor,
          fontSize: 21,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ==========================================
  // INFORMATION / LOADING CARD
  // ==========================================

  Widget information(String message) {
    return Card(
      child: Padding(padding: const EdgeInsets.all(18), child: Text(message)),
    );
  }

  // ==========================================
  // STATISTICS CARD
  // ==========================================

  Widget statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return SizedBox(
      width: 165,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color),
              ),

              const SizedBox(height: 12),

              Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 5),

              Text(title, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  Widget stats(List<Widget> cards) {
    return Wrap(spacing: 8, runSpacing: 8, children: cards);
  }

  // ==========================================
  // DASHBOARD HEADER
  // ==========================================

  Widget welcomeCard() {
    return Card(
      color: primaryColor,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAdmin
                  ? 'Administrator Overview'
                  : isStudent
                  ? 'Student Overview'
                  : 'Faculty Overview',
              style: TextStyle(
                color: UiPalette.of(context).onPrimary,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              '$today, ${dateKey(now)}',
              style: TextStyle(color: UiPalette.of(context).onPrimary),
            ),

            const SizedBox(height: 5),

            Text(
              'Campus time: '
              '${formatTime(currentMinute)} PKT',
              style: TextStyle(
                color: UiPalette.of(context).onPrimary.withValues(alpha: 0.88),
              ),
            ),

            const SizedBox(height: 18),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: UiPalette.of(context).onPrimary,
                side: BorderSide(
                  color: UiPalette.of(context).onPrimary.withValues(alpha: 0.6),
                ),
              ),
              onPressed: widget.onOpenDashboard,
              icon: const Icon(Icons.dashboard_outlined),
              label: const Text('Open Dashboard'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PERSONAL TIMETABLE FILTER
  // ==========================================

  List<TimetableModel> personalLectures(
    TimetableVersion version,
    AcademicProfileModel profile,
  ) {
    return version.draft.lectures.where((lecture) {
      if (isStudent) {
        return normalize(lecture.section) == normalize(profile.section);
      }

      return normalize(lecture.teacher) == normalize(profile.teacher);
    }).toList();
  }

  List<TimetableModel> lecturesForDay(
    List<TimetableModel> lectures,
    String day,
  ) {
    return lectures.where((lecture) => matchesDay(lecture.day, day)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  // ==========================================
  // FIND NEXT REGULAR LECTURE
  // ==========================================

  _NextLecture? nextLecture(List<TimetableModel> lectures) {
    final firstDate = campusDate(now);

    for (int offset = 0; offset <= 7; offset++) {
      final date = firstDate.add(Duration(days: offset));

      final day = weekdays[date.weekday - 1];

      final daily = lecturesForDay(lectures, day);

      for (final lecture in daily) {
        final start = date.add(Duration(minutes: lecture.start));

        if (start.isAfter(now)) {
          return _NextLecture(lecture: lecture, date: date);
        }
      }
    }

    return null;
  }

  // ==========================================
  // LECTURE CARD
  // ==========================================

  Widget lectureCard(
    TimetableModel lecture, {
    String? date,
    bool showCurrentStatus = false,
  }) {
    String status = '';

    if (showCurrentStatus) {
      if (currentMinute >= lecture.end) {
        status = 'Completed';
      } else if (currentMinute >= lecture.start) {
        status = 'Scheduled now';
      } else {
        status = 'Upcoming';
      }
    }

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(15),

        leading: CircleAvatar(
          backgroundColor: UiPalette.of(context).tint,
          child: Icon(Icons.menu_book_outlined, color: primaryColor),
        ),

        title: Text(
          lecture.subject,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (date != null) Text(date),

              Text(
                '${formatTime(lecture.start)}'
                ' – '
                '${formatTime(lecture.end)} PKT',
              ),

              Text('Room: ${lecture.room}'),

              if (isStudent) Text('Teacher: ${lecture.teacher}'),

              if (isFaculty) Text('Section: ${lecture.section}'),

              if (status.isNotEmpty)
                Text(
                  status,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STUDENT AND FACULTY PROFILE SUMMARY
  // ==========================================

  Widget profileCard(AcademicProfileModel profile) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(15),

        leading: const CircleAvatar(child: Icon(Icons.person_outline)),

        title: Text(
          profile.timetableIdentifier,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),

        subtitle: Text(
          isStudent
              ? '${profile.department}\n'
                    '${profile.registrationNumber}'
                    ' • Semester ${profile.semester}'
              : '${profile.department}\n'
                    '${profile.designation}',
        ),

        trailing: IconButton(
          tooltip: 'Edit academic profile',
          onPressed: widget.onOpenProfile,
          icon: const Icon(Icons.edit_outlined),
        ),
      ),
    );
  }

  // ==========================================
  // TODAY'S PERSONAL MAKEUP LECTURES
  // ==========================================

  Widget todayMakeupLectures(AcademicProfileModel profile) {
    return StreamBuilder<DocumentSnapshot<DataMap>>(
      key: ValueKey('personal_bookings_${dateKey(now)}'),

      stream: bookingStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return information('Unable to load confirmed makeup lectures.');
        }

        if (!snapshot.hasData) {
          return information('Loading confirmed makeup lectures...');
        }

        final bookings = readBookings(snapshot.data!);

        if (bookings == null) {
          return information(
            'Confirmed makeup lecture information '
            'is currently unavailable.',
          );
        }

        final matching = bookings.where((booking) {
          if (isStudent) {
            return normalize(booking.section) == normalize(profile.section);
          }

          return normalize(booking.teacher) == normalize(profile.teacher);
        }).toList()..sort((a, b) => a.start.compareTo(b.start));

        if (matching.isEmpty) {
          return information('No confirmed makeup lectures for today.');
        }

        return Column(
          children: [
            for (final booking in matching)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: UiPalette.of(context).successTint,
                    child: Icon(
                      Icons.event_available,
                      color: UiPalette.of(context).success,
                    ),
                  ),

                  title: const Text('Confirmed Makeup Lecture'),

                  subtitle: Text(
                    'Room: ${booking.room}\n'
                    'Teacher: ${booking.teacher}\n'
                    'Section: ${booking.section}\n'
                    '${formatTime(booking.start)}'
                    ' – '
                    '${formatTime(booking.end)} PKT',
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ==========================================
  // PERSONAL ACADEMIC DASHBOARD
  // ==========================================

  Widget personalDashboard(_DashboardSchedule schedule) {
    return StreamBuilder<AcademicProfileModel?>(
      stream: profileStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return information('Unable to load academic profile.');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return information('Loading academic profile...');
        }

        final profile = snapshot.data;

        if (profile == null || profile.role != widget.role) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Complete your academic profile '
                    'to view your personalized schedule.',
                  ),

                  const SizedBox(height: 12),

                  FilledButton.icon(
                    onPressed: widget.onOpenProfile,
                    icon: const Icon(Icons.person_add_outlined),
                    label: const Text('Setup Academic Profile'),
                  ),
                ],
              ),
            ),
          );
        }

        final version = schedule.version;

        if (version == null) {
          return Column(
            children: [
              profileCard(profile),

              information('No active timetable is available.'),
            ],
          );
        }

        final lectures = personalLectures(version, profile);

        final daily = lecturesForDay(lectures, today);

        final weeklyMinutes = lectures.fold<int>(
          0,
          (total, lecture) => total + lecture.end - lecture.start,
        );

        final next = nextLecture(lectures);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            profileCard(profile),

            if (!schedule.fresh)
              information(
                'Showing cached or legacy timetable '
                'information. Latest publication '
                'could not be confirmed.',
              ),

            if (lectures.isEmpty)
              information(
                'Your selected section or teacher '
                'was not found in the active timetable. '
                'Please check your academic profile.',
              ),

            heading('Academic Overview'),

            stats([
              statCard(
                title: "Today's Regular Lectures",
                value: '${daily.length}',
                icon: Icons.today_outlined,
                color: UiPalette.of(context).primary,
              ),

              statCard(
                title: 'Weekly Regular Lectures',
                value: '${lectures.length}',
                icon: Icons.calendar_month_outlined,
                color: UiPalette.of(context).primary,
              ),

              statCard(
                title: 'Weekly Lecture Hours',
                value: (weeklyMinutes / 60).toStringAsFixed(1),
                icon: Icons.schedule,
                color: UiPalette.of(context).secondary,
              ),

              statCard(
                title: 'Active Semester',
                value: version.draft.semester,
                icon: Icons.school_outlined,
                color: UiPalette.of(context).secondary,
              ),
            ]),

            heading('Next Regular Lecture'),

            if (next == null)
              information('No upcoming regular lecture found.')
            else
              lectureCard(
                next.lecture,
                date:
                    '${dateKey(next.date)} • '
                    '${weekdays[next.date.weekday - 1]}',
              ),

            heading("Today's Regular Lectures"),

            if (daily.isEmpty)
              information('No regular lectures scheduled for today.')
            else
              for (final lecture in daily)
                lectureCard(lecture, showCurrentStatus: true),

            heading("Today's Confirmed Makeup Lectures"),

            todayMakeupLectures(profile),
          ],
        );
      },
    );
  }

  // ==========================================
  // RESERVATION STATISTICS
  // ==========================================

  Widget reservationOverview() {
    return StreamBuilder<QuerySnapshot<DataMap>>(
      stream: reservationStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return information('Unable to load reservation statistics.');
        }

        if (!snapshot.hasData) {
          return information('Loading reservation statistics...');
        }

        final documents = snapshot.data!.docs;

        int countStatus(String status) {
          return documents
              .where((document) => document.data()['status'] == status)
              .length;
        }

        final upcoming =
            documents.where((document) {
              final data = document.data();

              final start = data['startAt'];

              return data['status'] == 'approved' &&
                  start is Timestamp &&
                  start.toDate().isAfter(DateTime.now());
            }).toList()..sort((a, b) {
              final first = a.data()['startAt'] as Timestamp;

              final second = b.data()['startAt'] as Timestamp;

              return first.toDate().compareTo(second.toDate());
            });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!freshMetadata(snapshot.data!.metadata))
              information(
                'Reservation statistics are cached '
                'and may not be current.',
              ),

            stats([
              statCard(
                title: 'Pending Reservations',
                value: '${countStatus('pending')}',
                icon: Icons.hourglass_top,
                color: UiPalette.of(context).warning,
              ),

              statCard(
                title: 'Approved Reservations',
                value: '${countStatus('approved')}',
                icon: Icons.check_circle_outline,
                color: UiPalette.of(context).success,
              ),

              statCard(
                title: 'Upcoming Approved',
                value: '${upcoming.length}',
                icon: Icons.event_available,
                color: UiPalette.of(context).secondary,
              ),

              statCard(
                title: 'Cancelled Reservations',
                value: '${countStatus('cancelled')}',
                icon: Icons.event_busy,
                color: UiPalette.of(context).muted,
              ),
            ]),

            heading(
              isAdmin
                  ? 'Upcoming Campus Reservations'
                  : 'My Upcoming Reservations',
            ),

            if (upcoming.isEmpty)
              information('No upcoming approved reservations.'),

            for (final document in upcoming.take(3))
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.event_available,
                    color: UiPalette.of(context).success,
                  ),

                  title: Text(
                    document.data()['subject']?.toString() ?? 'Makeup Lecture',
                  ),

                  subtitle: Text(
                    'Room: '
                    '${document.data()['roomNumber']}\n'
                    '${timestampLabel(document.data()['startAt'] as Timestamp)}',
                  ),
                ),
              ),

            Align(
              alignment: Alignment.centerRight,

              child: TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => isAdmin
                          ? const ManageReservationsScreen()
                          : const MyReservationsScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.arrow_forward),
                label: Text(
                  isAdmin ? 'Manage Reservations' : 'View My Reservations',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // ADMIN USER STATISTICS
  // ==========================================

  Widget adminUsers() {
    return StreamBuilder<QuerySnapshot<DataMap>>(
      stream: usersStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return information('Unable to load registered users.');
        }

        if (!snapshot.hasData) {
          return information('Loading user statistics...');
        }

        final documents = snapshot.data!.docs;

        int countRole(String role) {
          return documents
              .where((document) => document.data()['role'] == role)
              .length;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!freshMetadata(snapshot.data!.metadata))
              information('Showing cached user statistics.'),

            stats([
              statCard(
                title: 'Registered Students',
                value: '${countRole('student')}',
                icon: Icons.school_outlined,
                color: UiPalette.of(context).primary,
              ),

              statCard(
                title: 'Approved Faculty',
                value: '${countRole('faculty')}',
                icon: Icons.person_outline,
                color: UiPalette.of(context).secondary,
              ),

              statCard(
                title: 'Pending Faculty',
                value: '${countRole('faculty_pending')}',
                icon: Icons.person_add_outlined,
                color: UiPalette.of(context).warning,
              ),

              statCard(
                title: 'Administrators',
                value: '${countRole('admin')}',
                icon: Icons.admin_panel_settings,
                color: UiPalette.of(context).secondary,
              ),
            ]),
          ],
        );
      },
    );
  }

  // ==========================================
  // CALCULATE CURRENT ROOM AVAILABILITY
  // ==========================================

  int? countFreeRooms({
    required _DashboardSchedule schedule,
    required QuerySnapshot<DataMap> rooms,
    required QuerySnapshot<DataMap> buildings,
    required DocumentSnapshot<DataMap> ledger,
  }) {
    final version = schedule.version;

    if (version == null ||
        !schedule.fresh ||
        !freshMetadata(rooms.metadata) ||
        !freshMetadata(buildings.metadata)) {
      return null;
    }

    final bookings = readBookings(ledger);

    if (bookings == null) {
      return null;
    }

    final daily = lecturesForDay(version.draft.lectures, today);

    // No verified schedule coverage for this day.

    if (daily.isEmpty) return null;

    final knownRooms = version.draft.rooms.keys.map(normalize).toSet();

    final activeBuildings = buildings.docs
        .where((document) => document.data()['isActive'] == true)
        .map((document) => document.id)
        .toSet();

    final nameCounts = <String, int>{};

    for (final room in rooms.docs) {
      final name = normalize(room.data()['roomNumber']);

      nameCounts[name] = (nameCounts[name] ?? 0) + 1;
    }

    int free = 0;

    for (final room in rooms.docs) {
      final data = room.data();

      final name = normalize(data['roomNumber']);

      final buildingId = data['buildingId'];

      if (name.isEmpty ||
          nameCounts[name] != 1 ||
          !knownRooms.contains(name) ||
          data['status'] != 'active') {
        continue;
      }

      if (buildingId != null && !activeBuildings.contains(buildingId)) {
        continue;
      }

      final occupied = daily.any((lecture) {
        return normalize(lecture.room) == name &&
            overlaps(
              currentMinute,
              currentMinute + 1,
              lecture.start,
              lecture.end,
            );
      });

      final reserved = bookings.any((booking) {
        return (booking.roomId == room.id || normalize(booking.room) == name) &&
            overlaps(
              currentMinute,
              currentMinute + 1,
              booking.start,
              booking.end,
            );
      });

      if (!occupied && !reserved) {
        free++;
      }
    }

    return free;
  }

  // ==========================================
  // ADMIN CAMPUS STATISTICS
  // ==========================================

  Widget adminCampus(_DashboardSchedule schedule) {
    return StreamBuilder<QuerySnapshot<DataMap>>(
      stream: roomsStream,

      builder: (context, roomsSnapshot) {
        if (roomsSnapshot.hasError) {
          return information('Unable to load classrooms.');
        }

        if (!roomsSnapshot.hasData) {
          return information('Loading classrooms...');
        }

        final rooms = roomsSnapshot.data!;

        return StreamBuilder<QuerySnapshot<DataMap>>(
          stream: buildingsStream,

          builder: (context, buildingsSnapshot) {
            if (buildingsSnapshot.hasError) {
              return information('Unable to load buildings.');
            }

            if (!buildingsSnapshot.hasData) {
              return information('Loading buildings...');
            }

            final buildings = buildingsSnapshot.data!;

            return StreamBuilder<DocumentSnapshot<DataMap>>(
              key: ValueKey('admin_bookings_${dateKey(now)}'),

              stream: bookingStream,

              builder: (context, bookingSnapshot) {
                int? free;

                if (!bookingSnapshot.hasError && bookingSnapshot.hasData) {
                  free = countFreeRooms(
                    schedule: schedule,
                    rooms: rooms,
                    buildings: buildings,
                    ledger: bookingSnapshot.data!,
                  );
                }

                int countRoomStatus(String status) {
                  return rooms.docs
                      .where((room) => room.data()['status'] == status)
                      .length;
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!freshMetadata(rooms.metadata) ||
                        !freshMetadata(buildings.metadata))
                      information('Showing cached campus statistics.'),

                    stats([
                      statCard(
                        title: 'Total Buildings',
                        value: '${buildings.docs.length}',
                        icon: Icons.apartment,
                        color: UiPalette.of(context).primary,
                      ),

                      statCard(
                        title: 'Total Classrooms',
                        value: '${rooms.docs.length}',
                        icon: Icons.meeting_room,
                        color: UiPalette.of(context).primary,
                      ),

                      statCard(
                        title: 'Active Classrooms',
                        value: '${countRoomStatus('active')}',
                        icon: Icons.check_circle_outline,
                        color: UiPalette.of(context).secondary,
                      ),

                      statCard(
                        title: 'Free in Schedule Now',
                        value: free?.toString() ?? '—',
                        icon: Icons.event_available,
                        color: UiPalette.of(context).success,
                      ),

                      statCard(
                        title: 'Under Maintenance',
                        value: '${countRoomStatus('maintenance')}',
                        icon: Icons.build_outlined,
                        color: UiPalette.of(context).warning,
                      ),

                      statCard(
                        title: 'Unverified Classrooms',
                        value: '${countRoomStatus('unverified')}',
                        icon: Icons.warning_amber,
                        color: UiPalette.of(context).muted,
                      ),

                      statCard(
                        title: 'Active Semester',
                        value: schedule.version?.draft.semester ?? '—',
                        icon: Icons.calendar_month,
                        color: UiPalette.of(context).secondary,
                      ),
                    ]),

                    if (free == null)
                      information(
                        'Live classroom availability '
                        'cannot currently be verified.',
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Scheduled availability only. '
                          'Use the Classroom Finder to '
                          'check a complete reservation slot.',
                        ),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  // ==========================================
  // MAIN DASHBOARD OVERVIEW
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColor,

      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),

          child: ListView(
            padding: const EdgeInsets.all(16),

            children: [
              welcomeCard(),

              heading('Notifications'),

              stats([
                statCard(
                  title: 'Unread Notifications',
                  value: widget.unreadCount?.toString() ?? '—',
                  icon: Icons.notifications_active,
                  color: UiPalette.of(context).error,
                ),
              ]),

              if (isAdmin) ...[heading('User Management'), adminUsers()],

              heading(isAdmin ? 'Campus Overview' : 'My Academic Profile'),

              StreamBuilder<_DashboardSchedule>(
                stream: scheduleStream,

                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return information('Unable to load the active timetable.');
                  }

                  if (!snapshot.hasData) {
                    return information('Loading the active timetable...');
                  }

                  final schedule = snapshot.data!;

                  return isAdmin
                      ? adminCampus(schedule)
                      : personalDashboard(schedule);
                },
              ),

              heading('Reservation Overview'),

              reservationOverview(),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// DASHBOARD SUPPORT MODELS
// ==========================================

class _DashboardSchedule {
  final TimetableVersion? version;
  final bool fresh;

  const _DashboardSchedule({required this.version, required this.fresh});
}

class _NextLecture {
  final TimetableModel lecture;
  final DateTime date;

  const _NextLecture({required this.lecture, required this.date});
}

class _DashboardBooking {
  final String reservationId;
  final String roomId;
  final String room;
  final String teacher;
  final String section;
  final int start;
  final int end;

  const _DashboardBooking({
    required this.reservationId,
    required this.roomId,
    required this.room,
    required this.teacher,
    required this.section,
    required this.start,
    required this.end,
  });
}
