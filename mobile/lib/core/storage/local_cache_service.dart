import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Offline cache backed by SQLite on Android/iOS and SharedPreferences on Web.
class LocalCacheService {
  Database? _db;

  Future<Database?> _getDb() async {
    if (kIsWeb) return null;
    if (_db != null) return _db;
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dbPath, 'fitlife_offline.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE kv_cache (
            cache_key TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db;
  }

  Future<void> putJson(String key, Object value) async {
    final encoded = jsonEncode(value);
    final db = await _getDb();
    if (db == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('offline_$key', encoded);
      return;
    }
    await db.insert(
      'kv_cache',
      {
        'cache_key': key,
        'payload': encoded,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<dynamic> getJson(String key) async {
    final db = await _getDb();
    if (db == null) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('offline_$key');
      return raw == null ? null : jsonDecode(raw);
    }
    final rows = await db.query(
      'kv_cache',
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['payload'] as String);
  }
}
