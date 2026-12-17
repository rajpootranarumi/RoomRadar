import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/classroom_model.dart';
import '../../repositories/classroom_repository.dart';
import '../../controllers/bulk_classroom_controller.dart';

class BulkClassroomScreen extends StatefulWidget {
  const BulkClassroomScreen({super.key});

  @override
  State<BulkClassroomScreen> createState() => _BulkClassroomScreenState();
}

class _BulkClassroomScreenState extends State<BulkClassroomScreen> {
  final controller = BulkClassroomController();

  final repository = ClassroomRepository.instance;

  Color get primaryColor => UiPalette.of(context).primary;

  late final Stream<List<ClassroomModel>> roomStream;

  late final Stream<QuerySnapshot<Map<String, dynamic>>> buildingStream;

  final Set<String> selectedRooms = {};

  String search = '';

  String? buildingId;
  int? selectedFloor;
  String? selectedStatus;

  bool busy = false;

  final Map<String, String> equipmentOptions = {
    'projector': 'keep',
    'airConditioning': 'keep',
    'whiteboard': 'keep',
    'computers': 'keep',
  };

  @override
  void initState() {
    super.initState();

    roomStream = repository.watchClassrooms();
    buildingStream = repository.watchBuildings();
  }

  // ==========================================
  // SHOW MESSAGES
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
  // SELECT ALL VISIBLE CLASSROOMS
  // ==========================================

  void selectAll(List<ClassroomModel> rooms) {
    setState(() {
      selectedRooms.addAll(rooms.map((room) => room.id));
    });
  }

  // ==========================================
  // APPLY BULK UPDATE
  // ==========================================

