import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../../models/academic_profile_model.dart';
import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

import '../../repositories/academic_profile_repository.dart';
import '../../repositories/timetable_repository.dart';

class AcademicProfileScreen extends StatefulWidget {
  final String uid;
  final String role;

  const AcademicProfileScreen({
    super.key,
    required this.uid,
    required this.role,
  });

  @override
  State<AcademicProfileScreen> createState() => _AcademicProfileScreenState();
}

class _AcademicProfileScreenState extends State<AcademicProfileScreen> {
  final repository = AcademicProfileRepository.instance;

  late Future<AcademicProfileModel?> profileFuture;

  Color get primaryColor => UiPalette.of(context).primary;

  @override
  void initState() {
    super.initState();

    profileFuture = repository.getProfile(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: AppBar(
        title: const Text('Academic Profile'),
        backgroundColor: primaryColor,
        foregroundColor: UiPalette.of(context).onPrimary,
      ),

      body: FutureBuilder<AcademicProfileModel?>(
        future: profileFuture,

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  const Text('Unable to load your academic profile.'),

                  const SizedBox(height: 12),

                  FilledButton(
                    onPressed: () {
                      setState(() {
                        profileFuture = repository.getProfile(widget.uid);
                      });
                    },

                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          return AcademicProfileContent(
            key: ValueKey(widget.uid),

            uid: widget.uid,

            role: widget.role,

            initialProfile: snapshot.data,
          );
        },
      ),
    );
  }
}

// ==========================================
// ACADEMIC PROFILE CONTENT
// ==========================================

class AcademicProfileContent extends StatefulWidget {
  final String uid;
  final String role;

  final AcademicProfileModel? initialProfile;

  const AcademicProfileContent({
    super.key,
    required this.uid,
    required this.role,
    required this.initialProfile,
  });

  @override
  State<AcademicProfileContent> createState() => _AcademicProfileContentState();
}

class _AcademicProfileContentState extends State<AcademicProfileContent> {
  final formKey = GlobalKey<FormState>();

  final repository = AcademicProfileRepository.instance;

  final departmentController = TextEditingController();

  final registrationController = TextEditingController();

  final designationController = TextEditingController();

  late final Stream<TimetableVersion?> timetableStream;

  AcademicProfileModel? savedProfile;

  String? selectedSection;

  String? selectedTeacher;

  int? selectedSemester;

  bool saving = false;

  Color get primaryColor => UiPalette.of(context).primary;

  static const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  bool get isStudent => widget.role == 'student';

  bool get isFaculty => widget.role == 'faculty';

  // ==========================================
  // INITIALIZE PROFILE INFORMATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    savedProfile = widget.initialProfile;

    departmentController.text = savedProfile?.department ?? '';

    registrationController.text = savedProfile?.registrationNumber ?? '';

    designationController.text = savedProfile?.designation ?? '';

    selectedSemester = savedProfile?.semester;

    selectedSection = savedProfile?.section;

    selectedTeacher = savedProfile?.teacher;

