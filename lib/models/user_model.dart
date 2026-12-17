class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String role;

  const UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.role,
  });

  Map<String, dynamic> toMap() {
    return {'fullName': fullName, 'email': email, 'role': role};
  }

  factory UserModel.fromMap(String uid, Map<String, dynamic> data) {
    return UserModel(
      uid: uid,
      fullName: data['fullName'] as String,
      email: data['email'] as String,
      role: data['role'] as String,
    );
  }
}
