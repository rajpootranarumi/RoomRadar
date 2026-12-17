class AcademicTypes {
  static const labels = <String, String>{
    'assignment': 'Assignment',
    'announcement': 'Announcement',
    'class_schedule': 'Class Schedule',
    'exam': 'Exam Schedule',
    'attendance': 'Attendance',
    'result': 'Result',
  };

  static bool isPrivate(String type) {
    return type == 'attendance' || type == 'result';
  }

  static String label(String type) {
    return labels[type] ?? type;
  }

  static String dateLabel(String type) {
    switch (type) {
      case 'assignment':
        return 'Deadline';

      case 'class_schedule':
        return 'Class Time';

      case 'exam':
        return 'Exam Time';

      case 'attendance':
        return 'Attendance Date';

      default:
        return 'Publication Date';
    }
  }

  static String formatDate(DateTime date) {
    String two(int n) {
      return n.toString().padLeft(2, '0');
    }

    final d = date.toLocal();

    return '${d.year}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}';
  }
}
