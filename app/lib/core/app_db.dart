import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// 本地存储：SQLite（词条 + 设置）+ 应用私有目录文件（原图/贴纸）。
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  Database? _db;
  String? _baseDir;

  /// 单元测试注入用：非空时绕过 path_provider。
  static String? testBaseDir;

  /// 单元测试用：关闭并重置单例状态。
  Future<void> resetForTest() async {
    await _db?.close();
    _db = null;
    _baseDir = null;
  }

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await baseDir();
    _db = await openDatabase(
      p.join(dir, 'words.db'),
      version: 3,
      onCreate: (db, v) async {
        await db.execute('''
CREATE TABLE words (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  english TEXT NOT NULL,
  phonetic TEXT DEFAULT '',
  translations TEXT NOT NULL DEFAULT '{}',
  example TEXT NOT NULL DEFAULT '{}',
  photo_path TEXT NOT NULL,
  sticker_path TEXT NOT NULL,
  confidence REAL DEFAULT 0,
  model_used TEXT DEFAULT '',
  is_mock INTEGER DEFAULT 0,
  created_at TEXT NOT NULL
)''');
        await db.execute('''
CREATE TABLE settings (
  key TEXT PRIMARY KEY,
  value TEXT
)''');
        await db.execute('''
CREATE TABLE quiz_records (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  score INTEGER NOT NULL,
  total INTEGER NOT NULL,
  created_at TEXT NOT NULL
)''');
        await db.execute('''
CREATE TABLE quiz_daily (
  date TEXT PRIMARY KEY,
  best_score INTEGER NOT NULL,
  best_total INTEGER NOT NULL,
  updated_at TEXT NOT NULL
)''');
      },
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute('''
CREATE TABLE quiz_records (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  score INTEGER NOT NULL,
  total INTEGER NOT NULL,
  created_at TEXT NOT NULL
)''');
        }
        if (oldV < 3) {
          await db.execute('''
CREATE TABLE quiz_daily (
  date TEXT PRIMARY KEY,
  best_score INTEGER NOT NULL,
  best_total INTEGER NOT NULL,
  updated_at TEXT NOT NULL
)''');
          // 旧数据迁移：把历史每次测验聚合成每天最好成绩
          final rows = await db.query('quiz_records');
          final best = <String, Map<String, Object?>>{};
          for (final r in rows) {
            final created = DateTime.parse(r['created_at'] as String);
            final key =
                '${created.year}-${created.month.toString().padLeft(2, '0')}-${created.day.toString().padLeft(2, '0')}';
            final score = r['score'] as int;
            final total = r['total'] as int;
            final cur = best[key];
            if (cur == null ||
                (cur['best_total'] as int) <= 0 ||
                score / total > (cur['best_score'] as int) / (cur['best_total'] as int)) {
              best[key] = {
                'best_score': score,
                'best_total': total,
                'updated_at': r['created_at'],
              };
            }
          }
          for (final e in best.entries) {
            await db.insert('quiz_daily', {
              'date': e.key,
              'best_score': e.value['best_score'],
              'best_total': e.value['best_total'],
              'updated_at': e.value['updated_at'],
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      },
    );
    return _db!;
  }

  /// 应用私有文件根目录（photos/ stickers/）
  Future<String> baseDir() async {
    _baseDir ??=
        testBaseDir ?? (await getApplicationDocumentsDirectory()).path;
    return _baseDir!;
  }

  Future<String> newPhotoPath(String ext) async {
    final base = await baseDir();
    final dir = Directory(p.join(base, 'photos'));
    await dir.create(recursive: true);
    return p.join(dir.path,
        'photo_${DateTime.now().millisecondsSinceEpoch}.$ext');
  }

  Future<String> newStickerPath() async {
    final base = await baseDir();
    final dir = Directory(p.join(base, 'stickers'));
    await dir.create(recursive: true);
    return p.join(dir.path,
        'sticker_${DateTime.now().millisecondsSinceEpoch}.png');
  }

  // ---- 词条 ----

  Future<int> insertWord(WordEntry w) async {
    final d = await db;
    return d.insert('words', {
      'english': w.english,
      'phonetic': w.phonetic,
      'translations': _mapToJson(w.translations),
      'example': _mapToJson(w.example),
      'photo_path': w.photoPath,
      'sticker_path': w.stickerPath,
      'confidence': w.confidence,
      'model_used': w.modelUsed,
      'is_mock': w.isMock ? 1 : 0,
      'created_at': w.createdAt.toIso8601String(),
    });
  }

  Future<List<WordEntry>> queryWords({int? dayOffset}) async {
    final d = await db;
    final rows = await d.query('words', orderBy: 'created_at DESC');
    var list = rows.map(WordEntry.fromMap).toList();
    if (dayOffset != null) {
      final now = DateTime.now();
      final dayStart =
          DateTime(now.year, now.month, now.day).add(Duration(days: dayOffset));
      final dayEnd = dayStart.add(const Duration(days: 1));
      list = list
          .where((w) =>
              !w.createdAt.isBefore(dayStart) && w.createdAt.isBefore(dayEnd))
          .toList();
    }
    return list;
  }

  Future<void> deleteWord(int id, WordEntry entry) async {
    final d = await db;
    await d.delete('words', where: 'id = ?', whereArgs: [id]);
    // 清理文件
    for (final f in [entry.photoPath, entry.stickerPath]) {
      try {
        final file = File(f);
        if (file.existsSync()) await file.delete();
      } catch (_) {}
    }
  }

  // ---- 设置 ----

  Future<String?> getSetting(String key) async {
    final d = await db;
    final rows = await d.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final d = await db;
    await d.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static String _mapToJson(Map<String, String> m) {
    final buf = StringBuffer('{');
    var first = true;
    m.forEach((k, v) {
      if (!first) buf.write(',');
      first = false;
      buf.write('"${k.replaceAll('"', '\\"')}":"${v.replaceAll('"', '\\"')}"');
    });
    buf.write('}');
    return buf.toString();
  }
}
