import "package:sqflite/sqflite.dart";

import "../database/app_database.dart";
import "../models/user_model.dart";

class AuthRepository {
  final AppDatabase _db;

  AuthRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  Future<bool> emailExists(String email) async {
    final Database db = await _db.database;

    final rows = await db.query(
      "users",
      columns: ["id"],
      where: "email = ?",
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  /// Registers a user and returns the created user id.
  /// Throws an [Exception] if the email already exists.
  Future<int> register({
    String? name,
    required String email,
    required String password,
  }) async {
    final Database db = await _db.database;

    final normalizedEmail = email.trim().toLowerCase();

    if (await emailExists(normalizedEmail)) {
      throw Exception("Email already exists.");
    }

    final user = UserModel(
      name: name?.trim().isEmpty == true ? null : name?.trim(),
      email: normalizedEmail,
      password: password,
      createdAt: DateTime.now().toIso8601String(),
    );

    return db.insert("users", user.toMap());
  }

  /// Returns the matching user if credentials are valid, otherwise null.
  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    final Database db = await _db.database;

    final normalizedEmail = email.trim().toLowerCase();

    final rows = await db.query(
      "users",
      where: "email = ? AND password = ?",
      whereArgs: [normalizedEmail, password],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }
}
