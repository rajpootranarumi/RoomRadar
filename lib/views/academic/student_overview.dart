import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/appearance_theme.dart';
import '../../ui/ui_palette.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/academic_profile_model.dart';
import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

import '../../repositories/academic_profile_repository.dart';
import '../../repositories/timetable_repository.dart';

import '../../screens/common/campus_services_screen.dart';
import '../../screens/common/my_reservations_screen.dart';

typedef DataMap = Map<String, dynamic>;

class StudentOverview extends StatefulWidget {
  final String uid;
  final int? unreadCount;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenDashboard;

  const StudentOverview({
    super.key,
    required this.uid,
    required this.unreadCount,
    required this.onOpenProfile,
    required this.onOpenDashboard,
  });

  @override
  State<StudentOverview> createState() => _StudentOverviewState();
}

class _StudentOverviewState extends State<StudentOverview> {
  final db = FirebaseFirestore.instance;

  late final Stream<DocumentSnapshot<DataMap>> userStream;
  late final Stream<AcademicProfileModel?> profileStream;
  late final Stream<TimetableVersion?> timetableStream;
  late final Stream<QuerySnapshot<DataMap>> reservationStream;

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

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    now = campusNow();

    userStream = db.collection('users').doc(widget.uid).snapshots();

    profileStream = AcademicProfileRepository.instance.watchProfile(widget.uid);

    timetableStream = TimetableRepository.instance.watchActiveTimetable();

    reservationStream = db
        .collection('reservations')
        .where('requestedBy', isEqualTo: widget.uid)
        .snapshots(includeMetadataChanges: true);

    initializeBookings();

    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;

      final updated = campusNow();

      final dateChanged = dateKey(updated) != dateKey(now);

