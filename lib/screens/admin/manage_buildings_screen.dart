import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../controllers/building_controller.dart';
import '../../models/building_model.dart';

class ManageBuildingsScreen extends StatefulWidget {
  const ManageBuildingsScreen({super.key});

  @override
  State<ManageBuildingsScreen> createState() => _ManageBuildingsScreenState();
}

class _ManageBuildingsScreenState extends State<ManageBuildingsScreen> {
  final controller = BuildingController();

  late final Stream<List<BuildingModel>> buildingStream;

  bool isLoading = false;

  Color get primaryColor => UiPalette.of(context).primary;

  @override
  void initState() {
    super.initState();

    // Initialize the stream only once
    buildingStream = controller.buildingStream;
  }

  // ==========================================
  // DISPLAY MESSAGE
  // ==========================================

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError
            ? const Color(0xFFB91C1C)
            : const Color(0xFF15803D),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================
  // ADD OR EDIT BUILDING
  // ==========================================

  Future<void> openBuildingDialog({BuildingModel? building}) async {
    if (isLoading) return;

    final result = await showDialog<BuildingModel>(
      context: context,
      builder: (_) => BuildingEditorDialog(building: building),
    );

    if (result == null || !mounted) return;

    setState(() {
      isLoading = true;
    });

    final error = await controller.saveBuilding(
      id: building?.id,
      name: result.name,
      floorCount: result.floorCount,
    );

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });

    if (error != null) {
      showMessage(error, isError: true);
      return;
    }

    showMessage(
      building == null
          ? 'Building added successfully.'
          : 'Building updated successfully.',
    );
  }

  // ==========================================
  // ARCHIVE OR RESTORE
  // ==========================================

  Future<void> changeStatus(BuildingModel building) async {
    if (isLoading) return;

    final newStatus = !building.isActive;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(newStatus ? 'Restore Building' : 'Archive Building'),

          content: Text(
            newStatus
                ? 'Restore ${building.name}?'
                : 'Archive ${building.name}? '
                      'Its information will remain saved.',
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

              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      isLoading = true;
    });

    final error = await controller.changeStatus(building.id, newStatus);

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });

    if (error != null) {
      showMessage(error, isError: true);
      return;
    }

    showMessage(newStatus ? 'Building restored.' : 'Building archived.');
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: AppBar(
        title: const Text('Manage Buildings'),
        backgroundColor: primaryColor,
        foregroundColor: UiPalette.of(context).onPrimary,
      ),

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        foregroundColor: UiPalette.of(context).onPrimary,

        onPressed: isLoading ? null : () => openBuildingDialog(),

        icon: const Icon(Icons.add),
        label: const Text('Add Building'),
      ),

      body: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // HEADER

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),

              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    UiPalette.of(context).primary,
                    UiPalette.of(context).gradientEnd,
                  ],
                ),

                borderRadius: BorderRadius.circular(20),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Icon(
                    Icons.apartment_rounded,
                    color: UiPalette.of(context).onPrimary,
                    size: 45,
                  ),

                  SizedBox(height: 15),

                  Text(
                    'Campus Management',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  SizedBox(height: 10),

                  Text(
                    'Manage university buildings '
                    'and their floors.',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary
                          .withValues(alpha: 0.88),
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            if (isLoading) const LinearProgressIndicator(),

            const SizedBox(height: 15),

            // REAL-TIME BUILDING LIST
            Expanded(
              child: StreamBuilder<List<BuildingModel>>(
                stream: buildingStream,

                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Unable to load buildings.\n'
                        '${snapshot.error}',

                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final buildings = snapshot.data!;

                  if (buildings.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          Icon(
                            Icons.apartment_outlined,
                            size: 85,
                            color: UiPalette.of(context).muted,
                          ),

                          SizedBox(height: 15),

                          Text(
                            'No Buildings Found',

                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 10),

                          Text('Add your first university building.'),
                        ],
                      ),
                    );
                  }

                  final activeCount = buildings
                      .where((item) => item.isActive)
                      .length;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        'Total Buildings: ${buildings.length}'
                        '  |  Active: $activeCount',

                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 15),

                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.only(bottom: 90),

                          itemCount: buildings.length,

                          itemBuilder: (context, index) {
                            return buildingCard(buildings[index]);
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BUILDING CARD
  // ==========================================

  Widget buildingCard(BuildingModel building) {
    return Card(
      elevation: 2,

      margin: const EdgeInsets.only(bottom: 15),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

      child: ExpansionTile(
        key: PageStorageKey(building.id),

        leading: CircleAvatar(
          backgroundColor: UiPalette.of(context).tint,

          child: Icon(Icons.apartment, color: primaryColor),
        ),

        title: Text(
          building.name,

          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),

        subtitle: Text(
          '${building.floorCount} Floors | '
          '${building.isActive ? "Active" : "Archived"}',
        ),

        trailing: PopupMenuButton<String>(
          enabled: !isLoading,

          onSelected: (value) {
            if (value == 'edit') {
              openBuildingDialog(building: building);
            } else if (value == 'status') {
              changeStatus(building);
            }
          },

          itemBuilder: (context) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit Building')),

            PopupMenuItem(
              value: 'status',

              child: Text(
                building.isActive ? 'Archive Building' : 'Restore Building',
              ),
            ),
          ],
        ),

        children: [
          const Divider(),

          for (final floor in building.floors)
            ListTile(
              leading: Icon(Icons.layers_outlined, color: primaryColor),

              title: Text(floor),

              subtitle: const Text('Classroom management coming next'),
            ),
        ],
      ),
    );
  }
}

