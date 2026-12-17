import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../controllers/reservation_controller.dart';
import '../../models/reservation_model.dart';
import '../../models/timetable_version.dart';

class ReservationRequestScreen extends StatefulWidget {
  const ReservationRequestScreen({super.key});

  @override
  State<ReservationRequestScreen> createState() =>
      _ReservationRequestScreenState();
}

class _ReservationRequestScreenState extends State<ReservationRequestScreen> {
  final controller = ReservationController();

  final subjectController = TextEditingController();
  final reasonController = TextEditingController();
  final capacityController = TextEditingController();

  Color get primaryColor => UiPalette.of(context).primary;
  Color get backgroundColor => UiPalette.of(context).background;

  late Future<TimetableVersion> timetableFuture;

  late DateTime selectedDate;

  TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0);

  TimeOfDay endTime = const TimeOfDay(hour: 10, minute: 0);

  String? selectedTeacher;
  String? selectedSection;

  ReservationPlan? searchedPlan;

  List<ReservationRoom> suitableRooms = [];

  ReservationRoom? selectedRoom;

  bool busy = false;

  @override
  void initState() {
    super.initState();

    timetableFuture = controller.loadTimetable();

    final now = campusTime(DateTime.now());

    selectedDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));

    while (selectedDate.weekday > 5) {
      selectedDate = selectedDate.add(const Duration(days: 1));
    }
  }

  @override
  void dispose() {
    subjectController.dispose();
    reasonController.dispose();
    capacityController.dispose();

    super.dispose();
  }

  // ==========================================
  // DISPLAY MESSAGE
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
  // INVALIDATE PREVIOUS SEARCH
  // ==========================================

  void changeForm(VoidCallback change) {
    setState(() {
      change();

      searchedPlan = null;

      suitableRooms = [];

      selectedRoom = null;
    });
  }

  void refreshTimetable() {
    if (busy) return;

    changeForm(() {
      selectedTeacher = null;
      selectedSection = null;

      timetableFuture = controller.loadTimetable();
    });
  }

  // ==========================================
  // SELECT RESERVATION DATE
  // ==========================================

  Future<void> chooseDate() async {
    final now = campusTime(DateTime.now());

    final today = DateTime(now.year, now.month, now.day);

    final lastDate = today.add(const Duration(days: 30));

    final initialDate =
        selectedDate.isBefore(today) || selectedDate.isAfter(lastDate)
        ? today
        : selectedDate;

    final date = await showDatePicker(
      context: context,

      initialDate: initialDate,

      firstDate: today,

      lastDate: lastDate,
    );

    if (date == null || !mounted) return;

    if (date.weekday > 5) {
      showMessage('Select Monday to Friday.', error: true);

      return;
    }

    changeForm(() {
      selectedDate = date;
    });
  }

  // ==========================================
  // SELECT RESERVATION TIME
  // ==========================================

  Future<void> chooseTime(bool isStart) async {
    final result = await showTimePicker(
      context: context,

      initialTime: isStart ? startTime : endTime,
    );

    if (result == null || !mounted) return;

    changeForm(() {
      if (isStart) {
        startTime = result;
      } else {
        endTime = result;
      }
    });
  }

  // Convert campus time into actual UTC timestamps.

  DateTime toUtc(TimeOfDay time) {
    return DateTime.utc(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      time.hour,
      time.minute,
    ).subtract(const Duration(hours: 5));
  }

  // ==========================================
  // CREATE RESERVATION PLAN
  // ==========================================

  ReservationPlan createPlan(TimetableVersion version) {
    final attendees = int.tryParse(capacityController.text.trim());

    if (selectedTeacher == null ||
        selectedSection == null ||
        attendees == null) {
      throw Exception('Select a teacher, section and number of students.');
    }

    final plan = ReservationPlan(
      versionId: version.id,

      subject: subjectController.text.trim(),

      teacher: selectedTeacher!,

      section: selectedSection!,

      reason: reasonController.text.trim(),

      attendees: attendees,

      startAt: toUtc(startTime),

      endAt: toUtc(endTime),
    );

    plan.validate();

    return plan;
  }

  // ==========================================
  // SEARCH FOR AVAILABLE CLASSROOMS
  // ==========================================

  Future<void> searchRooms(TimetableVersion version) async {
    if (busy) return;

    setState(() {
      busy = true;
      suitableRooms = [];
      selectedRoom = null;
      searchedPlan = null;
    });

    try {
      final plan = createPlan(version);

      final rooms = await controller.searchRooms(plan);

      if (!mounted) return;

      setState(() {
        searchedPlan = plan;
        suitableRooms = rooms;
      });

      showMessage('${rooms.length} suitable classrooms found.');
    } catch (e) {
      showMessage(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  // ==========================================
  // SUBMIT RESERVATION REQUEST
  // ==========================================

  Future<void> submitRequest() async {
    final plan = searchedPlan;

    final room = selectedRoom;

    if (plan == null || room == null || busy) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Confirm Reservation Request'),

          content: Text(
            'Subject: ${plan.subject}\n'
            'Teacher: ${plan.teacher}\n'
            'Section: ${plan.section}\n'
            'Classroom: ${room.name}\n'
            'Date: ${reservationDate(plan.startAt)}\n'
            'Time: ${reservationClock(plan.startAt)}'
            ' – ${reservationClock(plan.endAt)}\n\n'
            'Your request will remain pending '
            'until approved by an administrator.',
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),

              child: const Text('Cancel'),
            ),

            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),

              child: const Text('Submit Request'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted || busy) {
      return;
    }

    setState(() => busy = true);

    try {
      await controller.submitRequest(plan: plan, room: room);

      if (!mounted) return;

      changeForm(() {
        subjectController.clear();
        reasonController.clear();
        capacityController.clear();

        selectedTeacher = null;
        selectedSection = null;
      });

      showMessage(
        'Reservation request submitted successfully. '
        'Check My Reservations for its status.',
      );
    } catch (e) {
      showMessage(e.toString(), error: true);

      if (mounted) {
        changeForm(() {});
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  // ==========================================
  // REUSABLE DROPDOWN
  // ==========================================

  Widget selectionField({
    required String label,
    required String? value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    final effectiveValue = options.contains(value) ? value : null;

    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$effectiveValue'),

      initialValue: effectiveValue,

      isExpanded: true,

      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),

      items: options.map((item) {
        return DropdownMenuItem<String>(
          value: item,

          child: Text(item, overflow: TextOverflow.ellipsis),
        );
      }).toList(),

      onChanged: busy ? null : onChanged,
    );
  }

  // ==========================================
  // RESERVATION FORM
  // ==========================================

  Widget reservationForm(TimetableVersion version) {
    final teachers =
        version.draft.lectures
            .map((lecture) => lecture.teacher)
            .toSet()
            .toList()
          ..sort();

    final sections =
        version.draft.lectures
            .map((lecture) => lecture.section)
            .toSet()
            .toList()
          ..sort();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              'Makeup Lecture Details',

              style: TextStyle(
                color: primaryColor,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text('Active Semester: ${version.draft.semester}'),

            const SizedBox(height: 20),

            TextField(
              controller: subjectController,

              enabled: !busy,

              maxLength: 200,

              onChanged: (_) => changeForm(() {}),

              decoration: const InputDecoration(
                labelText: 'Subject',

                hintText: 'e.g. Mobile App Development',

                prefixIcon: Icon(Icons.menu_book),

                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            selectionField(
              label: 'Teacher',

              value: selectedTeacher,

              options: teachers,

              onChanged: (value) {
                changeForm(() {
                  selectedTeacher = value;
                });
              },
            ),

            const SizedBox(height: 15),

            selectionField(
              label: 'Student Section',

              value: selectedSection,

              options: sections,

              onChanged: (value) {
                changeForm(() {
                  selectedSection = value;
                });
              },
            ),

            const SizedBox(height: 15),

            TextField(
              controller: capacityController,

              enabled: !busy,

              keyboardType: TextInputType.number,

              onChanged: (_) => changeForm(() {}),

              decoration: const InputDecoration(
                labelText: 'Number of Students',

                prefixIcon: Icon(Icons.groups),

                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              controller: reasonController,

              enabled: !busy,

              maxLength: 1000,

              maxLines: 3,

              onChanged: (_) => changeForm(() {}),

              decoration: const InputDecoration(
                labelText: 'Reason for Makeup Lecture',

                prefixIcon: Icon(Icons.edit_note),

                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              'Preferred Date and Time (PKT)',

              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: busy ? null : chooseDate,

              icon: const Icon(Icons.calendar_month),

              label: Text(
                '${selectedDate.day}/'
                '${selectedDate.month}/'
                '${selectedDate.year}',
              ),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 10,
              runSpacing: 10,

              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : () => chooseTime(true),

                  icon: const Icon(Icons.schedule),

                  label: Text('From: ${startTime.format(context)}'),
                ),

                OutlinedButton.icon(
                  onPressed: busy ? null : () => chooseTime(false),

                  icon: const Icon(Icons.schedule),

                  label: Text('To: ${endTime.format(context)}'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            if (busy) const LinearProgressIndicator(),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              height: 50,

              child: ElevatedButton.icon(
                onPressed: busy ? null : () => searchRooms(version),

                icon: const Icon(Icons.search),

                label: const Text('Find Suitable Classrooms'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // AVAILABLE CLASSROOM CARD
  // ==========================================

  Widget roomCard(ReservationRoom room, int index) {
    final selected = selectedRoom?.id == room.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),

      child: ListTile(
        contentPadding: const EdgeInsets.all(16),

        leading: CircleAvatar(
          child: Icon(selected ? Icons.check_circle : Icons.meeting_room),
        ),

        title: Text(
          room.name,

          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),

        subtitle: Text(
          '${room.capacity} seats\n'
          '${room.buildingName ?? 'Building not assigned'}'
          '${index == 0 ? '\nBest capacity match' : ''}',
        ),

        isThreeLine: true,

        trailing: selected
            ? Icon(Icons.check_circle, color: UiPalette.of(context).success)
            : const Icon(Icons.radio_button_unchecked),

        selected: selected,

        onTap: busy
            ? null
            : () {
                setState(() {
                  selectedRoom = room;
                });
              },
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

        title: const Text('Makeup Lecture Request'),

        actions: [
          IconButton(
            tooltip: 'Refresh Timetable',

            onPressed: busy ? null : refreshTimetable,

            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: FutureBuilder<TimetableVersion>(
        future: timetableFuture,

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),

                child: Text(
                  'Unable to load timetable.\n'
                  '${snapshot.error}',

                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final version = snapshot.data;

          if (version == null) {
            return const Center(child: Text('No active timetable.'));
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),

              child: ListView(
                padding: const EdgeInsets.all(16),

                children: [
                  reservationForm(version),

                  const SizedBox(height: 18),

                  if (searchedPlan != null) ...[
                    Text(
                      '${suitableRooms.length} Suitable Classrooms',

                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),

                    const SizedBox(height: 10),

                    const Text(
                      'These classrooms are free according '
                      'to the published timetable. '
                      'Final availability requires approval.',
                    ),

                    const SizedBox(height: 15),

                    if (suitableRooms.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),

                        child: Text(
                          'No suitable classrooms found. '
                          'Try another date, time or capacity.',
                        ),
                      ),

                    for (int index = 0; index < suitableRooms.length; index++)
                      roomCard(suitableRooms[index], index),

                    const SizedBox(height: 15),

                    SizedBox(
                      height: 50,

                      child: ElevatedButton.icon(
                        onPressed: selectedRoom == null || busy
                            ? null
                            : submitRequest,

                        icon: const Icon(Icons.send),

                        label: const Text('Submit Reservation Request'),
                      ),
                    ),
                  ],

                  const SizedBox(height: 25),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
