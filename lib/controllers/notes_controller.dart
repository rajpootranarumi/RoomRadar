import 'package:get/get.dart';

import '../database/database_helper.dart';
import '../models/note_model.dart';

class NotesController extends GetxController {
  final String userId;

  NotesController({required this.userId});

  final DatabaseHelper db = DatabaseHelper.instance;

  final notes = <NoteModel>[].obs;
  final isLoading = false.obs;
  final searchQuery = ''.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadNotes();
  }

  // Search notes
  List<NoteModel> get filteredNotes {
    final query = searchQuery.value.trim().toLowerCase();

    if (query.isEmpty) {
      return notes.toList();
    }

    return notes.where((note) {
      return note.title.toLowerCase().contains(query) ||
          note.description.toLowerCase().contains(query);
    }).toList();
  }

  // Execute database operations
  Future<String?> execute(Future<void> Function() operation) async {
    if (isLoading.value) {
      return 'Another operation is in progress.';
    }

    try {
      isLoading.value = true;
      errorMessage.value = '';

      await operation();

      return null;
    } catch (e) {
      errorMessage.value = 'Database operation failed: $e';
      return errorMessage.value;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshNotes() async {
    final data = await db.getNotes(userId);

    notes.assignAll(data.map((item) => NoteModel.fromMap(item)));
  }

  // READ
  Future<String?> loadNotes() {
    return execute(refreshNotes);
  }

  // CREATE
  Future<String?> addNote(String title, String description) {
    return execute(() async {
      await db.addNote(userId, title.trim(), description.trim());

      await refreshNotes();
    });
  }

  // UPDATE
  Future<String?> updateNote(int id, String title, String description) {
    return execute(() async {
      await db.updateNote(userId, id, title.trim(), description.trim());

      await refreshNotes();
    });
  }

  // DELETE
  Future<String?> deleteNote(int id) {
    return execute(() async {
      await db.deleteNote(userId, id);

      await refreshNotes();
    });
  }
}
