class TimetableModel {
  final String day;
  final String section;
  final String subject;
  final String teacher;
  final String room;
  final int start;
  final int end;
  final int page;

  static const List<String> weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  const TimetableModel({
    required this.day,
    required this.section,
    required this.subject,
    required this.teacher,
    required this.room,
    required this.start,
    required this.end,
    required this.page,
  });

  // Convert JSON or Firestore data into a lecture.

  factory TimetableModel.fromMap(Map<String, dynamic> data) {
    final lecture = TimetableModel(
      day: data['day'] as String,
      section: data['section'] as String,
      subject: data['subject'] as String,
      teacher: data['teacher'] as String,
      room: data['room'] as String,
      start: data['start'] as int,
      end: data['end'] as int,
      page: data['page'] as int,
    );

    // Validate timetable information.

    if (!weekdays.contains(lecture.day) ||
        lecture.start < 0 ||
        lecture.end > 1440 ||
        lecture.end <= lecture.start ||
        lecture.section.trim().isEmpty ||
        lecture.subject.trim().isEmpty ||
        lecture.teacher.trim().isEmpty ||
        lecture.room.trim().isEmpty ||
        lecture.page < 1) {
      throw const FormatException('Invalid timetable lecture.');
    }

    return lecture;
  }

  // Convert lecture into Firestore data.

  Map<String, dynamic> toMap() {
    return {
      'day': day,
      'section': section,
      'subject': subject,
      'teacher': teacher,
      'room': room,
      'start': start,
      'end': end,
      'page': page,
    };
  }

  // Convert minutes into readable time.

  static String formatTime(int minutes) {
    final hours = (minutes ~/ 60) % 24;
    final mins = minutes % 60;

    final period = hours >= 12 ? 'PM' : 'AM';

    final displayHour = hours % 12 == 0 ? 12 : hours % 12;

    return '$displayHour:'
        '${mins.toString().padLeft(2, '0')} '
        '$period';
  }

  String get startTime => formatTime(start);

  String get endTime => formatTime(end);

  String get timeRange => '$startTime – $endTime';

  int get duration => end - start;

  // Detect overlapping lecture timings.

  bool overlaps(int selectedStart, int selectedEnd) {
    return start < selectedEnd && end > selectedStart;
  }
}
