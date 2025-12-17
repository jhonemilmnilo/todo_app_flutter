import 'dart:io';
import 'package:sqlite3/sqlite3.dart';

void main(List<String> args) {
  final dbFile = args.isNotEmpty ? args.first : 'todo_app.db';

  if (!File(dbFile).existsSync()) {
    stderr.writeln('DB file not found: $dbFile');
    exit(1);
  }

  final db = sqlite3.open(dbFile);
  try {
    final tables = db.select("""
      SELECT name
      FROM sqlite_master
      WHERE type='table'
      ORDER BY name
    """);

    stdout.writeln('DB: $dbFile');
    stdout.writeln('Tables: ${tables.map((r) => r['name']).toList()}');

    stdout.writeln('\nUSERS:');
    final users = db.select('SELECT * FROM users');
    for (final row in users) {
      stdout.writeln(row);
    }

    stdout.writeln('\nTASKS:');
    final tasks = db.select('SELECT * FROM tasks');
    for (final row in tasks) {
      stdout.writeln(row);
    }
  } finally {
    db.dispose();
  }
}
