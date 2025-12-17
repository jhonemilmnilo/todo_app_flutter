import "dart:convert";
import "package:sqflite/sqflite.dart";

import "../database/app_database.dart";
import "../models/task_model.dart";

class TaskRepository {
  final AppDatabase _db;

  TaskRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  Future<int> addTask({
    required int userId,
    required String title,
    int priority = 0, // 0=Normal, 1=Medium, 2=High
    String? description,
    String? dueDate,
    String? category,
    List<String> subtasks = const [],
  }) async {
    final Database db = await _db.database;

    final now = DateTime.now().toIso8601String();

    final task = TaskModel(
      userId: userId,
      title: title.trim(),
      description: description,
      priority: priority,
      isDone: false,
      dueDate: dueDate,
      category: category,
      subtasks: subtasks,
      createdAt: now,
      updatedAt: now,
    );

    return db.insert("tasks", task.toMap());
  }

  Future<List<TaskModel>> getTasks({
    required int userId,
    String? searchQuery,
    int? priorityFilter, // null = all, 0 = normal, 1 = medium, 2 = high
    bool? isDoneFilter, // null = all, true = done, false = not done
  }) async {
    final Database db = await _db.database;

    String whereClause = "user_id = ?";
    List<dynamic> whereArgs = [userId];

    if (searchQuery != null && searchQuery.isNotEmpty) {
      whereClause += " AND title LIKE ?";
      whereArgs.add("%$searchQuery%");
    }

    if (priorityFilter != null) {
      whereClause += " AND priority = ?";
      whereArgs.add(priorityFilter);
    }

    if (isDoneFilter != null) {
      whereClause += " AND is_done = ?";
      whereArgs.add(isDoneFilter ? 1 : 0);
    }

    final rows = await db.query(
      "tasks",
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: "is_done ASC, priority DESC, updated_at DESC",
    );

    return rows.map((r) => TaskModel.fromMap(r)).toList();
  }

  Future<int> toggleDone({required int taskId, required bool isDone}) async {
    final Database db = await _db.database;

    final now = DateTime.now().toIso8601String();

    return db.update(
      "tasks",
      {"is_done": isDone ? 1 : 0, "updated_at": now},
      where: "id = ?",
      whereArgs: [taskId],
    );
  }

  /// New: Update title + priority together (used by HomeScreen)
  Future<int> updateTask({
    required int taskId,
    required String title,
    required int priority,
    String? description,
    String? dueDate,
    String? category,
    List<String>? subtasks,
  }) async {
    final Database db = await _db.database;

    final now = DateTime.now().toIso8601String();

    final Map<String, dynamic> updateData = {
      "title": title.trim(),
      "priority": priority,
      "updated_at": now,
    };

    if (description != null) updateData["description"] = description;
    if (dueDate != null) updateData["due_date"] = dueDate;
    if (category != null) updateData["category"] = category;
    if (subtasks != null) updateData["subtasks"] = jsonEncode(subtasks);

    return db.update("tasks", updateData, where: "id = ?", whereArgs: [taskId]);
  }

  /// Optional: keep this if other code still uses it
  Future<int> updateTitle({required int taskId, required String title}) async {
    final Database db = await _db.database;

    final now = DateTime.now().toIso8601String();

    return db.update(
      "tasks",
      {"title": title.trim(), "updated_at": now},
      where: "id = ?",
      whereArgs: [taskId],
    );
  }

  Future<int> deleteTask({required int taskId}) async {
    final Database db = await _db.database;

    return db.delete("tasks", where: "id = ?", whereArgs: [taskId]);
  }

  Future<int> deleteAllForUser({required int userId}) async {
    final Database db = await _db.database;

    return db.delete("tasks", where: "user_id = ?", whereArgs: [userId]);
  }
}
