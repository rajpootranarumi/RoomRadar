import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../controllers/classroom_controller.dart';
import '../../models/classroom_model.dart';
import '../../data/cs_room_catalog.dart';

// ==========================================
// CLASSROOM MANAGEMENT
// ==========================================

class ManageClassroomsScreen extends StatefulWidget {
  const ManageClassroomsScreen({super.key});

  @override
  State<ManageClassroomsScreen> createState() => _ManageClassroomsScreenState();
}

class _ManageClassroomsScreenState extends State<ManageClassroomsScreen> {
  final controller = ClassroomController();

  Color get primaryColor => UiPalette.of(context).primary;

  late final Stream<List<ClassroomModel>> roomStream;

  String search = '';

  @override
  void initState() {
    super.initState();

    roomStream = controller.repository.watchClassrooms();
  }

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

  // Import and configure existing classrooms.

  Future<void> importRooms() async {
    try {
      final count = await controller.importRooms();

      showMessage(
        'Classroom catalogue synchronized. '
        'New classrooms: $count. '
        'Missing equipment defaults processed.',
      );
    } catch (e) {
      showMessage(e.toString(), error: true);
    }
  }

  void openEditor([ClassroomModel? room]) {
    if (controller.isLoading.value) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ClassroomEditorScreen(room: room)),
    );
  }

  Color statusColor(String status) {
    switch (status) {
      case 'active':
        return UiPalette.of(context).success;
      case 'maintenance':
        return UiPalette.of(context).error;
      default:
        return UiPalette.of(context).warning;
    }
  }

  String statusLabel(String status) {
    switch (status) {
      case 'active':
        return 'Active';
      case 'maintenance':
        return 'Under Maintenance';
      default:
        return 'Unverified';
    }
  }

  String floorLabel(int? floor) {
    if (floor == null) return 'Floor not assigned';

    if (floor == 0) return 'Ground Floor';

    return 'Floor $floor';
  }

  // Classroom card without ListTile trailing overflow.

  Widget classroomCard(ClassroomModel room) {
    final color = statusColor(room.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            CircleAvatar(
              radius: 25,

              backgroundColor: primaryColor.withValues(alpha: 0.10),

              child: Icon(
                room.roomType == 'Computer Lab'
                    ? Icons.computer
                    : Icons.meeting_room,

                color: primaryColor,
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    room.roomNumber,

                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(room.buildingName ?? 'Building not assigned'),

                  Text(floorLabel(room.floor)),

                  Text(
                    '${room.roomType} • '
                    '${room.capacity == null ? 'Capacity unknown' : '${room.capacity} seats'}',
                  ),

                  const SizedBox(height: 10),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,

                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),

                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),

                          borderRadius: BorderRadius.circular(8),
                        ),

                        child: Text(
                          statusLabel(room.status),

                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      if (room.buildingId == null ||
                          room.floor == null ||
                          room.capacity == null ||
                          room.equipment.values.any((value) => value == null))
                        Text(
                          'Configuration incomplete',

                          style: TextStyle(
                            color: UiPalette.of(context).muted,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  Wrap(
                    spacing: 12,
                    runSpacing: 6,

                    children: [
                      equipmentIndicator(
                        'Projector',
                        Icons.cast,
                        room.equipment['projector'],
                      ),

                      equipmentIndicator(
                        'AC',
                        Icons.ac_unit,
                        room.equipment['airConditioning'],
                      ),

                      equipmentIndicator(
                        'Whiteboard',
                        Icons.dashboard_outlined,
                        room.equipment['whiteboard'],
                      ),

                      equipmentIndicator(
                        'Computers',
                        Icons.computer,
                        room.equipment['computers'],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            IconButton(
              tooltip: 'Edit Classroom',

              onPressed: () => openEditor(room),

              icon: Icon(Icons.edit_outlined, color: primaryColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget equipmentIndicator(String label, IconData icon, bool? available) {
    final color = available == null
        ? UiPalette.of(context).warning
        : available
        ? UiPalette.of(context).success
        : UiPalette.of(context).muted;

    final description = available == null
        ? 'Not verified'
        : available
        ? 'Available'
        : 'Not available';

    return Tooltip(
      message: '$label: $description',

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(icon, size: 16, color: color),

          const SizedBox(width: 4),

          Text(label, style: TextStyle(color: color, fontSize: 12)),
        ],
      ),
    );
  }

  // ==========================================
  // MAIN CLASSROOM DIRECTORY
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Classroom Management')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openEditor(),

        icon: const Icon(Icons.add),

        label: const Text('Add Classroom'),
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),

          child: StreamBuilder<List<ClassroomModel>>(
            stream: roomStream,

            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final allRooms = snapshot.data!;

              final query = search.trim().toLowerCase();

              final rooms = allRooms.where((room) {
                return room.roomNumber.toLowerCase().contains(query) ||
                    (room.buildingName ?? '').toLowerCase().contains(query);
              }).toList();

              final activeCount = allRooms
                  .where((room) => room.status == 'active')
                  .length;

              final maintenanceCount = allRooms
                  .where((room) => room.status == 'maintenance')
                  .length;

              final unverifiedCount = allRooms
                  .where((room) => room.status == 'unverified')
                  .length;

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 95),

                itemCount: rooms.length + 1,

                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),

                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [
                                const Text(
                                  'University Classroom Directory',

                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  '${CsRoomCatalog.rooms.length} '
                                  'rooms from Fall 2026 CS timetable.',
                                ),

                                const SizedBox(height: 15),

                                Obx(() {
                                  final loading = controller.isLoading.value;

                                  return Column(
                                    children: [
                                      if (loading) ...[
                                        const LinearProgressIndicator(),

                                        const SizedBox(height: 12),
                                      ],

                                      SizedBox(
                                        width: double.infinity,

                                        child: ElevatedButton.icon(
                                          onPressed: loading
                                              ? null
                                              : importRooms,

                                          icon: const Icon(
                                            Icons.cloud_download,
                                          ),

                                          label: Text(
                                            loading
                                                ? 'Synchronizing classrooms...'
                                                : 'Import / Configure CS Classrooms',
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 15),

                        Wrap(
                          spacing: 10,
                          runSpacing: 10,

                          children: [
                            Chip(label: Text('Total: ${allRooms.length}')),

                            Chip(
                              label: Text('Active: $activeCount'),

                              backgroundColor: UiPalette.of(context)
                                  .successTint,
                            ),

                            Chip(
                              label: Text('Maintenance: $maintenanceCount'),

                              backgroundColor: UiPalette.of(context).errorTint,
                            ),

                            Chip(
                              label: Text('Unverified: $unverifiedCount'),

                              backgroundColor: UiPalette.of(context)
                                  .warningTint,
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),

                        TextField(
                          onChanged: (value) {
                            setState(() => search = value);
                          },

                          decoration: const InputDecoration(
                            hintText: 'Search classroom or building',

                            prefixIcon: Icon(Icons.search),

                            border: OutlineInputBorder(),
                          ),
                        ),

                        const SizedBox(height: 18),

                        Text(
                          '${rooms.length} of '
                          '${allRooms.length} classrooms',

                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 14),

                        if (rooms.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(20),

                            child: Center(child: Text('No classrooms found.')),
                          ),
                      ],
                    );
                  }

                  return classroomCard(rooms[index - 1]);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

// ==========================================
// ADD / EDIT CLASSROOM
// ==========================================

class ClassroomEditorScreen extends StatefulWidget {
  final ClassroomModel? room;

  const ClassroomEditorScreen({super.key, this.room});

  @override
  State<ClassroomEditorScreen> createState() => _ClassroomEditorScreenState();
}

class _ClassroomEditorScreenState extends State<ClassroomEditorScreen> {
  final controller = ClassroomController();

  late final TextEditingController roomNumberController;

  late final TextEditingController capacityController;

  late final Stream<QuerySnapshot<Map<String, dynamic>>> buildingStream;

  String? buildingId;
  int? floor;

  late String roomType;
  late String status;

  late Map<String, bool?> equipment;

  @override
  void initState() {
    super.initState();

    final room = widget.room;

    roomNumberController = TextEditingController(text: room?.roomNumber ?? '');

    capacityController = TextEditingController(
      text: room?.capacity?.toString() ?? '',
    );

    buildingId = room?.buildingId;
    floor = room?.floor;

    roomType = room?.roomType ?? 'Lecture Room';

    status = room?.status ?? 'unverified';

    equipment = Map<String, bool?>.from(
      room?.equipment ?? ClassroomModel.unknownEquipment,
    );

    buildingStream = controller.repository.watchBuildings();
  }

  @override
  void dispose() {
    roomNumberController.dispose();
    capacityController.dispose();

    super.dispose();
  }

  // Save classroom.

  Future<void> save(
    QueryDocumentSnapshot<Map<String, dynamic>>? building,
  ) async {
    try {
      if (buildingId != null && building == null) {
        throw Exception('The selected building is unavailable.');
      }

      await controller.saveClassroom(
        existing: widget.room,

        roomNumber: roomNumberController.text,

        buildingId: building?.id,

        buildingName: building?.data()['name'] as String?,

        floor: building == null ? null : floor,

        floorCount: building?.data()['floorCount'] as int?,

        roomType: roomType,

        capacity: capacityController.text,

        equipment: Map<String, bool?>.from(equipment),

        status: status,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Classroom saved successfully',
            style: const TextStyle(color: Colors.white),
          ),

          backgroundColor: const Color(0xFF15803D),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString(),
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    }
  }

  // Apply confirmed university equipment defaults.

  void applyEquipmentDefaults() {
    if (roomNumberController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the classroom name first.')),
      );

      return;
    }

    setState(() {
      equipment = controller.repository.defaultEquipment(
        roomNumberController.text,
      );
    });
  }

  // Equipment dropdown.

  Widget equipmentSelector(String key, String label) {
    final currentValue = equipment[key] == null
        ? 'unknown'
        : equipment[key] == true
        ? 'yes'
        : 'no';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),

      child: DropdownButtonFormField<String>(
        key: ValueKey('$key-$currentValue'),

        initialValue: currentValue,

        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),

        items: const [
          DropdownMenuItem(value: 'unknown', child: Text('Not Verified')),

          DropdownMenuItem(value: 'yes', child: Text('Available')),

          DropdownMenuItem(value: 'no', child: Text('Not Available')),
        ],

        onChanged: (value) {
          if (controller.isLoading.value || value == null) {
            return;
          }

          setState(() {
            equipment[key] = value == 'unknown' ? null : value == 'yes';
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.room == null
              ? 'Add Classroom'
              : 'Edit ${widget.room!.roomNumber}',
        ),
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 750),

          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: buildingStream,

            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('${snapshot.error}'));
              }

              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final buildings = snapshot.data!.docs;

              QueryDocumentSnapshot<Map<String, dynamic>>? selected;

              for (final building in buildings) {
                if (building.id == buildingId) {
                  selected = building;
                  break;
                }
              }

              final currentBuilding = selected;

              final floorCount =
                  currentBuilding?.data()['floorCount'] as int? ?? 0;

              return ListView(
                padding: const EdgeInsets.all(20),

                children: [
                  TextField(
                    controller: roomNumberController,

                    readOnly: widget.room != null,

                    decoration: const InputDecoration(
                      labelText: 'Classroom Name',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    key: ValueKey(currentBuilding?.id),

                    initialValue: currentBuilding?.id ?? '',

                    isExpanded: true,

                    decoration: const InputDecoration(
                      labelText: 'Building (Optional)',
                      border: OutlineInputBorder(),
                    ),

                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Not Assigned'),
                      ),

                      ...buildings.map((building) {
                        return DropdownMenuItem(
                          value: building.id,

                          child: Text(
                            '${building.data()['name']}'
                            '${building.data()['isActive'] == true ? '' : ' (Inactive)'}',
                          ),
                        );
                      }),
                    ],

                    onChanged: (value) {
                      if (controller.isLoading.value) {
                        return;
                      }

                      setState(() {
                        buildingId = value == '' ? null : value;

                        floor = null;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<int>(
                    key: ValueKey('$buildingId-$floorCount'),

                    initialValue:
                        floor != null && floor! >= 0 && floor! < floorCount
                        ? floor
                        : -1,

                    decoration: const InputDecoration(
                      labelText: 'Floor (Optional)',
                      border: OutlineInputBorder(),
                    ),

                    items: [
                      const DropdownMenuItem(
                        value: -1,

                        child: Text('Not Assigned'),
                      ),

                      ...List.generate(
                        floorCount,
                        (index) => DropdownMenuItem(
                          value: index,

                          child: Text(
                            index == 0 ? 'Ground Floor' : 'Floor $index',
                          ),
                        ),
                      ),
                    ],

                    onChanged: currentBuilding == null
                        ? null
                        : (value) {
                            if (controller.isLoading.value) {
                              return;
                            }

                            setState(() {
                              floor = value == -1 ? null : value;
                            });
                          },
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    initialValue: roomType,

                    decoration: const InputDecoration(
                      labelText: 'Room Type',
                      border: OutlineInputBorder(),
                    ),

                    items: ClassroomController.roomTypes.map((type) {
                      return DropdownMenuItem(value: type, child: Text(type));
                    }).toList(),

                    onChanged: (value) {
                      if (value != null && !controller.isLoading.value) {
                        setState(() => roomType = value);
                      }
                    },
                  ),

                  const SizedBox(height: 16),

                  TextField(
                    controller: capacityController,

                    keyboardType: TextInputType.number,

                    decoration: const InputDecoration(
                      labelText: 'Seating Capacity',

                      hintText: 'Leave empty if unknown',

                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'Classroom Equipment',

                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 10),

                  Obx(
                    () => OutlinedButton.icon(
                      onPressed: controller.isLoading.value
                          ? null
                          : applyEquipmentDefaults,

                      icon: const Icon(Icons.settings),

                      label: const Text('Apply University Equipment Defaults'),
                    ),
                  ),

                  const SizedBox(height: 15),

                  equipmentSelector('projector', 'Projector'),

                  equipmentSelector('airConditioning', 'Air Conditioning'),

                  equipmentSelector('whiteboard', 'Whiteboard'),

                  equipmentSelector('computers', 'Computers'),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    initialValue: status,

                    decoration: const InputDecoration(
                      labelText: 'Operational Status',

                      border: OutlineInputBorder(),
                    ),

                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('Active')),

                      DropdownMenuItem(
                        value: 'maintenance',
                        child: Text('Under Maintenance'),
                      ),

                      DropdownMenuItem(
                        value: 'unverified',
                        child: Text('Unverified'),
                      ),
                    ],

                    onChanged: (value) {
                      if (value != null && !controller.isLoading.value) {
                        setState(() => status = value);
                      }
                    },
                  ),

                  const SizedBox(height: 10),

                  Text(
                    'Active means operational, not necessarily '
                    'free for a lecture. Availability will be '
                    'calculated from the timetable.',

                    style: TextStyle(color: UiPalette.of(context).muted),
                  ),

                  const SizedBox(height: 25),

                  Obx(
                    () => SizedBox(
                      height: 52,

                      child: ElevatedButton.icon(
                        onPressed: controller.isLoading.value
                            ? null
                            : () => save(currentBuilding),

                        icon: const Icon(Icons.save),

                        label: Text(
                          controller.isLoading.value
                              ? 'Saving...'
                              : 'Save Classroom',
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
