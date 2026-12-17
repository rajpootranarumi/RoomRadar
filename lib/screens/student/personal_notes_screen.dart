import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../../controllers/notes_controller.dart';
import '../../models/note_model.dart';

class PersonalNotesScreen extends StatefulWidget {
  final String userId;

  const PersonalNotesScreen({super.key, required this.userId});

  @override
  State<PersonalNotesScreen> createState() => _PersonalNotesScreenState();
}

class _PersonalNotesScreenState extends State<PersonalNotesScreen> {
  late final NotesController controller;
  late final String controllerTag;

  @override
  void initState() {
    super.initState();

    controllerTag = '${widget.userId}-${identityHashCode(this)}';

    controller = Get.put(
      NotesController(userId: widget.userId),
      tag: controllerTag,
    );
  }

  @override
  void dispose() {
    Get.delete<NotesController>(tag: controllerTag);
    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Add or edit note
  Future<void> showNoteDialog({NoteModel? note}) async {
    final formKey = GlobalKey<FormState>();

    String title = note?.title ?? '';
    String description = note?.description ?? '';

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),

          title: Text(note == null ? 'Add New Note' : 'Edit Note'),

          content: SizedBox(
            width: 400,

            child: SingleChildScrollView(
              child: Form(
                key: formKey,

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    TextFormField(
                      initialValue: title,
                      onChanged: (value) => title = value,

                      decoration: const InputDecoration(
                        labelText: 'Note Title',
                        prefixIcon: Icon(Icons.title),
                        border: OutlineInputBorder(),
                      ),

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter a title';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      initialValue: description,
                      onChanged: (value) => description = value,

                      maxLines: 5,

                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter a description';
                        }

                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) {
                  return;
                }

                Navigator.pop(dialogContext, {
                  'title': title,
                  'description': description,
                });
              },

              child: Text(note == null ? 'Save Note' : 'Update'),
            ),
          ],
        );
      },
    );

    if (result == null || !mounted) return;

    String? error;

    if (note == null) {
      error = await controller.addNote(
        result['title']!,
        result['description']!,
      );
    } else {
      error = await controller.updateNote(
        note.id,
        result['title']!,
        result['description']!,
      );
    }

    if (!mounted) return;

    showMessage(
      error ??
          (note == null
              ? 'Note saved successfully'
              : 'Note updated successfully'),
    );
  }

  // Delete confirmation
  Future<void> confirmDelete(NoteModel note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Note'),

          content: Text('Are you sure you want to delete "${note.title}"?'),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),

            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),

              child: Text(
                'Delete',
                style: TextStyle(color: UiPalette.of(context).error),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final error = await controller.deleteNote(note.id);

    if (!mounted) return;

    showMessage(error ?? 'Note deleted successfully');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Notes')),

      floatingActionButton: Obx(
        () => FloatingActionButton.extended(
          backgroundColor: UiPalette.of(context).primary,
          foregroundColor: UiPalette.of(context).onPrimary,

          onPressed: controller.isLoading.value ? null : () => showNoteDialog(),

          icon: const Icon(Icons.add),
          label: const Text('New Note'),
        ),
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),

          child: Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              children: [
                // Header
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

                    borderRadius: BorderRadius.circular(22),
                  ),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Icon(
                        Icons.auto_stories_outlined,
                        color: UiPalette.of(context).onPrimary,
                        size: 36,
                      ),

                      const SizedBox(height: 14),

                      Text(
                        'My Academic Notes',

                        style: TextStyle(
                          color: UiPalette.of(context).onPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Organize your academic tasks '
                        'and ideas in one place.',

                        style: TextStyle(
                          color: UiPalette.of(context).onPrimary
                              .withValues(alpha: 0.88),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Obx(
                        () => Text(
                          '${controller.notes.length} Saved Notes',

                          style: TextStyle(
                            color: UiPalette.of(context).onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Row(
                        children: [
                          Icon(
                            Icons.offline_bolt_outlined,
                            color: UiPalette.of(context).onPrimary,
                            size: 18,
                          ),

                          SizedBox(width: 6),

                          Text(
                            'Offline Storage Enabled',

                            style: TextStyle(
                              color: UiPalette.of(context).onPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Search bar
                TextField(
                  onChanged: (value) {
                    controller.searchQuery.value = value;
                  },

                  decoration: InputDecoration(
                    hintText: 'Search your notes...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: UiPalette.of(context).surface,

                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Notes list
                Expanded(
                  child: Obx(() {
                    if (controller.isLoading.value) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (controller.errorMessage.value.isNotEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              controller.errorMessage.value,
                              textAlign: TextAlign.center,
                            ),

                            TextButton(
                              onPressed: controller.loadNotes,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }

                    final notes = controller.filteredNotes;

                    if (notes.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,

                          children: [
                            Icon(
                              Icons.note_alt_outlined,
                              size: 85,
                              color: UiPalette.of(context).muted,
                            ),

                            const SizedBox(height: 18),

                            Text(
                              controller.notes.isEmpty
                                  ? 'No notes yet'
                                  : 'No matching notes',

                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 8),

                            const Text(
                              'Add or search your academic notes.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 90),

                      itemCount: notes.length,

                      itemBuilder: (context, index) {
                        final note = notes[index];

                        return noteCard(note);
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget noteCard(NoteModel note) {
    final date = DateTime.tryParse(note.createdAt)?.toLocal();

    final dateText = date == null
        ? note.createdAt
        : '${date.day}/${date.month}/${date.year}';

    return Card(
      color: UiPalette.of(context).surface,
      elevation: 1,

      margin: const EdgeInsets.only(bottom: 14),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),

                  decoration: BoxDecoration(
                    color: UiPalette.of(context).tint,
                    borderRadius: BorderRadius.circular(12),
                  ),

                  child: Icon(
                    Icons.description_outlined,
                    color: UiPalette.of(context).primary,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    note.title,

                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                IconButton(
                  tooltip: 'Edit Note',

                  onPressed: () => showNoteDialog(note: note),

                  icon: Icon(
                    Icons.edit_outlined,
                    color: UiPalette.of(context).primary,
                  ),
                ),

                IconButton(
                  tooltip: 'Delete Note',

                  onPressed: () => confirmDelete(note),

                  icon: Icon(
                    Icons.delete_outline,
                    color: UiPalette.of(context).error,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            Text(
              note.description,

              style: const TextStyle(fontSize: 15, height: 1.5),
            ),

            const SizedBox(height: 15),
            const Divider(),

            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: UiPalette.of(context).muted,
                ),

                const SizedBox(width: 8),

                Text(
                  dateText,

                  style: TextStyle(
                    color: UiPalette.of(context).muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
