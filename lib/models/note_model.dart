class NoteModel {
  final int id;
  final String userId;
  final String title;
  final String description;
  final String createdAt;

  const NoteModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.createdAt,
  });

  factory NoteModel.fromMap(Map<String, dynamic> map) {
    return NoteModel(
      id: map['id'] as int,
      userId: map['userId'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      createdAt: map['createdAt'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'description': description,
      'createdAt': createdAt,
    };
  }
}
