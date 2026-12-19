import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.category,
    required this.startedAt,
    required this.dailyCostCents,
    required this.motivation,
    required this.pastStreaks,
  });

  final int id;
  final String name;
  final String category;
  final DateTime startedAt;
  final int dailyCostCents;
  final String motivation;
  final List<Streak> pastStreaks;

  Duration elapsed(DateTime now) {
    final duration = now.difference(startedAt);
    return duration.isNegative ? Duration.zero : duration;
  }

  Duration longest(DateTime now) => pastStreaks.fold(
    elapsed(now),
    (best, streak) => streak.duration > best ? streak.duration : best,
  );

  double saved(DateTime now) {
    final seconds = pastStreaks.fold(
      elapsed(now).inSeconds,
      (total, streak) => total + streak.duration.inSeconds,
    );
    return seconds / Duration.secondsPerDay * dailyCostCents / 100;
  }
}

class Streak {
  const Streak(this.start, this.end);
  final DateTime start;
  final DateTime end;
  Duration get duration => end.difference(start);
}

class HabitStore {
  HabitStore(this._db);
  final Database _db;

  static Future<HabitStore> open() async {
    final factory = kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
    final dbPath = kIsWeb
        ? 'addiction_tracker.db'
        : path.join(await factory.getDatabasesPath(), 'addiction_tracker.db');
    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE habits (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              category TEXT NOT NULL,
              started_at INTEGER NOT NULL,
              daily_cost_cents INTEGER NOT NULL CHECK(daily_cost_cents >= 0),
              motivation TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE streaks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              habit_id INTEGER NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
              started_at INTEGER NOT NULL,
              ended_at INTEGER NOT NULL CHECK(ended_at > started_at)
            )
          ''');
          await db.execute('CREATE INDEX streak_habit ON streaks(habit_id)');
        },
      ),
    );
    return HabitStore(db);
  }

  Future<List<Habit>> list() async {
    return _db.transaction((txn) async {
      final habits = await txn.query(
        'habits',
        orderBy: 'started_at ASC, id ASC',
      );
      final streaks = await txn.query('streaks', orderBy: 'ended_at DESC');
      final history = <int, List<Streak>>{};
      for (final row in streaks) {
        history
            .putIfAbsent(row['habit_id'] as int, () => [])
            .add(Streak(_date(row['started_at']), _date(row['ended_at'])));
      }
      return habits.map((row) {
        final id = row['id'] as int;
        return Habit(
          id: id,
          name: row['name'] as String,
          category: row['category'] as String,
          startedAt: _date(row['started_at']),
          dailyCostCents: row['daily_cost_cents'] as int,
          motivation: row['motivation'] as String,
          pastStreaks: history[id] ?? [],
        );
      }).toList();
    });
  }

  Future<void> add({
    required String name,
    required String category,
    required DateTime startedAt,
    required int dailyCostCents,
    required String motivation,
  }) async {
    if (name.trim().isEmpty ||
        startedAt.isAfter(DateTime.now()) ||
        dailyCostCents < 0) {
      throw ArgumentError('Invalid habit details');
    }
    await _db.transaction((txn) async {
      if (category != 'Custom') {
        final existing = await txn.query(
          'habits',
          where: 'category = ?',
          whereArgs: [category],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          throw StateError('This category is already being tracked');
        }
      }
      await txn.insert('habits', {
        'name': name.trim(),
        'category': category,
        'started_at': startedAt.millisecondsSinceEpoch,
        'daily_cost_cents': dailyCostCents,
        'motivation': motivation.trim(),
      });
    });
  }

  Future<void> reset(Habit habit, DateTime at) async {
    await _db.transaction((txn) async {
      final rows = await txn.query(
        'habits',
        where: 'id = ?',
        whereArgs: [habit.id],
      );
      if (rows.isEmpty) throw StateError('Habit not found');
      final start = _date(rows.single['started_at']);
      if (!at.isAfter(start) || at.isAfter(DateTime.now())) {
        throw ArgumentError('Invalid reset date');
      }
      await txn.insert('streaks', {
        'habit_id': habit.id,
        'started_at': start.millisecondsSinceEpoch,
        'ended_at': at.millisecondsSinceEpoch,
      });
      await txn.update(
        'habits',
        {'started_at': at.millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [habit.id],
      );
    });
  }

  Future<void> delete(Habit habit) async {
    await _db.delete('habits', where: 'id = ?', whereArgs: [habit.id]);
  }

  static DateTime _date(Object? value) =>
      DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true);
}
