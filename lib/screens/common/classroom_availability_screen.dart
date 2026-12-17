import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../controllers/availability_controller.dart';

import '../../models/availability_model.dart';
import '../../models/confirmed_booking.dart';
import '../../models/timetable_model.dart';
import '../../models/timetable_version.dart';

import '../../repositories/booking_schedule_repository.dart';

class ClassroomAvailabilityScreen extends StatefulWidget {
  const ClassroomAvailabilityScreen({super.key});

  @override
  State<ClassroomAvailabilityScreen> createState() =>
      _ClassroomAvailabilityScreenState();
}

class _ClassroomAvailabilityScreenState
    extends State<ClassroomAvailabilityScreen> {
  final controller = AvailabilityController();

  late final Stream<AvailabilityFeed<String?>> activeStream;

  @override
  void initState() {
    super.initState();

    activeStream = controller.repository.watchActiveId();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: AppBar(
        backgroundColor: UiPalette.of(context).primary,
        foregroundColor: UiPalette.of(context).onPrimary,

        title: const Text('Intelligent Classroom Finder'),
      ),

      body: StreamBuilder<AvailabilityFeed<String?>>(
        stream: activeStream,

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Unable to load timetable.\n'
                '${snapshot.error}',
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final feed = snapshot.data!;

          final versionId = feed.data;

          if (versionId == null) {
            return Center(
              child: Text(
                feed.fresh
                    ? 'No active timetable has been published.'
                    : 'Waiting for timetable information.',
              ),
            );
          }

          return _AvailabilityContent(
            key: ValueKey(versionId),

            controller: controller,

            versionId: versionId,

            pointerFresh: feed.fresh,
          );
        },
      ),
    );
  }
}

class _AvailabilityContent extends StatefulWidget {
  final AvailabilityController controller;

  final String versionId;

  final bool pointerFresh;

  const _AvailabilityContent({
    super.key,
    required this.controller,
    required this.versionId,
    required this.pointerFresh,
  });

  @override
  State<_AvailabilityContent> createState() => _AvailabilityContentState();
}

class _AvailabilityContentState extends State<_AvailabilityContent> {
  Color get primaryColor => UiPalette.of(context).primary;

  final bookingRepository = BookingScheduleRepository.instance;

  final searchController = TextEditingController();

  final capacityController = TextEditingController();

  late final Stream<AvailabilityFeed<TimetableVersion?>> versionStream;

  late final Stream<AvailabilityFeed<List<AvailabilityRoom>>> roomStream;

  late final Stream<AvailabilityFeed<List<AvailabilityBuilding>>>
  buildingStream;

  late Stream<AvailabilityFeed<List<ConfirmedBooking>>> bookingStream;

  late DateTime selectedDate;

  late DateTime clock;

  late String loadedDateKey;

  late Timer timer;

  bool nowMode = false;

  int start = 510;

  int end = 595;

  String selectedBuilding = 'all';

  String selectedFloor = 'all';

  String selectedStatus = 'all';

  final Set<String> requiredEquipment = {};

  AvailabilityController get controller => widget.controller;

  DateTime dateOnly(DateTime value) {
    return DateTime.utc(value.year, value.month, value.day);
  }

  DateTime get effectiveDate {
    return nowMode ? dateOnly(clock) : selectedDate;
  }

  @override
  void initState() {
    super.initState();

    clock = controller.campusNow;

    selectedDate = dateOnly(clock);

    while (selectedDate.weekday > 5) {
      selectedDate = selectedDate.add(const Duration(days: 1));
    }

    versionStream = controller.repository.watchVersion(widget.versionId);

    roomStream = controller.repository.watchRooms();

    buildingStream = controller.repository.watchBuildings();

    loadedDateKey = bookingDateKey(effectiveDate);

    bookingStream = bookingRepository.watchBookings(effectiveDate);

    // Automatically refresh current-time availability.
    // Also change the booking document when midnight passes.

    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || !nowMode) return;