  Future<void> applyChanges(List<ClassroomModel> allRooms) async {
    if (busy) return;

    final rooms = allRooms
        .where((room) => selectedRooms.contains(room.id))
        .toList();

    if (rooms.isEmpty) {
      showMessage('Please select classrooms first.', error: true);
      return;
    }

    if (buildingId != null && selectedFloor == null) {
      showMessage('Please select a floor.', error: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Confirm Bulk Update'),
          content: Text(
            'Apply the selected changes to '
            '${rooms.length} classrooms?\n\n'
            'This includes selected classrooms '
            'hidden by the search filter.\n\n'
            'Only verified equipment and location '
            'information should be applied.\n\n'
            'Existing seating capacities will be preserved.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Apply Changes'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      busy = true;
    });

    try {
      final result = await controller.updateClassrooms(
        rooms: rooms,
        buildingId: buildingId,
        floor: selectedFloor,
        equipmentOptions: Map<String, String>.from(equipmentOptions),
        status: selectedStatus,
      );

      if (!mounted) return;

      setState(() {
        selectedRooms.removeAll(result.successfulIds);
      });

      if (result.failures.isEmpty) {
        showMessage(
          '${result.successfulIds.length} classrooms '
          'updated successfully.',
        );
      } else {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text('Bulk Update Result'),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Text(
                    'Successful: '
                    '${result.successfulIds.length}\n'
                    'Failed: ${result.failures.length}\n\n'
                    '${result.failures.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n\n')}',
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      }
    } catch (e) {
      showMessage(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  // ==========================================
  // EQUIPMENT CONFIGURATION
  // ==========================================

  Widget equipmentSelector(String key, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: equipmentOptions[key],

        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.settings),
        ),

        items: const [
          DropdownMenuItem(value: 'keep', child: Text('Keep Existing Value')),
          DropdownMenuItem(value: 'yes', child: Text('Available')),
          DropdownMenuItem(value: 'no', child: Text('Not Available')),
          DropdownMenuItem(value: 'unknown', child: Text('Not Verified')),
        ],

        onChanged: busy
            ? null
            : (value) {
                if (value != null) {
                  setState(() {
                    equipmentOptions[key] = value;
                  });
                }
              },
      ),
    );
  }

  // ==========================================
  // BUILDING AND FLOOR SELECTION
  // ==========================================

  Widget locationConfiguration() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: buildingStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Unable to load buildings: ${snapshot.error}');
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final buildings = snapshot.data!.docs
            .where((building) => building.data()['isActive'] == true)
            .toList();

        int floorCount = 0;

        for (final building in buildings) {
          if (building.id == buildingId) {
            floorCount = building.data()['floorCount'] as int;
            break;
          }
        }

        final validBuilding = buildings.any(
          (building) => building.id == buildingId,
        );

        return Column(
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey('building-$validBuilding'),
              initialValue: validBuilding ? buildingId! : '',
              isExpanded: true,

              decoration: const InputDecoration(
                labelText: 'Building',
                prefixIcon: Icon(Icons.apartment),
                border: OutlineInputBorder(),
              ),

              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Keep Existing Location'),
                ),

                ...buildings.map((building) {
                  return DropdownMenuItem(
                    value: building.id,
                    child: Text(building.data()['name'].toString()),
                  );
                }),
              ],

              onChanged: busy
                  ? null
                  : (value) {
                      setState(() {
                        buildingId = value == '' ? null : value;

                        selectedFloor = null;
                      });
                    },
            ),

            const SizedBox(height: 15),

            if (validBuilding)
              DropdownButtonFormField<int>(
                key: ValueKey('$buildingId-$floorCount'),

                initialValue:
                    selectedFloor != null && selectedFloor! < floorCount
                    ? selectedFloor
                    : null,

                decoration: const InputDecoration(
                  labelText: 'Floor',
                  prefixIcon: Icon(Icons.layers),
                  border: OutlineInputBorder(),
                ),

                items: List.generate(floorCount, (index) {
                  return DropdownMenuItem(
                    value: index,
                    child: Text(index == 0 ? 'Ground Floor' : 'Floor $index'),
                  );
                }),

                onChanged: busy
                    ? null
                    : (value) {
                        setState(() {
                          selectedFloor = value;
                        });
                      },
              ),
          ],
        );
      },
    );
  }

  // ==========================================
  // SECTION TITLE
  // ==========================================

  Widget sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 15),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.bold,
          color: primaryColor,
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
      appBar: AppBar(title: const Text('Bulk Classroom Configuration')),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),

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

              final filteredRooms = allRooms.where((room) {
                return room.roomNumber.toLowerCase().contains(query) ||
                    (room.buildingName ?? '').toLowerCase().contains(query);
              }).toList();

              final selectionCount = allRooms
                  .where((room) => selectedRooms.contains(room.id))
                  .length;

              return ListView(
                padding: const EdgeInsets.all(18),

                children: [
                  // HEADER

                  Card(
                    color: primaryColor,
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.settings_suggest,
                            size: 38,
                            color: UiPalette.of(context).onPrimary,
                          ),

                          const SizedBox(height: 12),

                          Text(
                            'Configure Multiple Classrooms',
                            style: TextStyle(
                              color: UiPalette.of(context).onPrimary,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 10),

                          Text(
                            '${allRooms.length} registered '
                            'classrooms',
                            style: TextStyle(
                              color: UiPalette.of(context).onPrimary
                                  .withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // SELECT CLASSROOMS
                  sectionTitle('1. Select Classrooms'),

                  TextField(
                    enabled: !busy,
                    onChanged: (value) {
                      setState(() => search = value);
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search classroom or building',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 10,
                    runSpacing: 10,

                    children: [
                      OutlinedButton.icon(
                        onPressed: busy ? null : () => selectAll(filteredRooms),

                        icon: const Icon(Icons.select_all),

                        label: const Text('Select All Visible'),
                      ),

                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () {
                                setState(() {
                                  selectedRooms.clear();
                                });
                              },

                        icon: const Icon(Icons.clear),

                        label: const Text('Clear Selection'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Text(
                    '$selectionCount classrooms selected',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Card(
                    child: SizedBox(
                      height: 340,

                      child: filteredRooms.isEmpty
                          ? const Center(child: Text('No classrooms found.'))
                          : ListView.builder(
                              itemCount: filteredRooms.length,

                              itemBuilder: (context, index) {
                                final room = filteredRooms[index];

                                return CheckboxListTile(
                                  title: Text(
                                    room.roomNumber,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),

                                  subtitle: Text(
                                    '${room.buildingName ?? 'Building not assigned'}'
                                    ' • '
                                    '${room.capacity == null ? 'Unknown capacity' : '${room.capacity} seats'}',
                                  ),

                                  value: selectedRooms.contains(room.id),

                                  onChanged: busy
                                      ? null
                                      : (value) {
                                          setState(() {
                                            if (value == true) {
                                              selectedRooms.add(room.id);
                                            } else {
                                              selectedRooms.remove(room.id);
                                            }
                                          });
                                        },
                                );
                              },
                            ),
                    ),
                  ),

                  // LOCATION
                  sectionTitle('2. Assign Building and Floor'),

                  locationConfiguration(),

                  // EQUIPMENT
                  sectionTitle('3. Configure Equipment'),

                  equipmentSelector('projector', 'Projector'),

                  equipmentSelector('airConditioning', 'Air Conditioning'),

                  equipmentSelector('whiteboard', 'Whiteboard'),

                  equipmentSelector('computers', 'Computers'),

                  // OPERATIONAL STATUS
                  sectionTitle('4. Operational Status'),

                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus ?? 'keep',

                    decoration: const InputDecoration(
                      labelText: 'Classroom Status',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.info_outline),
                    ),

                    items: const [
                      DropdownMenuItem(
                        value: 'keep',
                        child: Text('Keep Existing Status'),
                      ),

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

                    onChanged: busy
                        ? null
                        : (value) {
                            setState(() {
                              selectedStatus = value == 'keep' ? null : value;
                            });
                          },
                  ),

                  const SizedBox(height: 25),

                  // SAVE CHANGES AND PROGRESS
                  Obx(() {
                    final loading = controller.isLoading.value;

                    final completed = controller.completed.value;

                    final total = controller.total.value;

                    return Column(
                      children: [
                        if (loading) ...[
                          LinearProgressIndicator(
                            value: total == 0 ? null : completed / total,
                          ),

                          const SizedBox(height: 10),

                          Text(
                            'Processed $completed of '
                            '$total classrooms',
                          ),

                          const SizedBox(height: 15),
                        ],

                        SizedBox(
                          width: double.infinity,
                          height: 55,

                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: UiPalette.of(context).onPrimary,
                            ),

                            onPressed: busy || loading || selectionCount == 0
                                ? null
                                : () => applyChanges(allRooms),

                            icon: const Icon(Icons.save),

                            label: Text(
                              loading
                                  ? 'Updating Classrooms...'
                                  : 'Apply Changes to $selectionCount Classrooms',
                            ),
                          ),
                        ),
                      ],
                    );
                  }),

                  const SizedBox(height: 30),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