      setState(() {
        now = updated;

        if (dateChanged) {
          initializeBookings();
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
  // DATE AND TIME HELPERS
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

  String timestampLabel(Timestamp timestamp) {
    final local = timestamp.toDate().toUtc().add(const Duration(hours: 5));

    return '${dateKey(local)} • '
        '${formatTime(local.hour * 60 + local.minute)} PKT';
  }

  void initializeBookings() {
    bookingStream = db
        .collection('reservation_day_locks')
        .doc(dateKey(now))
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // NAVIGATION
  // ==========================================

  void openPage(Widget page) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }

  // ==========================================
  // REUSABLE UI COMPONENTS
  // ==========================================

  Widget panel(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppearanceTheme.panel(context),
      child: child,
    );
  }

  Widget heading(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: UiPalette.of(context).text,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: TextStyle(
                color: UiPalette.of(context).muted,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget message(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text, style: TextStyle(color: UiPalette.of(context).muted)),
    );
  }

  Widget detail(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: UiPalette.of(context).muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  // ==========================================
  // WELCOME BANNER
  // ==========================================

  Widget welcomeBanner(AcademicProfileModel? profile) {
    return StreamBuilder<DocumentSnapshot<DataMap>>(
      stream: userStream,
      builder: (context, snapshot) {
        final name =
            snapshot.data?.data()?['fullName']?.toString().trim() ?? '';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),

          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                UiPalette.of(context).gradientEnd,
                UiPalette.of(context).primary,
                UiPalette.of(context).gradientEnd,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
          ),

          child: LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$today • ${dateKey(now)}',
                          style: TextStyle(
                            color: UiPalette.of(context).onPrimary
                                .withValues(alpha: 0.88),
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'Welcome back, '
                          '${name.isEmpty ? 'Student' : name}',
                          style: TextStyle(
                            color: UiPalette.of(context).onPrimary,
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 10),

                        Text(
                          profile == null
                              ? 'Complete your academic profile.'
                              : '${profile.department} • '
                                    'Semester ${profile.semester}\n'
                                    '${profile.section} • '
                                    '${profile.registrationNumber}',
                          style: TextStyle(
                            color: UiPalette.of(context).onPrimary
                                .withValues(alpha: 0.88),
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 18),

                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: UiPalette.of(context).onPrimary,
                            side: BorderSide(
                              color: UiPalette.of(context).onPrimary
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          onPressed: widget.onOpenProfile,
                          icon: const Icon(Icons.person_outline),
                          label: const Text('Academic Profile'),
                        ),
                      ],
                    ),
                  ),

                  if (constraints.maxWidth >= 600)
                    Padding(
                      padding: EdgeInsets.only(left: 20),
                      child: Icon(
                        Icons.school_outlined,
                        size: 100,
                        color: UiPalette.of(context).onPrimary
                            .withValues(alpha: 0.88),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  // ==========================================
  // STATISTICS CARDS
  // ==========================================

  Widget statCard(
    String title,
    String value,
    IconData icon,
    Color color,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: Container(
        constraints: const BoxConstraints(minHeight: 145),

        padding: const EdgeInsets.all(16),

        decoration: AppearanceTheme.panel(context),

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
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 5),

            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                color: UiPalette.of(context).muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PERSONAL TIMETABLE
  // ==========================================

  List<TimetableModel>? personalLectures(
    AcademicProfileModel? profile,
    TimetableVersion? version,
  ) {
    if (profile == null ||
        version == null ||
        profile.role != 'student' ||
        profile.section.trim().isEmpty) {
      return null;
    }

    final lectures = version.draft.lectures
        .where(
          (lecture) => normalize(lecture.section) == normalize(profile.section),
        )
        .toList();

    return lectures.isEmpty ? null : lectures;
  }

  List<TimetableModel> lecturesForDay(
    List<TimetableModel> lectures,
    String day,
  ) {
    final normalizedDay = normalize(day);

    return lectures.where((lecture) {
      final lectureDay = normalize(lecture.day);

      return lectureDay == normalizedDay ||
          lectureDay == normalizedDay.substring(0, 3);
    }).toList()..sort((a, b) => a.start.compareTo(b.start));
  }

  // ==========================================
  // NEXT REGULAR LECTURE
  // ==========================================

  Widget nextLecturePanel(List<TimetableModel>? lectures) {
    TimetableModel? next;
    DateTime? nextDate;

    if (lectures != null) {
      final baseDate = DateTime.utc(now.year, now.month, now.day);

      for (int offset = 0; offset <= 7; offset++) {
        final date = baseDate.add(Duration(days: offset));

        final daily = lecturesForDay(lectures, weekdays[date.weekday - 1]);

        for (final lecture in daily) {
          final start = date.add(Duration(minutes: lecture.start));

          if (start.isAfter(now)) {
            next = lecture;
            nextDate = date;
            break;
          }
        }

        if (next != null) break;
      }
    }

    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading('Next Regular Lecture', subtitle: 'Your upcoming class'),

          if (next == null || nextDate == null)
            message(
              lectures == null
                  ? 'Personal timetable unavailable.'
                  : 'No upcoming lecture found.',
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: UiPalette.of(context).tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    next.subject,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: UiPalette.of(context).primary,
                    ),
                  ),

                  const SizedBox(height: 15),

                  detail(
                    Icons.calendar_today_outlined,
                    '${weekdays[nextDate.weekday - 1]}, '
                    '${dateKey(nextDate)}',
                  ),

                  detail(Icons.person_outline, next.teacher),

                  detail(Icons.meeting_room_outlined, 'Room: ${next.room}'),

                  detail(
                    Icons.schedule,
                    '${formatTime(next.start)} – '
                    '${formatTime(next.end)} PKT',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // TODAY'S REGULAR SCHEDULE
  // ==========================================

  Widget todaySchedule(List<TimetableModel>? lectures) {
    final daily = lectures == null
        ? <TimetableModel>[]
        : lecturesForDay(lectures, today);

    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading("Today's Schedule", subtitle: '$today • Regular lectures'),

          if (lectures == null)
            message('Complete or update your academic profile.')
          else if (daily.isEmpty)
            message('No regular lectures scheduled today.'),

          for (final lecture in daily)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lecture.subject,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),

                    const SizedBox(height: 10),

                    detail(
                      Icons.schedule,
                      '${formatTime(lecture.start)} – '
                      '${formatTime(lecture.end)} PKT',
                    ),

                    detail(Icons.person_outline, lecture.teacher),

                    detail(
                      Icons.meeting_room_outlined,
                      'Room: ${lecture.room}',
                    ),

                    Text(
                      currentMinute >= lecture.end
                          ? 'Ended'
                          : currentMinute >= lecture.start
                          ? 'Scheduled now'
                          : 'Upcoming',

                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: currentMinute >= lecture.end
                            ? UiPalette.of(context).muted
                            : UiPalette.of(context).primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          TextButton(
            onPressed: widget.onOpenProfile,
            child: const Text('View Weekly Timetable'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // QUICK ACTIONS
  // ==========================================

  Widget actionTile(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: UiPalette.of(context).primary),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Widget quickActions() {
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading('Quick Actions'),

          actionTile(
            'Campus Services',
            'Classroom finder, timetable and booking',
            Icons.apartment_outlined,
            () => openPage(CampusServicesScreen(role: 'student')),
          ),

          actionTile(
            'My Reservations',
            'Manage and cancel requests',
            Icons.event_available,
            () => openPage(const MyReservationsScreen()),
          ),

          actionTile(
            'My Weekly Timetable',
            'Personalized academic schedule',
            Icons.calendar_month_outlined,
            widget.onOpenProfile,
          ),

          actionTile(
            'Student Dashboard',
            'Account options and logout',
            Icons.dashboard_outlined,
            widget.onOpenDashboard,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CONFIRMED MAKEUP LECTURES
  // ==========================================

  Widget makeupLectures(AcademicProfileModel? profile) {
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            "Today's Makeup Lectures",
            subtitle: 'Confirmed bookings for your section',
          ),

          if (profile == null || profile.section.trim().isEmpty)
            message('Select your academic section first.')
          else
            StreamBuilder<DocumentSnapshot<DataMap>>(
              key: ValueKey(dateKey(now)),
              stream: bookingStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return message('Unable to load makeup lectures.');
                }

                if (!snapshot.hasData) {
                  return message('Loading makeup lectures...');
                }

                final document = snapshot.data!;

                if (document.metadata.isFromCache ||
                    document.metadata.hasPendingWrites) {
                  return message('Confirmed booking data is unavailable.');
                }

                if (!document.exists) {
                  return message('No confirmed makeup lectures today.');
                }

                final data = document.data();

                if (data == null ||
                    data['date'] != dateKey(now) ||
                    data['bookings'] is! List) {
                  return message('Invalid booking information.');
                }

                final bookings = <DataMap>[];

                for (final item in data['bookings'] as List) {
                  if (item is! Map) {
                    return message('Invalid booking record.');
                  }

                  final start = item['start'];
                  final end = item['end'];

                  if (start is! int ||
                      end is! int ||
                      start < 0 ||
                      start >= end ||
                      end > 1440 ||
                      item['section'] is! String ||
                      item['teacher'] is! String ||
                      item['roomNumber'] is! String) {
                    return message('Invalid booking record.');
                  }

                  if (normalize(item['section']) ==
                      normalize(profile.section)) {
                    bookings.add(Map<String, dynamic>.from(item));
                  }
                }

                bookings.sort(
                  (a, b) => (a['start'] as int).compareTo(b['start'] as int),
                );

                if (bookings.isEmpty) {
                  return message(
                    'No confirmed makeup lectures for your section.',
                  );
                }

                return Column(
                  children: [
                    for (final booking in bookings)
                      Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.event_available,
                            color: UiPalette.of(context).success,
                          ),

                          title: const Text('Confirmed Makeup Lecture'),

                          subtitle: Text(
                            'Room: ${booking['roomNumber']}\n'
                            'Teacher: ${booking['teacher']}\n'
                            '${formatTime(booking['start'] as int)} – '
                            '${formatTime(booking['end'] as int)} PKT',
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  // ==========================================
  // UPCOMING RESERVATIONS
  // ==========================================

  List<QueryDocumentSnapshot<DataMap>> upcomingReservations(
    List<QueryDocumentSnapshot<DataMap>> records,
  ) {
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

  Widget reservationsPanel(List<QueryDocumentSnapshot<DataMap>>? records) {
    final upcoming = records == null ? null : upcomingReservations(records);

    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading('Upcoming Reservations'),

          if (upcoming == null)
            message('Reservation information unavailable.')
          else if (upcoming.isEmpty)
            message('No upcoming approved reservations.')
          else
            for (final record in upcoming.take(3))
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.event_available,
                    color: UiPalette.of(context).success,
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

          TextButton(
            onPressed: () => openPage(const MyReservationsScreen()),
            child: const Text('View All Reservations'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RESPONSIVE LAYOUT
  // ==========================================

  Widget responsivePair(Widget left, Widget right) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 850) {
          return Column(children: [left, const SizedBox(height: 18), right]);
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: left),
            const SizedBox(width: 18),
            Expanded(flex: 2, child: right),
          ],
        );
      },
    );
  }

  Widget statistics(
    List<TimetableModel>? lectures,
    List<QueryDocumentSnapshot<DataMap>>? records,
  ) {
    final weeklyMinutes = lectures?.fold<int>(
      0,
      (total, lecture) => total + lecture.end - lecture.start,
    );

    String countStatus(String status) {
      return records
              ?.where((record) => record.data()['status'] == status)
              .length
              .toString() ??
          '—';
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 1000
            ? 4
            : width >= 310
            ? 2
            : 1;

        const gap = 12.0;

        final cardWidth = (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            statCard(
              "Today's Lectures",
              lectures == null
                  ? '—'
                  : '${lecturesForDay(lectures, today).length}',
              Icons.today_outlined,
              UiPalette.of(context).primary,
              cardWidth,
            ),

            statCard(
              'Weekly Lecture Hours',
              weeklyMinutes == null
                  ? '—'
                  : (weeklyMinutes / 60).toStringAsFixed(1),
              Icons.schedule,
              UiPalette.of(context).secondary,
              cardWidth,
            ),

            statCard(
              'Pending Reservations',
              countStatus('pending'),
              Icons.hourglass_top,
              UiPalette.of(context).warning,
              cardWidth,
            ),

            statCard(
              'Unread Notifications',
              widget.unreadCount?.toString() ?? '—',
              Icons.notifications_outlined,
              UiPalette.of(context).error,
              cardWidth,
            ),

            statCard(
              'Weekly Lectures',
              lectures?.length.toString() ?? '—',
              Icons.calendar_month_outlined,
              UiPalette.of(context).primary,
              cardWidth,
            ),

            statCard(
              'Approved Reservations',
              countStatus('approved'),
              Icons.check_circle_outline,
              UiPalette.of(context).success,
              cardWidth,
            ),

            statCard(
              'Upcoming Bookings',
              records == null ? '—' : '${upcomingReservations(records).length}',
              Icons.event_available,
              UiPalette.of(context).primary,
              cardWidth,
            ),

            statCard(
              'Cancelled Reservations',
              countStatus('cancelled'),
              Icons.event_busy,
              UiPalette.of(context).muted,
              cardWidth,
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // MAIN STUDENT DASHBOARD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: UiPalette.of(context).background,

      child: StreamBuilder<AcademicProfileModel?>(
        stream: profileStream,

        builder: (context, profileSnapshot) {
          final rawProfile = profileSnapshot.hasError
              ? null
              : profileSnapshot.data;

          final profile = rawProfile?.role == 'student' ? rawProfile : null;

          return StreamBuilder<TimetableVersion?>(
            stream: timetableStream,

            builder: (context, timetableSnapshot) {
              final version = timetableSnapshot.hasError
                  ? null
                  : timetableSnapshot.data;

              final lectures = personalLectures(profile, version);

              return StreamBuilder<QuerySnapshot<DataMap>>(
                stream: reservationStream,

                builder: (context, reservationSnapshot) {
                  final data = reservationSnapshot.hasError
                      ? null
                      : reservationSnapshot.data;

                  final records = data?.docs;

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1400),

                      child: ListView(
                        padding: const EdgeInsets.all(16),

                        children: [
                          welcomeBanner(profile),

                          const SizedBox(height: 24),

                          if (profileSnapshot.hasError)
                            message('Academic profile is unavailable.'),

                          if (version == null)
                            message(
                              'Active timetable is unavailable '
                              'or still loading.',
                            )
                          else if (profile != null && lectures == null)
                            message(
                              'Your section was not found in '
                              'the current timetable.',
                            ),

                          heading(
                            'Academic Overview',
                            subtitle: version == null
                                ? 'Your academic summary'
                                : 'Active semester: '
                                      '${version.draft.semester}',
                          ),

                          if (data != null &&
                              (data.metadata.isFromCache ||
                                  data.metadata.hasPendingWrites))
                            message(
                              'Reservation statistics may '
                              'be outdated.',
                            ),

                          statistics(lectures, records),

                          const SizedBox(height: 24),

                          responsivePair(
                            nextLecturePanel(lectures),
                            quickActions(),
                          ),

                          const SizedBox(height: 24),

                          responsivePair(
                            todaySchedule(lectures),

                            Column(
                              children: [
                                makeupLectures(profile),

                                const SizedBox(height: 18),

                                reservationsPanel(records),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          Center(
                            child: Text(
                              'RoomRadar Pro • '
                              'Intelligent Campus Space Finder',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: UiPalette.of(context).muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