// ==========================================
// ADD / EDIT BUILDING DIALOG
// ==========================================

class BuildingEditorDialog extends StatefulWidget {
  final BuildingModel? building;

  const BuildingEditorDialog({super.key, this.building});

  @override
  State<BuildingEditorDialog> createState() => _BuildingEditorDialogState();
}

class _BuildingEditorDialogState extends State<BuildingEditorDialog> {
  final formKey = GlobalKey<FormState>();

  String name = '';
  int floorCount = 1;

  void save() {
    if (!formKey.currentState!.validate()) return;

    formKey.currentState!.save();

    Navigator.pop(
      context,

      BuildingModel(
        id: widget.building?.id ?? '',
        name: name,
        floorCount: floorCount,
        isActive: widget.building?.isActive ?? true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.building == null ? 'Add Building' : 'Edit Building'),

      content: SizedBox(
        width: 400,

        child: Form(
          key: formKey,

          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                TextFormField(
                  initialValue: widget.building?.name,

                  decoration: const InputDecoration(
                    labelText: 'Building Name',

                    prefixIcon: Icon(Icons.apartment),

                    border: OutlineInputBorder(),
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty ||
                        value.trim().length > 100) {
                      return 'Enter a valid building name';
                    }

                    return null;
                  },

                  onSaved: (value) {
                    name = value!.trim();
                  },
                ),

                const SizedBox(height: 20),

                TextFormField(
                  initialValue: widget.building?.floorCount.toString() ?? '1',

                  keyboardType: TextInputType.number,

                  decoration: const InputDecoration(
                    labelText: 'Total Floors',

                    helperText: 'Include the ground floor',

                    prefixIcon: Icon(Icons.layers),

                    border: OutlineInputBorder(),
                  ),

                  validator: (value) {
                    final number = int.tryParse(value?.trim() ?? '');

                    if (number == null || number < 1 || number > 20) {
                      return 'Enter a number from 1 to 20';
                    }

                    return null;
                  },

                  onSaved: (value) {
                    floorCount = int.parse(value!.trim());
                  },
                ),
              ],
            ),
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },

          child: const Text('Cancel'),
        ),

        ElevatedButton(onPressed: save, child: const Text('Save Building')),
      ],
    );
  }
}
