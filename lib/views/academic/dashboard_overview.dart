import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../ui/appearance_theme.dart';

import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

import '../../repositories/timetable_repository.dart';

import '../../screens/common/campus_services_screen.dart';
import '../../screens/common/weekly_timetable_screen.dart';
import '../../screens/common/my_reservations_screen.dart';
import '../../screens/admin/manage_reservations_screen.dart';

typedef DataMap = Map<String, dynamic>;
typedef Records = List<QueryDocumentSnapshot<DataMap>>;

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
  final db = FirebaseFirestore.instance;

  final timetable = TimetableRepository.instance;

  late final Stream<DocumentSnapshot<DataMap>> userStream;

  Stream<DocumentSnapshot<DataMap>>? profileStream;

  late final Stream<_ScheduleData> scheduleStream;

  late final Stream<QuerySnapshot<DataMap>> reservationStream;

  Stream<QuerySnapshot<DataMap>>? usersStream;
  Stream<QuerySnapshot<DataMap>>? roomsStream;
  Stream<QuerySnapshot<DataMap>>? buildingsStream;

  late Stream<DocumentSnapshot<DataMap>> bookingStream;

  late DateTime now;

  Timer? timer;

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

  bool get isFaculty => widget.role == 'faculty';

  String get roleName {
    if (isAdmin) return 'Administrator';
    if (isFaculty) return 'Faculty';
    return 'Student';
  }

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    now = campusNow();

    userStream = db.collection('users').doc(widget.uid).snapshots();

    scheduleStream = watchSchedule();

    Query<DataMap> query = db.collection('reservations');

    if (!isAdmin) {
      query = query.where('requestedBy', isEqualTo: widget.uid);

      profileStream = db
          .collection('academic_profiles')
          .doc(widget.uid)
          .snapshots();
    } else {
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

    reservationStream = query.snapshots(includeMetadataChanges: true);

    initializeBookingStream();

    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;

      final updated = campusNow();

      final changed = dateKey(updated) != dateKey(now);

      setState(() {
        now = updated;

        if (changed) {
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
  // CAMPUS TIME
  // ==========================================

  DateTime campusNow() {
    return DateTime.now().toUtc().add(const Duration(hours: 5));
  }

  String dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');

    final day = date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  String get today => weekdays[now.weekday - 1];

  int get currentMinute => now.hour * 60 + now.minute;

  String normalize(dynamic value) {
    return (value ?? '').toString().trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
  }

  String formatTime(int minutes) {
    final hour = (minutes ~/ 60) % 24;

    final minute = (minutes % 60).toString().padLeft(2, '0');

    final period = hour >= 12 ? 'PM' : 'AM';

    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:$minute $period';
  }

  String timestampLabel(Timestamp value) {
    final local = value.toDate().toUtc().add(const Duration(hours: 5));

    return '${dateKey(local)} • '
        '${formatTime(local.hour * 60 + local.minute)} PKT';
  }

  bool sameDay(String first, String second) {
    final day = normalize(second);

    return normalize(first) == day || normalize(first) == day.substring(0, 3);
  }

  bool isCurrent(int start, int end) {
    return currentMinute >= start && currentMinute < end;
  }

  bool fresh(SnapshotMetadata metadata) {
    return !metadata.isFromCache && !metadata.hasPendingWrites;
  }

  // ==========================================
  // ACTIVE TIMETABLE
  // ==========================================

  Stream<_ScheduleData> watchSchedule() {
    return timetable.activeConfig
        .snapshots(includeMetadataChanges: true)
        .asyncMap((pointer) async {
          if (!pointer.exists) {
            return _ScheduleData(
              version: await timetable.loadLegacyTimetable(),
              verified: false,
            );
          }

          final id = pointer.data()?['versionId'];

          if (id is! String || id.isEmpty) {
            throw StateError('Invalid active timetable configuration.');
          }

          final snapshot = await timetable.versions.doc(id).get();

          if (!snapshot.exists) {
            throw StateError('Active timetable version not found.');
          }

          final version = TimetableVersion.fromFirestore(snapshot);

          version.draft.validate();

          return _ScheduleData(
            version: version,
            verified: fresh(pointer.metadata) && fresh(snapshot.metadata),
          );
        });
  }

  // ==========================================
  // CONFIRMED BOOKING LEDGER
  // ==========================================

  void initializeBookingStream() {
    bookingStream = db
        .collection('reservation_day_locks')
        .doc(dateKey(now))
        .snapshots(includeMetadataChanges: true);
  }

  List<DataMap>? readBookings(DocumentSnapshot<DataMap> snapshot) {
    if (!fresh(snapshot.metadata)) return null;

    if (!snapshot.exists) return [];

    final data = snapshot.data();

    if (data == null ||
        data['date'] != dateKey(now) ||
        data['bookings'] is! List) {
      return null;
    }

    final bookings = <DataMap>[];
    final seen = <String>{};

    for (final item in data['bookings'] as List) {
      if (item is! Map) return null;

      final start = item['start'];
      final end = item['end'];
      final id = item['reservationId'];

      if (id is! String ||
          id.isEmpty ||
          !seen.add(id) ||
          start is! int ||
          end is! int ||
          start < 0 ||
          end > 1440 ||
          start >= end ||
          item['roomId'] is! String ||
          item['roomNumber'] is! String ||
          item['teacher'] is! String ||
          item['section'] is! String) {
        return null;
      }

      bookings.add(Map<String, dynamic>.from(item));
    }

    bookings.sort((a, b) => (a['start'] as int).compareTo(b['start'] as int));

    return bookings;
  }

  // ==========================================
  // NAVIGATION
  // ==========================================

  void openScreen(Widget screen) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void openReservations() {
    openScreen(
      isAdmin ? const ManageReservationsScreen() : const MyReservationsScreen(),
    );
  }

  // ==========================================
  // REUSABLE THEME-AWARE COMPONENTS
  // ==========================================

  Widget panel(BuildContext context, Widget child) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: AppearanceTheme.panel(context),

      child: child,
    );
  }

  Widget heading(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 25, bottom: 14),

      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );
  }

  Widget message(BuildContext context, String text) {
    return panel(
      context,

      Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }

  Widget statCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    double width,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SizedBox(
      width: width,

      child: panel(
        context,

        Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            CircleAvatar(
              backgroundColor: scheme.primaryContainer,

              child: Icon(icon, color: scheme.onPrimaryContainer),
            ),

            const SizedBox(height: 14),

            Text(value, style: theme.textTheme.headlineMedium),

            const SizedBox(height: 7),

            Text(title, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget stats(List<(String, String, IconData)> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 1000
            ? 4
            : width >= 620
            ? 3
            : width >= 320
            ? 2
            : 1;

        const gap = 12.0;

        final cardWidth = (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,

          children: [
            for (final item in items)
              statCard(context, item.$1, item.$2, item.$3, cardWidth),
          ],
        );
      },
    );
  }

  // ==========================================
  // WELCOME BANNER
  // ==========================================

  Widget welcomeBanner(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return StreamBuilder<DocumentSnapshot<DataMap>>(
      stream: userStream,

      builder: (context, snapshot) {
        final rawName = snapshot.data?.data()?['fullName'];

        final name = rawName is String && rawName.trim().isNotEmpty
            ? rawName.trim()
            : roleName;

        return Container(
          width: double.infinity,

          padding: const EdgeInsets.all(26),

          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                scheme.primary,

                Color.lerp(
                  scheme.primary,

                  theme.brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black,

                  0.12,
                )!,
              ],
            ),

            borderRadius: BorderRadius.circular(24),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                '$today • ${dateKey(now)}',

                style: TextStyle(color: scheme.onPrimary),
              ),

              const SizedBox(height: 15),

              Text(
                'Welcome back, $name!',

                style: theme.textTheme.headlineLarge?.copyWith(
                  color: scheme.onPrimary,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                isAdmin
                    ? 'Manage your campus resources '
                          'and academic activities.'
                    : isFaculty
                    ? 'Manage your teaching schedule '
                          'and academic activities.'
                    : 'Stay updated with your lectures, '
                          'bookings and campus activities.',

                style: TextStyle(color: scheme.onPrimary, height: 1.5),
              ),

              const SizedBox(height: 20),

              Wrap(
                spacing: 12,
                runSpacing: 10,

                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.onPrimary,

                      side: BorderSide(color: scheme.onPrimary),
                    ),

                    onPressed: widget.onOpenDashboard,

                    icon: const Icon(Icons.dashboard_outlined),

                    label: const Text('Dashboard'),
                  ),

                  if (!isAdmin)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onPrimary,

                        side: BorderSide(color: scheme.onPrimary),
                      ),

                      onPressed: widget.onOpenProfile,

                      icon: const Icon(Icons.person_outline),

                      label: const Text('Academic Profile'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // PERSONAL LECTURE FILTER
  // ==========================================

  List<TimetableModel> dailyLectures(
    List<TimetableModel> lectures,
    String day,
  ) {
    return lectures.where((lecture) => sameDay(lecture.day, day)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  List<TimetableModel>? personalLectures(
    TimetableVersion? version,
    DataMap? profile,
  ) {
    if (version == null || profile == null || profile['role'] != widget.role) {
      return null;
    }

    final identifier = normalize(
      isFaculty ? profile['teacher'] : profile['section'],
    );

    if (identifier.isEmpty) return null;

    final lectures = version.draft.lectures.where((lecture) {
      final value = isFaculty ? lecture.teacher : lecture.section;

      return normalize(value) == identifier;
    }).toList();

    return lectures.isEmpty ? null : lectures;
  }

  // ==========================================
  // NEXT REGULAR LECTURE
  // ==========================================

  (TimetableModel, DateTime)? nextLecture(List<TimetableModel> lectures) {
    final baseDate = DateTime.utc(now.year, now.month, now.day);

    for (int offset = 0; offset <= 7; offset++) {
      final date = baseDate.add(Duration(days: offset));

      final day = weekdays[date.weekday - 1];

      for (final lecture in dailyLectures(lectures, day)) {
        final start = date.add(Duration(minutes: lecture.start));

        if (start.isAfter(now)) {
          return (lecture, date);
        }
      }
    }

    return null;
  }

  // ==========================================
  // LECTURE CARD
  // ==========================================

  Widget lectureCard(
    BuildContext context,
    TimetableModel lecture, {
    String? date,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),

        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,

          child: Icon(
            Icons.menu_book_outlined,
            color: scheme.onPrimaryContainer,
          ),
        ),

        title: Text(
          lecture.subject,

          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        subtitle: Text(
          '${date == null ? '' : '$date\n'}'
          '${formatTime(lecture.start)} – '
          '${formatTime(lecture.end)} PKT\n'
          'Room: ${lecture.room}\n'
          '${isFaculty ? 'Section: ${lecture.section}' : 'Teacher: ${lecture.teacher}'}',
        ),
      ),
    );
  }

  // ==========================================
  // TODAY'S CONFIRMED MAKEUP LECTURES
  // ==========================================

  Widget makeupLectures(DataMap profile) {
    return StreamBuilder<DocumentSnapshot<DataMap>>(
      key: ValueKey('makeup_${dateKey(now)}'),

      stream: bookingStream,

      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          return message(context, 'Confirmed makeup schedule unavailable.');
        }

        final bookings = readBookings(snapshot.data!);

        if (bookings == null) {
          return message(context, 'Makeup schedule could not be verified.');
        }

        final field = isFaculty ? 'teacher' : 'section';

        final matching = bookings
            .where(
              (booking) =>
                  normalize(booking[field]) == normalize(profile[field]),
            )
            .toList();

        if (matching.isEmpty) {
          return message(context, 'No confirmed makeup lectures today.');
        }

        return Column(
          children: [
            for (final booking in matching)
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.event_available,

                    color: Theme.of(context).colorScheme.primary,
                  ),

                  title: const Text('Confirmed Makeup Lecture'),

                  subtitle: Text(
                    'Room: ${booking['roomNumber']}\n'
                    'Teacher: ${booking['teacher']}\n'
                    'Section: ${booking['section']}\n'
                    '${formatTime(booking['start'] as int)} – '
                    '${formatTime(booking['end'] as int)} PKT',
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ==========================================
  // STUDENT AND FACULTY ACADEMIC OVERVIEW
  // ==========================================

  Widget personalOverview(_ScheduleData schedule) {
    return StreamBuilder<DocumentSnapshot<DataMap>>(
      stream: profileStream,

      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          return message(
            context,
            'Academic profile is loading or unavailable.',
          );
        }

        final profile = snapshot.data!.data();

        final lectures = personalLectures(schedule.version, profile);

        if (profile == null || profile['role'] != widget.role) {
          return panel(
            context,

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const Text(
                  'Complete your academic profile '
                  'to view your personalized timetable.',
                ),

                const SizedBox(height: 15),

                FilledButton(
                  onPressed: widget.onOpenProfile,

                  child: const Text('Setup Profile'),
                ),
              ],
            ),
          );
        }

        final daily = lectures == null
            ? <TimetableModel>[]
            : dailyLectures(lectures, today);

        final weeklyMinutes = lectures?.fold<int>(
          0,
          (total, lecture) => total + lecture.end - lecture.start,
        );

        final sections = lectures
            ?.map((lecture) => lecture.section)
            .toSet()
            .length;

        final next = lectures == null ? null : nextLecture(lectures);

        final identifier = normalize(
          isFaculty ? profile['teacher'] : profile['section'],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            panel(
              context,

              Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    'Academic Profile',

                    style: Theme.of(context).textTheme.titleMedium,
                  ),

                  const SizedBox(height: 10),

                  Text('${profile['department'] ?? ''}'),

                  Text(
                    isFaculty
                        ? '${profile['teacher'] ?? ''}\n'
                              '${profile['designation'] ?? ''}'
                        : '${profile['registrationNumber'] ?? ''}\n'
                              '${profile['section'] ?? ''}\n'
                              'Semester ${profile['semester'] ?? '—'}',
                  ),

                  TextButton.icon(
                    onPressed: widget.onOpenProfile,

                    icon: const Icon(Icons.edit_outlined),

                    label: const Text('Edit Profile'),
                  ),
                ],
              ),
            ),

            if (!schedule.verified) ...[
              const SizedBox(height: 12),

              message(
                context,
                'Showing cached or legacy timetable data. '
                'The latest publication is not verified.',
              ),
            ],

            heading(context, 'Academic Statistics'),

            stats([
              (
                "Today's Lectures",
                lectures == null ? '—' : daily.length.toString(),
                Icons.today_outlined,
              ),

              (
                'Weekly Lectures',
                lectures?.length.toString() ?? '—',
                Icons.calendar_month_outlined,
              ),

              (
                isFaculty ? 'Teaching Hours / Week' : 'Lecture Hours / Week',

                weeklyMinutes == null
                    ? '—'
                    : (weeklyMinutes / 60).toStringAsFixed(1),

                Icons.schedule,
              ),

              (
                'Active Semester',
                schedule.version?.draft.semester ?? '—',
                Icons.school_outlined,
              ),

              if (isFaculty)
                (
                  'Assigned Sections',
                  sections?.toString() ?? '—',
                  Icons.groups_outlined,
                ),
            ]),

            heading(context, 'Next Regular Lecture'),

            if (next == null)
              message(
                context,

                lectures == null
                    ? 'Personal timetable unavailable. '
                          'Check your academic profile.'
                    : 'No upcoming regular lecture found.',
              )
            else
              lectureCard(context, next.$1, date: dateKey(next.$2)),

            heading(context, "Today's Schedule"),

            if (lectures == null)
              message(
                context,
                'Your saved teacher or section was '
                'not found in the available timetable.',
              )
            else if (daily.isEmpty)
              message(context, 'No regular lectures scheduled today.')
            else
              for (final lecture in daily) lectureCard(context, lecture),

            TextButton.icon(
              onPressed: () =>
                  openScreen(WeeklyTimetableScreen(role: widget.role)),

              icon: const Icon(Icons.calendar_month_outlined),

              label: const Text('View Weekly Timetable'),
            ),

            heading(context, "Today's Confirmed Makeup Lectures"),

            if (identifier.isEmpty)
              message(context, 'Complete your academic profile first.')
            else
              makeupLectures(profile),

            const SizedBox(height: 15),

            FilledButton.icon(
              onPressed: () =>
                  openScreen(CampusServicesScreen(role: widget.role)),

              icon: const Icon(Icons.apartment_outlined),

              label: const Text('Explore Campus Services'),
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
        if (snapshot.hasError || !snapshot.hasData) {
          return message(context, 'User statistics unavailable.');
        }

        final records = snapshot.data!.docs;

        String count(String role) {
          return records
              .where((record) => record.data()['role'] == role)
              .length
              .toString();
        }

        return Column(
          children: [
            if (!fresh(snapshot.data!.metadata))
              message(context, 'Showing cached user statistics.'),

            stats([
              ('Registered Students', count('student'), Icons.school_outlined),

              ('Approved Faculty', count('faculty'), Icons.person_outline),

              (
                'Pending Faculty',
                count('faculty_pending'),
                Icons.person_add_outlined,
              ),

              (
                'Administrators',
                count('admin'),
                Icons.admin_panel_settings_outlined,
              ),
            ]),
          ],
        );
      },
    );
  }

  // ==========================================
  // VERIFIED ROOM AVAILABILITY
  // ==========================================

  int? countFreeRooms({
    required _ScheduleData schedule,
    required QuerySnapshot<DataMap> rooms,
    required QuerySnapshot<DataMap> buildings,
    required DocumentSnapshot<DataMap> ledger,
  }) {
    final version = schedule.version;

    if (version == null ||
        !schedule.verified ||
        !fresh(rooms.metadata) ||
        !fresh(buildings.metadata)) {
      return null;
    }

    final bookings = readBookings(ledger);

    if (bookings == null) return null;

    final daily = dailyLectures(version.draft.lectures, today);

    if (daily.isEmpty) return null;

    final knownRooms = version.draft.rooms.keys.map(normalize).toSet();

    final activeBuildings = buildings.docs
        .where((building) => building.data()['isActive'] == true)
        .map((building) => building.id)
        .toSet();

    final nameCounts = <String, int>{};

    for (final room in rooms.docs) {
      final name = normalize(room.data()['roomNumber']);

      nameCounts[name] = (nameCounts[name] ?? 0) + 1;
    }

    int total = 0;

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

      final occupied = daily.any(
        (lecture) =>
            normalize(lecture.room) == name &&
            isCurrent(lecture.start, lecture.end),
      );

      final reserved = bookings.any(
        (booking) =>
            (booking['roomId'] == room.id ||
                normalize(booking['roomNumber']) == name) &&
            isCurrent(booking['start'] as int, booking['end'] as int),
      );

      if (!occupied && !reserved) {
        total++;
      }
    }

    return total;
  }

  // ==========================================
  // ADMIN CAMPUS STATISTICS
  // ==========================================

  Widget adminCampus(_ScheduleData schedule) {
    return StreamBuilder<QuerySnapshot<DataMap>>(
      stream: roomsStream,

      builder: (context, roomSnapshot) {
        if (roomSnapshot.hasError || !roomSnapshot.hasData) {
          return message(context, 'Classroom statistics unavailable.');
        }

        return StreamBuilder<QuerySnapshot<DataMap>>(
          stream: buildingsStream,

          builder: (context, buildingSnapshot) {
            if (buildingSnapshot.hasError || !buildingSnapshot.hasData) {
              return message(context, 'Building statistics unavailable.');
            }

            final rooms = roomSnapshot.data!;
            final buildings = buildingSnapshot.data!;

            String countStatus(String status) {
              return rooms.docs
                  .where((room) => room.data()['status'] == status)
                  .length
                  .toString();
            }

            return StreamBuilder<DocumentSnapshot<DataMap>>(
              key: ValueKey('admin_${dateKey(now)}'),

              stream: bookingStream,

              builder: (context, bookingSnapshot) {
                int? available;

                if (bookingSnapshot.hasData && !bookingSnapshot.hasError) {
                  available = countFreeRooms(
                    schedule: schedule,
                    rooms: rooms,
                    buildings: buildings,
                    ledger: bookingSnapshot.data!,
                  );
                }

                return Column(
                  children: [
                    if (!fresh(rooms.metadata) || !fresh(buildings.metadata))
                      message(context, 'Showing cached campus records.'),

                    stats([
                      (
                        'Total Buildings',
                        buildings.docs.length.toString(),
                        Icons.apartment_outlined,
                      ),

                      (
                        'Total Classrooms',
                        rooms.docs.length.toString(),
                        Icons.meeting_room_outlined,
                      ),

                      (
                        'Active Classrooms',
                        countStatus('active'),
                        Icons.check_circle_outline,
                      ),

                      (
                        'Free in Schedule Now',
                        available?.toString() ?? '—',
                        Icons.event_available,
                      ),

                      (
                        'Under Maintenance',
                        countStatus('maintenance'),
                        Icons.build_outlined,
                      ),

                      (
                        'Unverified Classrooms',
                        countStatus('unverified'),
                        Icons.warning_amber_outlined,
                      ),

                      (
                        'Active Semester',
                        schedule.version?.draft.semester ?? '—',
                        Icons.calendar_month_outlined,
                      ),
                    ]),

                    const SizedBox(height: 12),

                    message(
                      context,

                      available == null
                          ? 'Live room availability cannot '
                                'currently be verified.'
                          : 'Availability is based on the '
                                'timetable and confirmed bookings, '
                                'not physical room occupancy.',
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
  // UPCOMING RESERVATIONS
  // ==========================================

  Records upcomingReservations(Records records) {
    return records.where((record) {
      final data = record.data();

      final start = data['startAt'];

      return data['status'] == 'approved' &&
          start is Timestamp &&
          start.toDate().isAfter(DateTime.now());
    }).toList()..sort(
      (a, b) => (a.data()['startAt'] as Timestamp).toDate().compareTo(
        (b.data()['startAt'] as Timestamp).toDate(),
      ),
    );
  }

  Widget reservationOverview() {
    return StreamBuilder<QuerySnapshot<DataMap>>(
      stream: reservationStream,

      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          return message(context, 'Reservation statistics unavailable.');
        }

        final records = snapshot.data!.docs;

        final upcoming = upcomingReservations(records);

        String count(String status) {
          return records
              .where((record) => record.data()['status'] == status)
              .length
              .toString();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            if (!fresh(snapshot.data!.metadata))
              message(context, 'Showing cached reservation records.'),

            stats([
              ('Pending Reservations', count('pending'), Icons.hourglass_top),

              (
                'Approved Reservations',
                count('approved'),
                Icons.check_circle_outline,
              ),

              (
                'Upcoming Bookings',
                upcoming.length.toString(),
                Icons.event_available,
              ),

              ('Cancelled Reservations', count('cancelled'), Icons.event_busy),
            ]),

            heading(
              context,
              isAdmin
                  ? 'Upcoming Campus Reservations'
                  : 'My Upcoming Reservations',
            ),

            if (upcoming.isEmpty)
              message(context, 'No upcoming approved reservations.'),

            for (final record in upcoming.take(3))
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.event_available,

                    color: Theme.of(context).colorScheme.primary,
                  ),

                  title: Text(
                    record.data()['subject']?.toString() ?? 'Makeup Lecture',
                  ),

                  subtitle: Text(
                    'Room: ${record.data()['roomNumber']}\n'
                    '${timestampLabel(record.data()['startAt'] as Timestamp)}',
                  ),
                ),
              ),

            const SizedBox(height: 12),

            FilledButton.icon(
              onPressed: openReservations,

              icon: const Icon(Icons.arrow_forward),

              label: Text(isAdmin ? 'Manage Reservations' : 'My Reservations'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // COMPLETE THEME-AWARE WORKSPACE
  // ==========================================

  Widget buildOverview(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: theme.scaffoldBackgroundColor,

      child: SizedBox.expand(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1400),

            child: ListView(
              padding: const EdgeInsets.all(20),

              children: [
                welcomeBanner(context),

                heading(context, 'Notifications'),

                stats([
                  (
                    'Unread Notifications',
                    widget.unreadCount?.toString() ?? '—',
                    Icons.notifications_outlined,
                  ),
                ]),

                if (isAdmin) ...[
                  heading(context, 'User Management'),

                  adminUsers(),
                ],

                heading(
                  context,

                  isAdmin ? 'Campus Overview' : 'Personal Academic Overview',
                ),

                StreamBuilder<_ScheduleData>(
                  stream: scheduleStream,

                  builder: (context, snapshot) {
                    if (snapshot.hasError || !snapshot.hasData) {
                      return message(
                        context,
                        'Active timetable unavailable '
                        'or still loading.',
                      );
                    }

                    return isAdmin
                        ? adminCampus(snapshot.data!)
                        : personalOverview(snapshot.data!);
                  },
                ),

                heading(context, 'Reservation Overview'),

                reservationOverview(),

                const SizedBox(height: 30),

                Center(
                  child: Text(
                    'RoomRadar Pro • $roleName Portal',

                    textAlign: TextAlign.center,

                    style: theme.textTheme.bodySmall,
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // REACTIVE APPEARANCE
  // ==========================================

  @override
  Widget build(BuildContext context) => buildOverview(context);
}

// ==========================================
// TIMETABLE STATE
// ==========================================

class _ScheduleData {
  final TimetableVersion? version;
  final bool verified;

  const _ScheduleData({required this.version, required this.verified});
}
