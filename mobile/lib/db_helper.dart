import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('sleep_monitor.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE sleep_history ADD COLUMN measurements TEXT',
          );
        }
      },
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE sleep_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        dateStr TEXT NOT NULL,
        timeStr TEXT NOT NULL,
        status TEXT NOT NULL,
        isComfortable INTEGER NOT NULL,
        pirCount INTEGER NOT NULL,
        snoreCount INTEGER NOT NULL,
        soundLevel INTEGER NOT NULL,
        temp REAL NOT NULL,
        hum REAL NOT NULL,
        gasRaw INTEGER NOT NULL,
        fanActive INTEGER NOT NULL,
        lampActive INTEGER NOT NULL,
        measurements TEXT
      )
    ''');
  }

  Future<int> insertRecord(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('sleep_history', row);
  }

  Future<List<Map<String, dynamic>>> getRecords({int limit = 100}) async {
    final db = await database;
    return await db.query('sleep_history', orderBy: 'id DESC', limit: limit);
  }

  Future<int> clearAllRecords() async {
    final db = await database;
    return await db.delete('sleep_history');
  }

  Future<int> deleteRecord(int id) async {
    final db = await database;
    return await db.delete('sleep_history', where: 'id = ?', whereArgs: [id]);
  }
}
