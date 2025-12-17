import 'dart:convert';

class TaskModel {
  final int? id;
  final int userId;
  final String title;
  final String? description;
  final int priority; // 0=Normal, 1=Medium, 2=High
  final bool isDone;
  final String? dueDate;
  final String? category;
  final List<String> subtasks;
  final String createdAt;
  final String updatedAt;

  TaskModel({
    this.id,
    required this.userId,
    required this.title,
    this.description,
    required this.priority,
    required this.isDone,
    this.dueDate,
    this.category,
    this.subtasks = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskModel.fromMap(Map<String, Object?> map) {
    return TaskModel(
      id: map["id"] as int?,
      userId: (map["user_id"] as num).toInt(),
      title: (map["title"] as String?) ?? "",
      description: map["description"] as String?,
      priority: (map["priority"] as int?) ?? 0,
      isDone: ((map["is_done"] as int?) ?? 0) == 1,
      dueDate: map["due_date"] as String?,
      category: map["category"] as String?,
      subtasks: map["subtasks"] != null
          ? List<String>.from(jsonDecode(map["subtasks"] as String))
          : [],
      createdAt: (map["created_at"] as String?) ?? "",
      updatedAt: (map["updated_at"] as String?) ?? "",
    );
  }

  Map<String, Object?> toMap() {
    return {
      "id": id,
      "user_id": userId,
      "title": title,
      "description": description,
      "priority": priority,
      "is_done": isDone ? 1 : 0,
      "due_date": dueDate,
      "category": category,
      "subtasks": jsonEncode(subtasks),
      "created_at": createdAt,
      "updated_at": updatedAt,
    };
  }

  TaskModel copyWith({
    int? id,
    int? userId,
    String? title,
    String? description,
    int? priority,
    bool? isDone,
    String? dueDate,
    String? category,
    List<String>? subtasks,
    String? createdAt,
    String? updatedAt,
  }) {
    return TaskModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      isDone: isDone ?? this.isDone,
      dueDate: dueDate ?? this.dueDate,
      category: category ?? this.category,
      subtasks: subtasks ?? this.subtasks,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