      setState(() {
        clock = controller.campusNow;

        syncBookingDate();
      });
    });
  }

  void syncBookingDate() {
    final dateKey = bookingDateKey(effectiveDate);

    if (dateKey == loadedDateKey) return;

    loadedDateKey = dateKey;

    bookingStream = bookingRepository.watchBookings(effectiveDate);
  }

  @override
  void dispose() {
    timer.cancel();

    searchController.dispose();

    capacityController.dispose();

    super.dispose();
  }

  // ==========================================
  // DATE AND TIME SELECTION
  // ==========================================

  Future<void> selectDate() async {
    final today = dateOnly(controller.campusNow);

    final lastDate = today.add(const Duration(days: 30));

    final initialDate =
        selectedDate.isBefore(today) || selectedDate.isAfter(lastDate)
        ? today
        : selectedDate;

    final result = await showDatePicker(
      context: context,

      initialDate: initialDate,

      firstDate: today,

      lastDate: lastDate,
    );

    if (result == null || !mounted) return;

    setState(() {
      selectedDate = dateOnly(result);

      syncBookingDate();
    });
  }

  Future<void> selectTime(bool isStart) async {
    final value = isStart ? start : end;

    final result = await showTimePicker(
      context: context,

      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
    );

    if (result == null || !mounted) return;

    setState(() {
      final minutes = result.hour * 60 + result.minute;

      if (isStart) {
        start = minutes;
      } else {
        end = minutes;
      }
    });
  }

  Color statusColor(AvailabilityStatus status) {
    switch (status) {
      case AvailabilityStatus.free:
        return UiPalette.of(context).success;

      case AvailabilityStatus.occupied:
        return UiPalette.of(context).error;

      case AvailabilityStatus.reserved:
        return UiPalette.of(context).secondary;

      case AvailabilityStatus.maintenance:
        return UiPalette.of(context).warning;

      case AvailabilityStatus.unverified:
        return UiPalette.of(context).warning;

      case AvailabilityStatus.inactiveBuilding:
        return UiPalette.of(context).muted;

      case AvailabilityStatus.unknown:
        return UiPalette.of(context).muted;
    }
  }

  Widget heading(String text) {
    return Text(
      text,

      style: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.bold,
        color: primaryColor,
      ),
    );
  }

  // ==========================================
  // DATE AND TIME PANEL
  // ==========================================

  Widget timePanel() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            heading('Select Availability Date and Time'),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,

              title: const Text('Check Availability Now'),

              subtitle: const Text('Live classroom status using Pakistan time'),

              value: nowMode,

              onChanged: (value) {
                setState(() {
                  nowMode = value;

                  clock = controller.campusNow;

                  syncBookingDate();
                });
              },
            ),

            if (!nowMode) ...[
              const SizedBox(height: 10),

              OutlinedButton.icon(
                onPressed: selectDate,

                icon: const Icon(Icons.calendar_month),

                label: Text(bookingDateKey(selectedDate)),
              ),

              const SizedBox(height: 12),

              Wrap(
                spacing: 10,
                runSpacing: 10,

                children: [
                  OutlinedButton.icon(
                    onPressed: () => selectTime(true),

                    icon: const Icon(Icons.schedule),

                    label: Text(
                      'From: '
                      '${TimetableModel.formatTime(start)}',
                    ),
                  ),

                  OutlinedButton.icon(
                    onPressed: () => selectTime(false),

                    icon: const Icon(Icons.schedule),

                    label: Text(
                      'To: '
                      '${TimetableModel.formatTime(end)}',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // AVAILABILITY STATISTICS
  // ==========================================

  Widget statistics(List<RoomAvailability> results) {
    int count(AvailabilityStatus status) {
      return results.where((item) => item.status == status).length;
    }

    Widget item(String title, int value) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            '$value',

            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: UiPalette.of(context).onPrimary,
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

    return Card(
      color: primaryColor,

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Wrap(
          spacing: 25,
          runSpacing: 18,

          children: [
            item('Total Rooms', results.length),

            item('Free', count(AvailabilityStatus.free)),

            item('Occupied', count(AvailabilityStatus.occupied)),

            item('Reserved', count(AvailabilityStatus.reserved)),

            item('Maintenance', count(AvailabilityStatus.maintenance)),

            item('Unverified', count(AvailabilityStatus.unverified)),

            item('Unknown', count(AvailabilityStatus.unknown)),

            item(
              'Inactive Building',
              count(AvailabilityStatus.inactiveBuilding),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // REUSABLE FILTER DROPDOWN
  // ==========================================

  Widget dropdown({
    required String label,
    required String value,
    required Map<String, String> options,
    required ValueChanged<String> onChanged,
  }) {
    final effectiveValue = options.containsKey(value) ? value : 'all';

    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$effectiveValue'),

      initialValue: effectiveValue,

      isExpanded: true,

      decoration: InputDecoration(
        labelText: label,

        border: const OutlineInputBorder(),
      ),

      items: options.entries.map((entry) {
        return DropdownMenuItem<String>(
          value: entry.key,

          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        );
      }).toList(),

      onChanged: (value) {
        if (value != null) {
          onChanged(value);
        }
      },
    );
  }

  // ==========================================
  // CLASSROOM SEARCH FILTERS
  // ==========================================

  Widget filterPanel(
    List<AvailabilityRoom> rooms,
    List<AvailabilityBuilding> buildings,
  ) {
    final buildingOptions = <String, String>{
      'all': 'All Buildings',

      'unassigned': 'Building Not Assigned',

      for (final building in buildings) building.id: building.name,
    };

    final floors =
        rooms
            .where((room) => room.floor != null)
            .map((room) => room.floor!)
            .toSet()
            .toList()
          ..sort();

    final floorOptions = <String, String>{
      'all': 'All Floors',

      'unassigned': 'Floor Not Assigned',

      for (final floor in floors)
        floor.toString(): floor == 0 ? 'Ground Floor' : 'Floor $floor',
    };

    final statusOptions = <String, String>{
      'all': 'All Availability Statuses',

      for (final status in AvailabilityStatus.values) status.name: status.label,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            heading('Find Suitable Classrooms'),

            const SizedBox(height: 15),

            TextField(
              controller: searchController,

              onChanged: (_) => setState(() {}),

              decoration: const InputDecoration(
                hintText: 'Search classroom or building',

                prefixIcon: Icon(Icons.search),

                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            dropdown(
              label: 'Building',

              value: selectedBuilding,

              options: buildingOptions,

              onChanged: (value) {
                setState(() {
                  selectedBuilding = value;
                });
              },
            ),

            const SizedBox(height: 12),

            dropdown(
              label: 'Floor',

              value: selectedFloor,

              options: floorOptions,

              onChanged: (value) {
                setState(() {
                  selectedFloor = value;
                });
              },
            ),

            const SizedBox(height: 12),

            TextField(
              controller: capacityController,

              keyboardType: TextInputType.number,

              onChanged: (_) => setState(() {}),

              decoration: const InputDecoration(
                labelText: 'Minimum Seating Capacity',

                prefixIcon: Icon(Icons.groups),

                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            dropdown(
              label: 'Availability Status',

              value: selectedStatus,

              options: statusOptions,

              onChanged: (value) {
                setState(() {
                  selectedStatus = value;
                });
              },
            ),

            const SizedBox(height: 15),

            const Text(
              'Required Equipment',

              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: AvailabilityController.equipmentLabels.entries.map((
                entry,
              ) {
                return FilterChip(
                  label: Text(entry.value),

                  selected: requiredEquipment.contains(entry.key),

                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        requiredEquipment.add(entry.key);
                      } else {
                        requiredEquipment.remove(entry.key);
                      }
                    });
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 15),

            Wrap(
              spacing: 10,
              runSpacing: 10,

              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      selectedStatus = AvailabilityStatus.free.name;
                    });
                  },

                  icon: const Icon(Icons.search),

                  label: const Text('Show Free Rooms'),
                ),

                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      searchController.clear();

                      capacityController.clear();

                      selectedBuilding = 'all';

                      selectedFloor = 'all';

                      selectedStatus = 'all';

                      requiredEquipment.clear();
                    });
                  },

                  icon: const Icon(Icons.restart_alt),

                  label: const Text('Reset Filters'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // CLASSROOM RESULT CARD
  // ==========================================

  Widget roomCard(RoomAvailability result, bool fresh) {
    final room = result.room;

    final color = statusColor(result.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,

              leading: CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),

                child: Icon(
                  result.status == AvailabilityStatus.reserved
                      ? Icons.event_busy
                      : Icons.meeting_room,

                  color: color,
                ),
              ),

              title: Text(
                room.roomNumber,

                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              subtitle: Text(
                result.status.label,

                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ),

            Text(room.roomType),

            Text(room.buildingName ?? 'Building not assigned'),

            Text(room.floorLabel),

            Text(
              room.capacity == null
                  ? 'Capacity unknown'
                  : '${room.capacity} seats',
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 6,

              children: AvailabilityController.equipmentLabels.entries.map((
                entry,
              ) {
                final value = room.equipment[entry.key];

                return Chip(
                  avatar: Icon(
                    value == true
                        ? Icons.check_circle
                        : value == false
                        ? Icons.cancel_outlined
                        : Icons.help_outline,

                    size: 18,

                    color: value == true
                        ? UiPalette.of(context).success
                        : UiPalette.of(context).muted,
                  ),

                  label: Text(entry.value),
                );
              }).toList(),
            ),

            const SizedBox(height: 10),

            Text(result.reason, style: TextStyle(color: color)),

            // Display regular lecture conflicts.
            if (fresh && result.conflicts.isNotEmpty) ...[
              const Divider(),

              const Text(
                'Regular Scheduled Lectures',

                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              for (final lecture in result.conflicts.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),

                  child: Text(
                    '${lecture.subject}\n'
                    'Teacher: ${lecture.teacher}\n'
                    'Section: ${lecture.section}\n'
                    '${lecture.timeRange}',
                  ),
                ),
            ],

            // Display confirmed makeup reservations.
            if (fresh && result.bookings.isNotEmpty) ...[
              const Divider(),

              Text(
                'Confirmed Makeup Reservations',

                style: TextStyle(
                  color: UiPalette.of(context).secondary,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              for (final booking in result.bookings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),

                  child: Text(
                    'Teacher: ${booking.teacher}\n'
                    'Section: ${booking.section}\n'
                    'Time: ${booking.timeRange}',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DISPLAY RESULTS
  // ==========================================

  Widget buildResults({
    required TimetableVersion version,
    required List<AvailabilityRoom> rooms,
    required List<AvailabilityBuilding> buildings,
    required List<ConfirmedBooking> bookings,
    required bool fresh,
  }) {
    final date = effectiveDate;

    final weekday = date.weekday;

    final day = weekday <= 5 ? TimetableModel.weekdays[weekday - 1] : null;

    final nowMinutes = clock.hour * 60 + clock.minute;

    final requestedStart = nowMode ? nowMinutes : start;

    final requestedEnd = nowMode ? nowMinutes + 1 : end;

    final validTime = day != null && requestedEnd > requestedStart;

    final capacityText = capacityController.text.trim();

    final capacity = capacityText.isEmpty ? 0 : int.tryParse(capacityText);

    final validCapacity = capacity != null && capacity >= 0 && capacity <= 1000;

    final results = validTime
        ? controller.calculateAvailability(
            rooms: rooms,

            buildings: buildings,

            version: version,

            bookings: bookings,

            day: day!,

            start: requestedStart,

            end: requestedEnd,

            fresh: fresh,
          )
        : <RoomAvailability>[];

    final effectiveBuilding =
        selectedBuilding == 'unassigned' ||
            buildings.any((building) => building.id == selectedBuilding)
        ? selectedBuilding
        : 'all';

    final effectiveFloor =
        selectedFloor == 'unassigned' ||
            rooms.any((room) => room.floor?.toString() == selectedFloor)
        ? selectedFloor
        : 'all';

    final filtered = validCapacity
        ? controller.filterRooms(
            rooms: results,

            search: searchController.text,

            buildingId: effectiveBuilding,

            floor: effectiveFloor,

            minimumCapacity: capacity!,

            requiredEquipment: requiredEquipment,

            selectedStatus: selectedStatus == 'all'
                ? null
                : AvailabilityStatus.values.byName(selectedStatus),
          )
        : <RoomAvailability>[];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),

        child: ListView.builder(
          padding: const EdgeInsets.all(16),

          itemCount: filtered.length + 1,

          itemBuilder: (context, index) {
            if (index > 0) {
              return roomCard(filtered[index - 1], fresh);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                heading(
                  'Active Semester: '
                  '${version.draft.semester}',
                ),

                Text('Timetable: ${version.draft.source}'),

                const SizedBox(height: 10),

                const Text(
                  'Availability includes regular lectures '
                  'and approved makeup reservations. '
                  'Physical occupancy, holidays and '
                  'unpublished departmental schedules '
                  'are not verified.',
                ),

                const SizedBox(height: 15),

                timePanel(),

                const SizedBox(height: 12),

                if (!fresh)
                  Padding(
                    padding: EdgeInsets.all(10),

                    child: Text(
                      'Scheduling data is not yet '
                      'server-confirmed. Free room '
                      'recommendations are unavailable.',

                      style: TextStyle(color: UiPalette.of(context).warning),
                    ),
                  ),

                if (validTime) ...[
                  Text(
                    '$day • ${bookingDateKey(date)}',

                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),

                  Text(
                    nowMode
                        ? '${TimetableModel.formatTime(requestedStart)} PKT'
                        : '${TimetableModel.formatTime(requestedStart)}'
                              ' – '
                              '${TimetableModel.formatTime(requestedEnd)} PKT',
                  ),

                  const SizedBox(height: 10),

                  statistics(results),
                ] else
                  Padding(
                    padding: const EdgeInsets.all(15),

                    child: Text(
                      day == null
                          ? 'Weekend availability is not covered.'
                          : 'End time must be after start time.',

                      style: TextStyle(color: UiPalette.of(context).error),
                    ),
                  ),

                const SizedBox(height: 15),

                filterPanel(rooms, buildings),

                const SizedBox(height: 18),

                if (!validCapacity)
                  Text(
                    'Enter a capacity between 0 and 1000.',

                    style: TextStyle(color: UiPalette.of(context).error),
                  ),

                heading('${filtered.length} Matching Classrooms'),

                const SizedBox(height: 12),

                if (filtered.isEmpty && validTime && validCapacity)
                  const Padding(
                    padding: EdgeInsets.all(20),

                    child: Center(
                      child: Text('No classrooms match your filters.'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ==========================================
  // LOADING AND ERROR STATES
  // ==========================================

  Widget loading() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget errorMessage(Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Text(
          'Unable to calculate classroom availability.\n'
          '$error',

          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  // ==========================================
  // REAL-TIME FIRESTORE LISTENERS
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AvailabilityFeed<TimetableVersion?>>(
      stream: versionStream,

      builder: (context, versionSnapshot) {
        if (versionSnapshot.hasError) {
          return errorMessage(versionSnapshot.error);
        }

        if (!versionSnapshot.hasData) {
          return loading();
        }

        final versionFeed = versionSnapshot.data!;

        final version = versionFeed.data;

        if (version == null) {
          return errorMessage('No active timetable version found.');
        }

        return StreamBuilder<AvailabilityFeed<List<AvailabilityRoom>>>(
          stream: roomStream,

          builder: (context, roomSnapshot) {
            if (roomSnapshot.hasError) {
              return errorMessage(roomSnapshot.error);
            }

            if (!roomSnapshot.hasData) {
              return loading();
            }

            final roomFeed = roomSnapshot.data!;

            return StreamBuilder<AvailabilityFeed<List<AvailabilityBuilding>>>(
              stream: buildingStream,

              builder: (context, buildingSnapshot) {
                if (buildingSnapshot.hasError) {
                  return errorMessage(buildingSnapshot.error);
                }

                if (!buildingSnapshot.hasData) {
                  return loading();
                }

                final buildingFeed = buildingSnapshot.data!;

                return StreamBuilder<AvailabilityFeed<List<ConfirmedBooking>>>(
                  key: ValueKey(loadedDateKey),

                  stream: bookingStream,

                  builder: (context, bookingSnapshot) {
                    if (bookingSnapshot.hasError) {
                      return errorMessage(bookingSnapshot.error);
                    }

                    if (!bookingSnapshot.hasData) {
                      return loading();
                    }

                    final bookingFeed = bookingSnapshot.data!;

                    return buildResults(
                      version: version,

                      rooms: roomFeed.data,

                      buildings: buildingFeed.data,

                      bookings: bookingFeed.data,

                      fresh:
                          widget.pointerFresh &&
                          versionFeed.fresh &&
                          roomFeed.fresh &&
                          buildingFeed.fresh &&
                          bookingFeed.fresh,
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
