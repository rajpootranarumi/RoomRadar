import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Future<Database>? _database;

  Future<Database> get database {
    return _database ??= initDatabase();
  }

  Future<Database> initDatabase() async {
    final databasePath = await getDatabasesPath();

    final path = join(databasePath, 'roomradar.db');

    return await openDatabase(path, version: 1, onCreate: createTables);
  }

  Future<void> createTables(Database db, int version) async {
    // Weekly timetable cache
    await db.execute('''
      CREATE TABLE timetable (
        id TEXT PRIMARY KEY,
        sectionId TEXT NOT NULL,
        subject TEXT NOT NULL,
        teacher TEXT,
        room TEXT,
        day TEXT NOT NULL,
        startTime TEXT NOT NULL,
        endTime TEXT NOT NULL,
        lectureType TEXT DEFAULT 'regular'
      )
    ''');

    // Favourite classrooms
    await db.execute('''
      CREATE TABLE favourites (
        userId TEXT NOT NULL,
        roomId TEXT NOT NULL,
        roomName TEXT NOT NULL,
        building TEXT,
        capacity INTEGER,
        PRIMARY KEY (userId, roomId)
      )
    ''');

    // Personal academic notes
    await db.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');
  }

  // CREATE
  Future<int> addNote(String userId, String title, String description) async {
    final db = await database;

    return db.insert('notes', {
      'userId': userId,
      'title': title,
      'description': description,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  // READ
  Future<List<Map<String, dynamic>>> getNotes(String userId) async {
    final db = await database;

    return db.query(
      'notes',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'id DESC',
    );
  }

  // UPDATE
  Future<int> updateNote(
    String userId,
    int id,
    String title,
    String description,
  ) async {
    final db = await database;

    return db.update(
      'notes',
      {'title': title, 'description': description},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
  }

  // DELETE
  Future<int> deleteNote(String userId, int id) async {
    final db = await database;

    return db.delete(
      'notes',
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
  }
}
