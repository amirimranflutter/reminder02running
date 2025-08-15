import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'model.dart';

class DatabaseHelper {
  static const _databaseName = 'reminders.db';
  static const _databaseVersion = 1;
  static const _tableName = 'reminders';

  static Database? _database;

  // Singleton pattern
  DatabaseHelper._privateConstructor();
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  // Get database instance
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  // Initialize database
  Future<Database> _initDatabase() async {
    final documentsDirectory = await getDatabasesPath();
    final path = join(documentsDirectory, _databaseName);

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // Create tables
  Future _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableName (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        scheduledTime INTEGER NOT NULL,
        isActive INTEGER NOT NULL DEFAULT 1,
        isCompleted INTEGER NOT NULL DEFAULT 0,
        category TEXT,
        priority INTEGER NOT NULL DEFAULT 2,
        createdAt INTEGER NOT NULL,
        completedAt INTEGER
      )
    ''');

    // Create index for better performance
    await db.execute('''
      CREATE INDEX idx_scheduled_time ON $_tableName(scheduledTime)
    ''');
    await db.execute('''
      CREATE INDEX idx_is_active ON $_tableName(isActive)
    ''');
    await db.execute('''
      CREATE INDEX idx_is_completed ON $_tableName(isCompleted)
    ''');
  }

  // Handle database upgrades
  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle future database schema changes
    if (oldVersion < newVersion) {
      // Add migration logic here when needed
    }
  }

  // Insert a new reminder
  Future<int> insertReminder(Reminder reminder) async {
    final db = await database;
    try {
      final id = await db.insert(_tableName, reminder.toMap());
      print('✅ Reminder inserted with ID: $id');
      return id;
    } catch (e) {
      print('❌ Error inserting reminder: $e');
      throw Exception('Failed to insert reminder: $e');
    }
  }

  // Get all reminders
  Future<List<Reminder>> getAllReminders() async {
    final db = await database;
    try {
      final maps = await db.query(
        _tableName,
        orderBy: 'scheduledTime ASC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error getting all reminders: $e');
      return [];
    }
  }

  // Get active reminders only
  Future<List<Reminder>> getActiveReminders() async {
    final db = await database;
    try {
      final maps = await db.query(
        _tableName,
        where: 'isActive = ? AND isCompleted = ?',
        whereArgs: [1, 0],
        orderBy: 'scheduledTime ASC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error getting active reminders: $e');
      return [];
    }
  }

  // Get upcoming reminders (future & active)
  Future<List<Reminder>> getUpcomingReminders() async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    try {
      final maps = await db.query(
        _tableName,
        where: 'scheduledTime > ? AND isActive = ? AND isCompleted = ?',
        whereArgs: [now, 1, 0],
        orderBy: 'scheduledTime ASC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error getting upcoming reminders: $e');
      return [];
    }
  }

  // Get overdue reminders
  Future<List<Reminder>> getOverdueReminders() async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    try {
      final maps = await db.query(
        _tableName,
        where: 'scheduledTime < ? AND isActive = ? AND isCompleted = ?',
        whereArgs: [now, 1, 0],
        orderBy: 'scheduledTime DESC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error getting overdue reminders: $e');
      return [];
    }
  }

  // Get today's reminders
  Future<List<Reminder>> getTodayReminders() async {
    final db = await database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).millisecondsSinceEpoch;

    try {
      final maps = await db.query(
        _tableName,
        where: 'scheduledTime >= ? AND scheduledTime <= ? AND isActive = ?',
        whereArgs: [startOfDay, endOfDay, 1],
        orderBy: 'scheduledTime ASC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error getting today\'s reminders: $e');
      return [];
    }
  }

  // Get completed reminders
  Future<List<Reminder>> getCompletedReminders() async {
    final db = await database;
    try {
      final maps = await db.query(
        _tableName,
        where: 'isCompleted = ?',
        whereArgs: [1],
        orderBy: 'completedAt DESC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error getting completed reminders: $e');
      return [];
    }
  }

  // Get reminder by ID
  Future<Reminder?> getReminderById(int id) async {
    final db = await database;
    try {
      final maps = await db.query(
        _tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (maps.isNotEmpty) {
        return Reminder.fromMap(maps.first);
      }
      return null;
    } catch (e) {
      print('❌ Error getting reminder by ID: $e');
      return null;
    }
  }

  // Update reminder
  Future<int> updateReminder(Reminder reminder) async {
    final db = await database;
    try {
      final result = await db.update(
        _tableName,
        reminder.toMap(),
        where: 'id = ?',
        whereArgs: [reminder.id],
      );
      print('✅ Reminder updated: ${reminder.title}');
      return result;
    } catch (e) {
      print('❌ Error updating reminder: $e');
      throw Exception('Failed to update reminder: $e');
    }
  }

  // Mark reminder as completed
  Future<int> markAsCompleted(int id) async {
    final db = await database;
    try {
      final result = await db.update(
        _tableName,
        {
          'isCompleted': 1,
          'completedAt': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      print('✅ Reminder marked as completed: $id');
      return result;
    } catch (e) {
      print('❌ Error marking reminder as completed: $e');
      throw Exception('Failed to mark reminder as completed: $e');
    }
  }

  // Toggle reminder active state
  Future<int> toggleActive(int id, bool isActive) async {
    final db = await database;
    try {
      final result = await db.update(
        _tableName,
        {'isActive': isActive ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      print('✅ Reminder active state toggled: $id -> $isActive');
      return result;
    } catch (e) {
      print('❌ Error toggling reminder active state: $e');
      throw Exception('Failed to toggle reminder active state: $e');
    }
  }

  // Delete reminder
  Future<int> deleteReminder(int id) async {
    final db = await database;
    try {
      final result = await db.delete(
        _tableName,
        where: 'id = ?',
        whereArgs: [id],
      );
      print('✅ Reminder deleted: $id');
      return result;
    } catch (e) {
      print('❌ Error deleting reminder: $e');
      throw Exception('Failed to delete reminder: $e');
    }
  }

  // Delete all completed reminders
  Future<int> deleteCompletedReminders() async {
    final db = await database;
    try {
      final result = await db.delete(
        _tableName,
        where: 'isCompleted = ?',
        whereArgs: [1],
      );
      print('✅ Deleted $result completed reminders');
      return result;
    } catch (e) {
      print('❌ Error deleting completed reminders: $e');
      throw Exception('Failed to delete completed reminders: $e');
    }
  }

  // Get reminders count
  Future<Map<String, int>> getRemindersCount() async {
    final db = await database;
    try {
      final total = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $_tableName')
      ) ?? 0;

      final active = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $_tableName WHERE isActive = 1 AND isCompleted = 0')
      ) ?? 0;

      final completed = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $_tableName WHERE isCompleted = 1')
      ) ?? 0;

      final overdue = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $_tableName WHERE scheduledTime < ? AND isActive = 1 AND isCompleted = 0',
              [DateTime.now().millisecondsSinceEpoch])
      ) ?? 0;

      return {
        'total': total,
        'active': active,
        'completed': completed,
        'overdue': overdue,
      };
    } catch (e) {
      print('❌ Error getting reminders count: $e');
      return {'total': 0, 'active': 0, 'completed': 0, 'overdue': 0};
    }
  }

  // Search reminders
  Future<List<Reminder>> searchReminders(String query) async {
    final db = await database;
    try {
      final maps = await db.query(
        _tableName,
        where: 'title LIKE ? OR description LIKE ?',
        whereArgs: ['%$query%', '%$query%'],
        orderBy: 'scheduledTime ASC',
      );
      return maps.map((map) => Reminder.fromMap(map)).toList();
    } catch (e) {
      print('❌ Error searching reminders: $e');
      return [];
    }
  }

  // Close database
  Future close() async {
    final db = await database;
    await db.close();
    _database = null;
  }

  // Delete database (for testing/reset)
  Future deleteDatabase() async {
    final documentsDirectory = await getDatabasesPath();
    final path = join(documentsDirectory, _databaseName);
    await databaseFactory.deleteDatabase(path);
    _database = null;
  }
}