    timetableStream = TimetableRepository.instance.watchActiveTimetable();
  }

  @override
  void dispose() {
    departmentController.dispose();

    registrationController.dispose();

    designationController.dispose();

    super.dispose();
  }

  // ==========================================
  // NORMALIZATION HELPERS
  // ==========================================

  String normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  bool sameValue(String first, String second) {
    return normalize(first) == normalize(second);
  }

  String? matchingOption(List<String> options, String? value) {
    if (value == null) return null;

    for (final option in options) {
      if (sameValue(option, value)) {
        return option;
      }
    }

    return null;
  }

  List<String> uniqueOptions(Iterable<String> values) {
    final options = <String, String>{};

    for (final value in values) {
      final trimmed = value.trim();

      if (trimmed.isEmpty) continue;

      options.putIfAbsent(normalize(trimmed), () => trimmed);
    }

    return options.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  // ==========================================
  // EXTRACT SECTIONS AND FACULTY NAMES
  // ==========================================

  List<String> sections(TimetableVersion version) {
    return uniqueOptions(
      version.draft.lectures.map((lecture) => lecture.section),
    );
  }

  List<String> teachers(TimetableVersion version) {
    return uniqueOptions(
      version.draft.lectures.map((lecture) => lecture.teacher),
    );
  }

  // ==========================================
  // SHOW FEEDBACK
  // ==========================================

  void showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),

        backgroundColor: error
            ? const Color(0xFFB91C1C)
            : const Color(0xFF15803D),
      ),
    );
  }

  // ==========================================
  // SAVE ACADEMIC PROFILE
  // ==========================================

  Future<void> saveProfile(TimetableVersion version) async {
    if (saving) return;

    if (formKey.currentState?.validate() != true) {
      return;
    }

    final section = matchingOption(sections(version), selectedSection);

    final teacher = matchingOption(teachers(version), selectedTeacher);

    if (isStudent && (section == null || selectedSemester == null)) {
      showMessage('Select your semester and section.', error: true);

      return;
    }

    if (isFaculty && teacher == null) {
      showMessage('Select your timetable name.', error: true);

      return;
    }

    final profile = AcademicProfileModel(
      uid: widget.uid,

      role: widget.role,

      department: departmentController.text.trim(),

      registrationNumber: isStudent
          ? registrationController.text.trim().toUpperCase()
          : '',

      semester: isStudent ? selectedSemester : null,

      section: isStudent ? section ?? '' : '',

      teacher: isFaculty ? teacher ?? '' : '',

      designation: isFaculty ? designationController.text.trim() : '',
    );

    setState(() {
      saving = true;
    });

    try {
      await repository.saveProfile(profile);

      if (!mounted) return;

      setState(() {
        savedProfile = profile;
      });

      showMessage('Academic profile saved successfully.');
    } catch (error) {
      showMessage(
        error.toString().replaceFirst('Exception: ', ''),

        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  // ==========================================
  // REUSABLE TEXT FIELD
  // ==========================================

  Widget profileTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required int maxLength,
  }) {
    return TextFormField(
      controller: controller,

      enabled: !saving,

      maxLength: maxLength,

      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return '$label is required.';
        }

        return null;
      },

      decoration: InputDecoration(
        labelText: label,

        prefixIcon: Icon(icon),

        counterText: '',

        border: const OutlineInputBorder(),
      ),
    );
  }

  // ==========================================
  // DROPDOWN SELECTION FIELD
  // ==========================================

  Widget selectionField({
    required String label,
    required IconData icon,
    required List<String> options,
    required String? selectedValue,
    required ValueChanged<String?> onChanged,
  }) {
    final value = matchingOption(options, selectedValue);

    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,

        prefixIcon: Icon(icon),

        border: const OutlineInputBorder(),
      ),

      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,

          value: value,

          hint: Text('Select $label'),

          items: options.map((option) {
            return DropdownMenuItem<String>(
              value: option,

              child: Text(option, overflow: TextOverflow.ellipsis),
            );
          }).toList(),

          onChanged: saving || options.isEmpty ? null : onChanged,
        ),
      ),
    );
  }

  // ==========================================
  // SEMESTER SELECTION
  // ==========================================

  Widget semesterField() {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Semester',

        prefixIcon: Icon(Icons.school_outlined),

        border: OutlineInputBorder(),
      ),

      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          isExpanded: true,

          value:
              selectedSemester != null &&
                  selectedSemester! >= 1 &&
                  selectedSemester! <= 12
              ? selectedSemester
              : null,

          hint: const Text('Select Semester'),

          items: List.generate(12, (index) {
            final semester = index + 1;

            return DropdownMenuItem<int>(
              value: semester,

              child: Text('Semester $semester'),
            );
          }),

          onChanged: saving
              ? null
              : (value) {
                  setState(() {
                    selectedSemester = value;
                  });
                },
        ),
      ),
    );
  }

  // ==========================================
  // PROFILE HEADER
  // ==========================================

  Widget profileHeader() {
    final user = FirebaseAuth.instance.currentUser;

    return Card(
      color: primaryColor,

      child: Padding(
        padding: const EdgeInsets.all(22),

        child: Row(
          children: [
            CircleAvatar(
              radius: 32,

              backgroundColor: UiPalette.of(context).onPrimary
                  .withValues(alpha: 0.16),

              child: Icon(
                isStudent ? Icons.school : Icons.person,

                size: 35,

                color: UiPalette.of(context).onPrimary,
              ),
            ),

            const SizedBox(width: 15),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    isStudent ? 'Student Profile' : 'Faculty Profile',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary,

                      fontSize: 22,

                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    user?.email ?? '',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary
                          .withValues(alpha: 0.88),
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    savedProfile == null
                        ? 'Complete your academic profile'
                        : 'Academic profile saved',

                    style: TextStyle(color: UiPalette.of(context).onPrimary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // ACADEMIC PROFILE FORM
  // ==========================================

  Widget profileForm(TimetableVersion version) {
    final availableSections = sections(version);

    final availableTeachers = teachers(version);

    final selectionMissing = isStudent
        ? selectedSection != null &&
              selectedSection!.isNotEmpty &&
              matchingOption(availableSections, selectedSection) == null
        : selectedTeacher != null &&
              selectedTeacher!.isNotEmpty &&
              matchingOption(availableTeachers, selectedTeacher) == null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Form(
          key: formKey,

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text(
                'Academic Information',

                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              const Text(
                'Save your academic information '
                'to personalize your timetable.',
              ),

              const SizedBox(height: 20),

              profileTextField(
                controller: departmentController,

                label: 'Department',

                icon: Icons.apartment,

                maxLength: 150,
              ),

              if (isStudent) ...[
                const SizedBox(height: 15),

                profileTextField(
                  controller: registrationController,

                  label: 'Registration Number',

                  icon: Icons.badge_outlined,

                  maxLength: 50,
                ),

                const SizedBox(height: 15),

                semesterField(),

                const SizedBox(height: 15),

                selectionField(
                  label: 'Section',

                  icon: Icons.groups_outlined,

                  options: availableSections,

                  selectedValue: selectedSection,

                  onChanged: (value) {
                    setState(() {
                      selectedSection = value;
                    });
                  },
                ),
              ],

              if (isFaculty) ...[
                const SizedBox(height: 15),

                profileTextField(
                  controller: designationController,

                  label: 'Designation',

                  icon: Icons.work_outline,

                  maxLength: 100,
                ),

                const SizedBox(height: 15),

                selectionField(
                  label: 'Timetable Name',

                  icon: Icons.person_outline,

                  options: availableTeachers,

                  selectedValue: selectedTeacher,

                  onChanged: (value) {
                    setState(() {
                      selectedTeacher = value;
                    });
                  },
                ),
              ],

              if (selectionMissing)
                Padding(
                  padding: const EdgeInsets.only(top: 12),

                  child: Text(
                    'Your previously selected section '
                    'or teacher is not available in the '
                    'current timetable. Please select again.',

                    style: TextStyle(color: UiPalette.of(context).warning),
                  ),
                ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,

                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,

                    padding: const EdgeInsets.all(17),
                  ),

                  onPressed: saving ? null : () => saveProfile(version),

                  icon: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,

                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),

                  label: Text(
                    saving
                        ? 'Saving...'
                        : savedProfile == null
                        ? 'Save Academic Profile'
                        : 'Update Academic Profile',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // PERSONALIZED TIMETABLE FILTER
  // ==========================================

  List<TimetableModel> personalLectures(TimetableVersion version) {
    final profile = savedProfile;

    if (profile == null) return [];

    return version.draft.lectures.where((lecture) {
      if (isStudent) {
        return sameValue(lecture.section, profile.section);
      }

      return sameValue(lecture.teacher, profile.teacher);
    }).toList();
  }

  bool matchesDay(String lectureDay, String weekday) {
    final first = normalize(lectureDay);

    final second = normalize(weekday);

    return first == second || first == second.substring(0, 3);
  }

  // ==========================================
  // FORMAT LECTURE TIME
  // ==========================================

  String formatTime(int minutes) {
    final hour = minutes ~/ 60;

    final minute = (minutes % 60).toString().padLeft(2, '0');

    final period = hour >= 12 ? 'PM' : 'AM';

    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:$minute $period';
  }

  // ==========================================
  // LECTURE CARD
  // ==========================================

  Widget lectureCard(TimetableModel lecture) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),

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
              Text(
                '${formatTime(lecture.start)}'
                ' – '
                '${formatTime(lecture.end)} PKT',
              ),

              Text('Room: ${lecture.room}'),

              if (isStudent) Text('Teacher: ${lecture.teacher}'),

              if (isFaculty) Text('Section: ${lecture.section}'),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // PERSONALIZED WEEKLY TIMETABLE
  // ==========================================

  Widget personalTimetable(TimetableVersion version) {
    final profile = savedProfile;

    if (profile == null) {
      return Card(
        child: Padding(
          padding: EdgeInsets.all(25),

          child: Column(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 45,
                color: UiPalette.of(context).muted,
              ),

              SizedBox(height: 12),

              Text(
                'Save your academic profile to '
                'view your personalized timetable.',

                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final lectures = personalLectures(version);

    final totalMinutes = lectures.fold<int>(
      0,

      (total, lecture) => total + lecture.end - lecture.start,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const Text(
          'My Weekly Timetable',

          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  profile.timetableIdentifier,

                  style: const TextStyle(
                    fontSize: 19,

                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  'Active semester: '
                  '${version.draft.semester}',
                ),

                Text('Weekly lectures: ${lectures.length}'),

                Text(
                  'Weekly lecture hours: '
                  '${(totalMinutes / 60).toStringAsFixed(1)}',
                ),
              ],
            ),
          ),
        ),

        if (lectures.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),

              child: Text(
                'No matching lectures were found in '
                'the active timetable. Check your '
                'saved academic information.',
              ),
            ),
          ),

        for (final day in weekdays) ...[
          const SizedBox(height: 15),

          Text(
            day,

            style: TextStyle(
              fontSize: 18,

              fontWeight: FontWeight.bold,

              color: primaryColor,
            ),
          ),

          const SizedBox(height: 8),

          ...dayLectures(lectures, day),
        ],
      ],
    );
  }

  List<Widget> dayLectures(List<TimetableModel> lectures, String day) {
    final daily =
        lectures.where((lecture) => matchesDay(lecture.day, day)).toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    if (daily.isEmpty) {
      return [
        Card(
          child: ListTile(
            leading: Icon(
              Icons.event_available,
              color: UiPalette.of(context).success,
            ),

            title: Text('No regular lectures scheduled'),
          ),
        ),
      ];
    }

    return daily.map(lectureCard).toList();
  }

  // ==========================================
  // MAIN PROFILE SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    if (!isStudent && !isFaculty) {
      return const Center(
        child: Text(
          'Academic profiles are available to '
          'students and approved faculty.',
        ),
      );
    }

    return StreamBuilder<TimetableVersion?>(
      stream: timetableStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Unable to load the active timetable.'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final version = snapshot.data;

        if (version == null) {
          return const Center(
            child: Text(
              'The administrator has not published '
              'a timetable yet.',
            ),
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),

            child: ListView(
              padding: const EdgeInsets.all(16),

              children: [
                profileHeader(),

                const SizedBox(height: 15),

                profileForm(version),

                const SizedBox(height: 25),

                personalTimetable(version),

                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }
}
