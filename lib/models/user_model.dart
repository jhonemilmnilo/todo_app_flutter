class UserModel {
  final int? id;
  final String? name;
  final String email;
  final String password; // prototype-only; later we can hash this
  final String createdAt;

  UserModel({
    this.id,
    this.name,
    required this.email,
    required this.password,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'password': password,
      'created_at': createdAt,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      name: map['name'] as String?,
      email: map['email'] as String,
      password: map['password'] as String,
      createdAt: map['created_at'] as String,
    );
  }
}
