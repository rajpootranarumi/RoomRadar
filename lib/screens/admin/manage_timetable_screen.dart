import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../controllers/timetable_controller.dart';
import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

class ManageTimetableScreen extends StatefulWidget {
  const ManageTimetableScreen({super.key});

  @override
  State<ManageTimetableScreen> createState() => _ManageTimetableScreenState();
}

class _ManageTimetableScreenState extends State<ManageTimetableScreen> {
  final controller = TimetableController();

  Color get primaryColor => UiPalette.of(context).primary;

  Color get backgroundColor => UiPalette.of(context).background;

  late final Stream<TimetableVersion?> activeStream;

  late final Stream<List<TimetableVersion>> historyStream;

  final searchController = TextEditingController();

  TimetableDraft? draft;

  List<String> conflicts = [];

  String selectedDay = 'All Days';

  String selectedSection = 'All Sections';

  bool busy = false;

  int visibleLimit = 40;

  @override
  void initState() {
    super.initState();

    activeStream = controller.repository.watchActiveTimetable();

    historyStream = controller.repository.watchHistory();
  }

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }

  // ==========================================
  // DISPLAY MESSAGES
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
  // HANDLE ASYNCHRONOUS OPERATIONS
  // ==========================================

  Future<void> runAction(Future<void> Function() action) async {
    if (busy) return;

    setState(() => busy = true);

    try {
      await action();
    } catch (e) {
      showMessage(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  // ==========================================
  // OPEN TIMETABLE PREVIEW
  // ==========================================

  void openPreview(TimetableDraft value) {
    setState(() {
      draft = value;

      conflicts = controller.findConflicts(value);

      selectedDay = 'All Days';

      selectedSection = 'All Sections';

      visibleLimit = 40;

      searchController.clear();
    });
  }

  // ==========================================
  // UPLOAD TIMETABLE
  // ==========================================

  Future<void> uploadTimetable() async {
    await runAction(() async {
      final result = await controller.uploadTimetable();

      if (result == null || !mounted) {
        return;
      }

      openPreview(result);

      showMessage(
        '${result.lectures.length} lecture entries extracted. '
        'Review before publishing.',
      );
    });
  }

  // ==========================================
  // CONFIRMATION DIALOG
  // ==========================================

  Future<bool> confirmAction({
    required String title,
    required String message,
    required String button,
  }) async {
    final result = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),

          content: Text(message),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),

              child: const Text('Cancel'),
            ),

            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),

              child: Text(button),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ==========================================
  // PUBLISH TIMETABLE
  // ==========================================

  Future<void> publishTimetable() async {
    final current = draft;

    if (current == null || busy) return;

    final confirmed = await confirmAction(
      title: 'Publish Timetable',

      message:
          'Semester: ${current.semester}\n'
          'Lecture entries: ${current.lectures.length}\n'
          'Classrooms: ${current.rooms.length}\n'
          'Extraction warnings: ${current.warnings.length}\n'
          'Potential conflicts: ${conflicts.length}\n\n'
          'Confirm that you have reviewed the original '
          'timetable and all warnings. This version '
          'will replace the current active schedule.',

      button: 'Reviewed — Publish',
    );

    if (!confirmed || !mounted) return;

    await runAction(() async {
      await controller.repository.publishTimetable(current);

      if (!mounted) return;

      setState(() {
        draft = null;

        conflicts = [];
      });

      showMessage('New timetable published successfully.');
    });
  }

  // ==========================================
  // RESTORE PREVIOUS VERSION
  // ==========================================

  Future<void> restoreVersion(TimetableVersion version) async {
    if (busy) return;

    final confirmed = await confirmAction(
      title: 'Restore Timetable',

      message:
          'Activate ${version.draft.semester} '
          'from ${version.draft.source}?\n\n'
          'Other published versions will be preserved.',

      button: 'Restore',
    );

    if (!confirmed || !mounted) return;

    await runAction(() async {
      await controller.repository.restoreVersion(version.id);

      showMessage('Previous timetable restored successfully.');
    });
  }

  // ==========================================
  // TIME CONVERSION
  // ==========================================

  String clockText(int minutes) {
    final hours = minutes ~/ 60;

    final mins = minutes % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${mins.toString().padLeft(2, '0')}';
  }

  int parseClock(String text) {
    final parts = text.trim().split(':');

    if (parts.length != 2) {
      throw Exception('Use HH:mm time format.');
    }

    final hours = int.tryParse(parts[0]);

    final minutes = int.tryParse(parts[1]);

    if (hours == null ||
        minutes == null ||
        hours < 0 ||
        hours > 24 ||
        minutes < 0 ||
        minutes > 59 ||
        (hours == 24 && minutes != 0)) {
      throw Exception('Invalid time.');
    }

    return hours * 60 + minutes;
  }

  // ==========================================
  // EDIT INDIVIDUAL LECTURE
  // ==========================================

  Future<void> editLecture(TimetableModel lecture) async {
    final current = draft;

    if (current == null || busy) return;

    final index = current.lectures.indexOf(lecture);

    if (index < 0) return;

    String subject = lecture.subject;

    String teacher = lecture.teacher;

    String section = lecture.section;

    String room = lecture.room;

    String day = lecture.day;

    String start = clockText(lecture.start);

    String end = clockText(lecture.end);

    String? error;

    final roomOptions = current.rooms.keys.toList()..sort();

    final updated = await showDialog<TimetableDraft>(
      context: context,

      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Lecture'),

              content: SizedBox(
                width: 500,

                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      TextFormField(
                        initialValue: subject,

                        decoration: const InputDecoration(labelText: 'Subject'),

                        onChanged: (value) => subject = value,
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        initialValue: teacher,

                        decoration: const InputDecoration(labelText: 'Teacher'),

                        onChanged: (value) => teacher = value,
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        initialValue: section,

                        decoration: const InputDecoration(
                          labelText: 'Student Section',
                        ),

                        onChanged: (value) => section = value,
                      ),

                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        initialValue: room,

                        isExpanded: true,

                        decoration: const InputDecoration(
                          labelText: 'Classroom',
                        ),

                        items: roomOptions.map((value) {
                          return DropdownMenuItem(
                            value: value,

                            child: Text(value),
                          );
                        }).toList(),

                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => room = value);
                          }
                        },
                      ),

                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        initialValue: day,

                        decoration: const InputDecoration(labelText: 'Day'),

                        items: TimetableModel.weekdays.map((value) {
                          return DropdownMenuItem(
                            value: value,

                            child: Text(value),
                          );
                        }).toList(),

                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => day = value);
                          }
                        },
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        initialValue: start,

                        decoration: const InputDecoration(
                          labelText: 'Start Time (24-hour)',

                          hintText: '08:30',
                        ),

                        onChanged: (value) => start = value,
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        initialValue: end,

                        decoration: const InputDecoration(
                          labelText: 'End Time (24-hour)',

                          hintText: '11:20',
                        ),

                        onChanged: (value) => end = value,
                      ),

                      if (error != null) ...[
                        const SizedBox(height: 15),

                        Text(
                          error!,
                          style: TextStyle(color: UiPalette.of(context).error),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),

                  child: const Text('Cancel'),
                ),

                ElevatedButton(
                  onPressed: () {
                    try {
                      final edited = TimetableModel.fromMap({
                        'day': day,

                        'section': section.trim(),

                        'subject': subject.trim(),

                        'teacher': teacher.trim(),

                        'room': room,

                        'start': parseClock(start),

                        'end': parseClock(end),

                        'page': lecture.page,
                      });

                      final next = current.replaceLecture(index, edited);

                      Navigator.pop(dialogContext, next);
                    } catch (e) {
                      setDialogState(() {
                        error = e.toString();
                      });
                    }
                  },

                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    if (updated == null || !mounted) return;

    setState(() {
      draft = updated;

      conflicts = controller.findConflicts(updated);
    });

    showMessage('Lecture preview updated.');
  }

  // ==========================================
  // STATISTICS
  // ==========================================

  Widget statistic(String title, int count) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          count.toString(),

          style: TextStyle(
            color: UiPalette.of(context).onPrimary,

            fontSize: 28,

            fontWeight: FontWeight.bold,
          ),
        ),

        Text(
          title,
          style: TextStyle(
            color: UiPalette.of(context).onPrimary.withValues(alpha: 0.88),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // ACTIVE TIMETABLE HEADER
  // ==========================================

  Widget buildHeader(TimetableVersion? active) {
    final data = active?.draft;

    final sections =
        data?.lectures.map((lecture) => lecture.section).toSet().length ?? 0;

    return Card(
      color: primaryColor,

      child: Padding(
        padding: const EdgeInsets.all(22),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Icon(
              Icons.calendar_month,
              color: UiPalette.of(context).onPrimary,
              size: 40,
            ),

            const SizedBox(height: 15),

            Text(
              data == null
                  ? 'No Active Timetable'
                  : 'Active Timetable — ${data.semester}',

              style: TextStyle(
                color: UiPalette.of(context).onPrimary,

                fontSize: 23,

                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              data?.source ?? 'Upload your university timetable',

              style: TextStyle(
                color: UiPalette.of(context).onPrimary.withValues(alpha: 0.88),
              ),
            ),

            const SizedBox(height: 20),

            Wrap(
              spacing: 30,

              runSpacing: 15,

              children: [
                statistic('Lectures', data?.lectures.length ?? 0),

                statistic('Sections', sections),

                statistic('Classrooms', data?.rooms.length ?? 0),
              ],
            ),

            const SizedBox(height: 20),

            if (busy) ...[
              const LinearProgressIndicator(),

              const SizedBox(height: 12),
            ],

            SizedBox(
              width: double.infinity,

              height: 52,

              child: ElevatedButton.icon(
                onPressed: busy || draft != null ? null : uploadTimetable,

                icon: const Icon(Icons.upload_file),

                label: Text(
                  busy ? 'Processing...' : 'Upload New Timetable (PDF / JSON)',
                ),
              ),
            ),

            if (data != null) ...[
              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,

                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: UiPalette.of(context).onPrimary,

                    side: BorderSide(
                      color: UiPalette.of(context).onPrimary
                          .withValues(alpha: 0.6),
                    ),
                  ),

                  onPressed: busy || draft != null
                      ? null
                      : () => openPreview(data),

                  icon: const Icon(Icons.edit),

                  label: const Text('Edit Active Timetable as New Version'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // UPLOADED TIMETABLE PREVIEW
  // ==========================================

  Widget previewPanel(TimetableDraft current) {
    final warnings = [...current.warnings, ...conflicts];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              'Unpublished Timetable Preview',

              style: TextStyle(
                color: UiPalette.of(context).warning,

                fontSize: 21,

                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text('Semester: ${current.semester}'),

            Text('Source: ${current.source}'),

            Text('Lecture entries: ${current.lectures.length}'),

            Text('Classrooms: ${current.rooms.length}'),

            Text(
              'Extraction warnings: '
              '${current.warnings.length}',
            ),

            Text('Potential conflicts: ${conflicts.length}'),

            const SizedBox(height: 12),

            if (warnings.isNotEmpty)
              ExpansionTile(
                leading: Icon(
                  Icons.warning_amber,
                  color: UiPalette.of(context).warning,
                ),

                title: const Text('Review Warnings and Conflicts'),

                children: [
                  SizedBox(
                    height: 250,

                    child: ListView.builder(
                      itemCount: warnings.length,

                      itemBuilder: (context, index) {
                        return ListTile(title: Text(warnings[index]));
                      },
                    ),
                  ),
                ],
              ),

            ExpansionTile(
              leading: const Icon(Icons.meeting_room),

              title: const Text('Extracted Classroom Capacities'),

              children: [
                SizedBox(
                  height: 250,

                  child: ListView(
                    children: current.rooms.entries.map((entry) {
                      return ListTile(
                        title: Text(entry.key),

                        trailing: Text(
                          entry.value == null
                              ? 'Unknown'
                              : '${entry.value} seats',
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            Wrap(
              spacing: 12,

              runSpacing: 10,

              children: [
                ElevatedButton.icon(
                  onPressed: busy ? null : publishTimetable,

                  icon: const Icon(Icons.publish),

                  label: const Text('Publish Timetable'),
                ),

                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () {
                          setState(() {
                            draft = null;

                            conflicts = [];
                          });
                        },

                  icon: const Icon(Icons.close),

                  label: const Text('Discard Preview'),
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Text(
              'Review the uploaded data before publishing. '
              'Use the edit button beside any lecture '
              'to correct its information.',
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // VERSION HISTORY
  // ==========================================

  Widget versionHistory(String? activeId) {
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.history),

        title: const Text('Timetable Version History'),

        subtitle: const Text('20 most recent published versions'),

        children: [
          StreamBuilder<List<TimetableVersion>>(
            stream: historyStream,

            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(15),

                  child: Text('History error: ${snapshot.error}'),
                );
              }

              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(20),

                  child: CircularProgressIndicator(),
                );
              }

              final versions = snapshot.data!;

              if (versions.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(20),

                  child: Text('No published versions yet.'),
                );
              }

              return Column(
                children: versions.map((version) {
                  final isActive = version.id == activeId;

                  return ListTile(
                    title: Text(
                      '${version.draft.semester} — '
                      '${version.draft.source}',
                    ),

                    subtitle: Text(
                      '${version.draft.lectures.length} lectures\n'
                      '${version.createdAt ?? ''}'
                      '${isActive ? '\nActive version' : ''}',
                    ),

                    trailing: isActive
                        ? Icon(
                            Icons.check_circle,
                            color: UiPalette.of(context).success,
                          )
                        : TextButton(
                            onPressed: busy || draft != null
                                ? null
                                : () => restoreVersion(version),

                            child: const Text('Restore'),
                          ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TIMETABLE FILTERS
  // ==========================================

  Widget buildFilters(List<TimetableModel> lectures) {
    final sections = lectures.map((lecture) => lecture.section).toSet().toList()
      ..sort();

    final options = ['All Sections', ...sections];

    final currentSection = options.contains(selectedSection)
        ? selectedSection
        : 'All Sections';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          children: [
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

            const SizedBox(height: 15),

            DropdownButtonFormField<String>(
              key: ValueKey(currentSection),

              initialValue: currentSection,

              isExpanded: true,

              decoration: const InputDecoration(
                labelText: 'Student Section',

                prefixIcon: Icon(Icons.groups),

                border: OutlineInputBorder(),
              ),

              items: options.map((value) {
                return DropdownMenuItem(value: value, child: Text(value));
              }).toList(),

              onChanged: (value) {
                setState(() {
                  selectedSection = value ?? 'All Sections';

                  visibleLimit = 40;
                });
              },
            ),

            const SizedBox(height: 15),

            TextField(
              controller: searchController,

              onChanged: (_) {
                setState(() => visibleLimit = 40);
              },

              decoration: const InputDecoration(
                hintText: 'Search subject, teacher or classroom',

                prefixIcon: Icon(Icons.search),

                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // LECTURE CARD
  // ==========================================

  Widget lectureCard(TimetableModel lecture) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const CircleAvatar(child: Icon(Icons.menu_book)),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    lecture.subject,

                    style: const TextStyle(
                      fontSize: 18,

                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text('Teacher: ${lecture.teacher}'),

                  Text('Section: ${lecture.section}'),

                  Text('Room: ${lecture.room}'),

                  Text('${lecture.day} • ${lecture.timeRange}'),

                  const SizedBox(height: 6),

                  Text(
                    'Source page: ${lecture.page}',

                    style: TextStyle(
                      color: UiPalette.of(context).muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            if (draft != null)
              IconButton(
                tooltip: 'Edit Lecture',

                onPressed: busy ? null : () => editLecture(lecture),

                icon: const Icon(Icons.edit_outlined),
              ),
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

        title: const Text('Timetable Management'),
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),

          child: StreamBuilder<TimetableVersion?>(
            stream: activeStream,

            builder: (context, snapshot) {
              final active = snapshot.data;

              final current = draft ?? active?.draft;

              final lectures = current?.lectures ?? <TimetableModel>[];

              final sectionExists = lectures.any(
                (lecture) => lecture.section == selectedSection,
              );

              final filtered = controller.filterLectures(
                lectures: lectures,

                day: selectedDay,

                section: sectionExists ? selectedSection : 'All Sections',

                search: searchController.text,
              );

              final visible = filtered.take(visibleLimit).toList();

              return ListView(
                padding: const EdgeInsets.all(16),

                children: [
                  buildHeader(active),

                  if (snapshot.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator(),

                  if (snapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.all(12),

                      child: Text(
                        'Active timetable error: '
                        '${snapshot.error}',

                        style: TextStyle(color: UiPalette.of(context).error),
                      ),
                    ),

                  if (draft != null) ...[
                    const SizedBox(height: 15),

                    previewPanel(draft!),
                  ],

                  const SizedBox(height: 15),

                  versionHistory(active?.id),

                  const SizedBox(height: 15),

                  buildFilters(lectures),

                  const SizedBox(height: 20),

                  Text(
                    draft == null
                        ? 'Published Lecture Schedule'
                        : 'Preview Lecture Schedule',

                    style: TextStyle(
                      fontSize: 21,

                      fontWeight: FontWeight.bold,

                      color: primaryColor,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    'Showing ${visible.length} '
                    'of ${filtered.length} lecture entries',
                  ),

                  const SizedBox(height: 12),

                  if (visible.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(25),

                      child: Center(
                        child: Text('No lecture entries to display.'),
                      ),
                    ),

                  ...visible.map(lectureCard),

                  if (visible.length < filtered.length)
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          visibleLimit += 40;
                        });
                      },

                      child: const Text('Load More'),
                    ),

                  const SizedBox(height: 25),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
