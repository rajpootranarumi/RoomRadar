import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../controllers/timetable_controller.dart';
import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

class WeeklyTimetableScreen extends StatefulWidget {
  final String role;

  const WeeklyTimetableScreen({super.key, required this.role});

  @override
  State<WeeklyTimetableScreen> createState() => _WeeklyTimetableScreenState();
}

class _WeeklyTimetableScreenState extends State<WeeklyTimetableScreen> {
  final controller = TimetableController();

  final searchController = TextEditingController();

  Color get primaryColor => UiPalette.of(context).primary;
  Color get backgroundColor => UiPalette.of(context).background;

  late final Stream<TimetableVersion?> timetableStream;

  String selectedDay = 'All Days';

  String? selectedTeacher;

  String? selectedSection;

  int visibleLimit = 40;

  bool showAll = false;

  bool get isFaculty => widget.role == 'faculty';

  @override
  void initState() {
    super.initState();

    timetableStream = controller.repository.watchActiveTimetable();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // SEARCH TIMETABLE
  // ==========================================

  void searchTimetable() {
    FocusScope.of(context).unfocus();

    setState(() {
      visibleLimit = 40;
    });
  }

  // ==========================================
  // RESET ALL FILTERS
  // ==========================================

  void resetFilters() {
    FocusScope.of(context).unfocus();

    setState(() {
      searchController.clear();

      selectedDay = 'All Days';

      selectedTeacher = null;

      selectedSection = null;

      visibleLimit = 40;

      showAll = false;
    });
  }

  // ==========================================
  // INTELLIGENT SEARCH AND FILTERING
  // ==========================================

  List<TimetableModel> filterLectures(
    List<TimetableModel> lectures,
    String? teacher,
    String? section,
  ) {
    final query = searchController.text.trim().toLowerCase();

    final searchWords = query
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    final filtered = lectures.where((lecture) {
      final searchableText = [
        lecture.teacher,
        lecture.section,
        lecture.subject,
        lecture.room,
        lecture.day,
      ].join(' ').toLowerCase();

      // Match partial names and multiple search words.

      final matchesSearch = searchWords.every(
        (word) => searchableText.contains(word),
      );

      final matchesDay =
          selectedDay == 'All Days' || lecture.day == selectedDay;

      final matchesTeacher = teacher == null || lecture.teacher == teacher;

      final matchesSection = section == null || lecture.section == section;

      return matchesSearch && matchesDay && matchesTeacher && matchesSection;
    }).toList();

    // Sort lectures by weekday and time.

    filtered.sort((a, b) {
      final dayComparison = TimetableModel.weekdays
          .indexOf(a.day)
          .compareTo(TimetableModel.weekdays.indexOf(b.day));

      if (dayComparison != 0) {
        return dayComparison;
      }

      final timeComparison = a.start.compareTo(b.start);

      if (timeComparison != 0) {
        return timeComparison;
      }

      return a.section.compareTo(b.section);
    });

    return filtered;
  }

  // ==========================================
  // TIMETABLE HEADER
  // ==========================================

  Widget buildHeader(TimetableVersion version) {
    final lectures = version.draft.lectures;

    final teachers = lectures.map((lecture) => lecture.teacher).toSet().length;

    final sections = lectures.map((lecture) => lecture.section).toSet().length;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),

        gradient: LinearGradient(
          colors: [
            UiPalette.of(context).primary,
            UiPalette.of(context).gradientEnd,
          ],
        ),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            Icons.calendar_month,
            size: 40,
            color: UiPalette.of(context).onPrimary,
          ),

          const SizedBox(height: 15),

