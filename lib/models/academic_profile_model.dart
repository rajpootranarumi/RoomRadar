class AcademicProfileModel {
  final String uid;
  final String role;
  final String department;
  final String registrationNumber;
  final int? semester;
  final String section;
  final String teacher;
  final String designation;

  const AcademicProfileModel({
    required this.uid,
    required this.role,
    required this.department,
    required this.registrationNumber,
    required this.semester,
    required this.section,
    required this.teacher,
    required this.designation,
  });

  bool get isStudent => role == 'student';

  bool get isFaculty => role == 'faculty';

  // ==========================================
  // CONVERT FIRESTORE DATA INTO MODEL
  // ==========================================

  factory AcademicProfileModel.fromMap(String uid, Map<String, dynamic> data) {
    return AcademicProfileModel(
      uid: uid,
      role: data['role']?.toString() ?? '',
      department: data['department']?.toString() ?? '',
      registrationNumber: data['registrationNumber']?.toString() ?? '',
      semester: data['semester'] is int ? data['semester'] as int : null,
      section: data['section']?.toString() ?? '',
      teacher: data['teacher']?.toString() ?? '',
      designation: data['designation']?.toString() ?? '',
    );
  }

  // ==========================================
  // CONVERT MODEL INTO FIRESTORE DATA
  // ==========================================

  Map<String, dynamic> toMap() {
    return {
      'role': role,
      'department': department.trim(),
      'registrationNumber': registrationNumber.trim().toUpperCase(),
      'semester': semester,
      'section': section.trim(),
      'teacher': teacher.trim(),
      'designation': designation.trim(),
    };
  }

  // ==========================================
  // PROFILE VALIDATION
  // ==========================================

  void validate() {
    if (!isStudent && !isFaculty) {
      throw Exception('Invalid academic profile role.');
    }

    if (department.trim().isEmpty || department.trim().length > 150) {
      throw Exception('Enter a valid department.');
    }

    if (isStudent) {
      if (registrationNumber.trim().isEmpty ||
          registrationNumber.trim().length > 50) {
        throw Exception('Enter a valid registration number.');
      }

      if (semester == null || semester! < 1 || semester! > 12) {
        throw Exception('Select a semester between 1 and 12.');
      }

      if (section.trim().isEmpty || section.trim().length > 100) {
        throw Exception('Select a valid section.');
      }

      if (teacher.isNotEmpty || designation.isNotEmpty) {
        throw Exception('Invalid student profile fields.');
      }
    }

    if (isFaculty) {
      if (teacher.trim().isEmpty || teacher.trim().length > 200) {
        throw Exception('Select your name from the timetable.');
      }

      if (designation.trim().isEmpty || designation.trim().length > 100) {
        throw Exception('Enter a valid designation.');
      }

      if (registrationNumber.isNotEmpty ||
          semester != null ||
          section.isNotEmpty) {
        throw Exception('Invalid faculty profile fields.');
      }
    }
  }

  // ==========================================
  // PERSONALIZED TIMETABLE IDENTIFIER
  // ==========================================

  String get timetableIdentifier => isStudent ? section : teacher;
}