          Text(
            isFaculty ? 'Faculty Weekly Timetable' : 'Student Weekly Timetable',

            style: TextStyle(
              color: UiPalette.of(context).onPrimary,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            'Active Semester: ${version.draft.semester}',

            style: TextStyle(
              color: UiPalette.of(context).onPrimary.withValues(alpha: 0.88),
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Source: ${version.draft.source}',

            style: TextStyle(
              color: UiPalette.of(context).onPrimary.withValues(alpha: 0.88),
            ),
          ),

          const SizedBox(height: 20),

          Wrap(
            spacing: 30,
            runSpacing: 15,

            children: [
              statistic('Lectures', lectures.length),

              statistic('Teachers', teachers),

              statistic('Sections', sections),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // HEADER STATISTICS
  // ==========================================

  Widget statistic(String label, int value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          value.toString(),

          style: TextStyle(
            color: UiPalette.of(context).onPrimary,
            fontSize: 27,
            fontWeight: FontWeight.bold,
          ),
        ),

        Text(
          label,
          style: TextStyle(
            color: UiPalette.of(context).onPrimary.withValues(alpha: 0.88),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // REUSABLE DROPDOWN
  // ==========================================

  Widget buildDropdown({
    required String label,
    required String? selectedValue,
    required List<String> options,
    required String allLabel,
    required IconData icon,
    required ValueChanged<String?> onChanged,
  }) {
    // Empty string represents All Teachers or All Sections.

    final effectiveValue = selectedValue ?? '';

    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$effectiveValue'),

      initialValue: effectiveValue,

      isExpanded: true,

      decoration: InputDecoration(
        labelText: label,

        prefixIcon: Icon(icon),

        border: const OutlineInputBorder(),
      ),

      items: [
        DropdownMenuItem<String>(value: '', child: Text(allLabel)),

        ...options.map((value) {
          return DropdownMenuItem<String>(
            value: value,

            child: Text(value, overflow: TextOverflow.ellipsis),
          );
        }),
      ],

      onChanged: (value) {
        onChanged(value == null || value.isEmpty ? null : value);
      },
    );
  }

  // ==========================================
  // SEARCH AND FILTER PANEL
  // ==========================================

  Widget buildSearchPanel({
    required List<String> teachers,
    required List<String> sections,
    required String? teacher,
    required String? section,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              'Search Timetable',

              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Search by teacher name, student section, '
              'subject or classroom.',
            ),

            const SizedBox(height: 18),

            // SEARCH BAR
            TextField(
              controller: searchController,

              textInputAction: TextInputAction.search,

              onSubmitted: (_) => searchTimetable(),

              // Provide live results while typing.
              onChanged: (_) {
                setState(() {
                  visibleLimit = 40;
                });
              },

              decoration: InputDecoration(
                hintText: 'e.g. Rimsha, BCS-5-A, CLab-4',

                prefixIcon: const Icon(Icons.search),

                suffixIcon: searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear Search',

                        icon: const Icon(Icons.close),

                        onPressed: () {
                          setState(() {
                            searchController.clear();
                            visibleLimit = 40;
                          });
                        },
                      ),

                border: const OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 15),

            // SEARCH AND RESET BUTTONS
            Wrap(
              spacing: 12,
              runSpacing: 10,

              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: UiPalette.of(context).onPrimary,

                    padding: const EdgeInsets.symmetric(
                      horizontal: 25,
                      vertical: 16,
                    ),
                  ),

                  onPressed: searchTimetable,

                  icon: const Icon(Icons.search),

                  label: const Text('Search'),
                ),

                OutlinedButton.icon(
                  onPressed: resetFilters,

                  icon: const Icon(Icons.restart_alt),

                  label: const Text('Reset'),
                ),

                TextButton(
                  onPressed: () {
                    setState(() {
                      searchController.clear();
                      selectedTeacher = null;
                      selectedSection = null;
                      selectedDay = 'All Days';
                      visibleLimit = 40;
                      showAll = true;
                    });
                  },

                  child: const Text('View All Lectures'),
                ),
              ],
            ),

            const SizedBox(height: 22),

            const Text(
              'Filter by Day',

              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: [
                for (final day in ['All Days', ...TimetableModel.weekdays])
                  ChoiceChip(
                    label: Text(day),

                    selected: selectedDay == day,

                    onSelected: (_) {
                      setState(() {
                        selectedDay = day;
                        visibleLimit = 40;
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 22),

            // TEACHER FILTER FOR BOTH PORTALS
            buildDropdown(
              label: 'Teacher',

              selectedValue: teacher,

              options: teachers,

              allLabel: 'All Teachers',

              icon: Icons.person_outline,

              onChanged: (value) {
                setState(() {
                  selectedTeacher = value;
                  visibleLimit = 40;
                });
              },
            ),

            const SizedBox(height: 15),

            // STUDENT SECTION FILTER FOR BOTH PORTALS
            buildDropdown(
              label: 'Student Section',

              selectedValue: section,

              options: sections,

              allLabel: 'All Sections',

              icon: Icons.groups_outlined,

              onChanged: (value) {
                setState(() {
                  selectedSection = value;
                  visibleLimit = 40;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // LECTURE INFORMATION ROW
  // ==========================================

  Widget information(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: UiPalette.of(context).muted, size: 19),

          const SizedBox(width: 10),

          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  // ==========================================
  // LECTURE CARD
  // ==========================================

  Widget lectureCard(TimetableModel lecture) {
    final isLab =
        lecture.room.toLowerCase().startsWith('clab') ||
        lecture.subject.toLowerCase().contains('(lab)');

    final color = isLab ? UiPalette.of(context).secondary : primaryColor;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            CircleAvatar(
              radius: 26,

              backgroundColor: color.withValues(alpha: 0.12),

              child: Icon(
                isLab ? Icons.computer : Icons.menu_book,
                color: color,
              ),
            ),

            const SizedBox(width: 15),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    lecture.subject,

                    style: TextStyle(
                      color: color,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  information(Icons.person, 'Teacher: ${lecture.teacher}'),

                  information(Icons.groups, 'Section: ${lecture.section}'),

                  information(Icons.meeting_room, 'Classroom: ${lecture.room}'),

                  information(Icons.calendar_today, lecture.day),

                  information(Icons.access_time, lecture.timeRange),

                  const SizedBox(height: 10),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,

                    children: [
                      Chip(
                        label: Text(isLab ? 'Lab' : 'Lecture'),

                        backgroundColor: color.withValues(alpha: 0.10),
                      ),

                      Chip(label: Text('${lecture.duration} minutes')),
                    ],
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
  // EMPTY SEARCH RESULT
  // ==========================================

  Widget emptyResult(String message) {
    return Padding(
      padding: const EdgeInsets.all(30),

      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.search_off,
              color: UiPalette.of(context).muted,
              size: 60,
            ),

            const SizedBox(height: 15),

            Text(
              message,

              textAlign: TextAlign.center,

              style: TextStyle(
                color: UiPalette.of(context).muted,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BUILD TIMETABLE
  // ==========================================

  Widget buildTimetable(TimetableVersion version) {
    final lectures = version.draft.lectures;

    // Dynamically retrieve all teacher names.

    final teachers =
        lectures
            .map((lecture) => lecture.teacher)
            .where((name) => name.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    // Dynamically retrieve all student sections.

    final sections =
        lectures
            .map((lecture) => lecture.section)
            .where((name) => name.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    final effectiveTeacher = teachers.contains(selectedTeacher)
        ? selectedTeacher
        : null;

    final effectiveSection = sections.contains(selectedSection)
        ? selectedSection
        : null;

    // Check whether previously selected filters still
    // exist after a new timetable is published.

    final selectionChanged =
        (selectedTeacher != null && effectiveTeacher == null) ||
        (selectedSection != null && effectiveSection == null);

    final hasFilters =
        searchController.text.trim().isNotEmpty ||
        effectiveTeacher != null ||
        effectiveSection != null ||
        selectedDay != 'All Days' ||
        showAll;

    final filtered = hasFilters && !selectionChanged
        ? filterLectures(lectures, effectiveTeacher, effectiveSection)
        : <TimetableModel>[];

    final visible = filtered.take(visibleLimit).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),

        child: ListView(
          padding: const EdgeInsets.all(16),

          children: [
            buildHeader(version),

            const SizedBox(height: 18),

            buildSearchPanel(
              teachers: teachers,
              sections: sections,
              teacher: effectiveTeacher,
              section: effectiveSection,
            ),

            const SizedBox(height: 22),

            Text(
              'Search Results',

              style: TextStyle(
                color: primaryColor,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            if (selectionChanged)
              emptyResult(
                'The selected teacher or section is no longer '
                'in the active timetable. Reset or select again.',
              )
            else if (!hasFilters)
              emptyResult(
                'Search for a teacher, student section, '
                'subject or classroom to view its timetable.',
              )
            else if (filtered.isEmpty)
              emptyResult(
                'No matching lectures found. '
                'Try a different search or reset your filters.',
              )
            else ...[
              Text(
                'Showing ${visible.length} of '
                '${filtered.length} matching lectures',

                style: TextStyle(color: UiPalette.of(context).muted),
              ),

              const SizedBox(height: 15),

              // Group search results by weekday.
              for (final day in TimetableModel.weekdays)
                if (visible.any((lecture) => lecture.day == day)) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),

                    child: Text(
                      day,

                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                  ),

                  ...visible
                      .where((lecture) => lecture.day == day)
                      .map(lectureCard),
                ],

              // Avoid displaying hundreds of cards at once.
              if (visible.length < filtered.length)
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      visibleLimit += 40;
                    });
                  },

                  icon: const Icon(Icons.expand_more),

                  label: const Text('Load More Lectures'),
                ),
            ],

            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: UiPalette.of(context).onPrimary,

        title: const Text('Weekly Timetable'),

        actions: [
          IconButton(
            tooltip: 'Reset Search',

            onPressed: resetFilters,

            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: StreamBuilder<TimetableVersion?>(
        stream: timetableStream,

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(25),

                child: Text(
                  'Unable to load timetable.\n'
                  '${snapshot.error}',

                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final version = snapshot.data;

          if (version == null) {
            return const Center(
              child: Text('No timetable has been published yet.'),
            );
          }

          return buildTimetable(version);
        },
      ),
    );
  }
}
