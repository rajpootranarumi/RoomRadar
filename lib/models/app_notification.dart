import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  final String id;

  final String title;
  final String body;
  final String type;
  final String category;
  final String referenceId;

  final bool isRead;
  final bool deleted;

  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.category,
    required this.referenceId,
    required this.isRead,
    required this.deleted,
    required this.createdAt,
  });

  // ==========================================
  // CONVERT FIRESTORE DOCUMENT INTO MODEL
  // ==========================================

  factory AppNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;

    final timestamp = data['createdAt'];

    return AppNotification(
      id: document.id,

      title: data['title']?.toString() ?? 'Notification',

      body: data['body']?.toString() ?? '',

      type: data['type']?.toString() ?? '',

      category: data['category']?.toString() ?? '',

      referenceId: data['referenceId']?.toString() ?? '',

      isRead: data['isRead'] == true,

      deleted: data['deleted'] == true,

      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }

  bool get isReservation => category == 'reservation';

  bool get isAcademic => category == 'academic';

  bool get isUnread => !isRead;

  // ==========================================
  // DISPLAY NOTIFICATION TIME
  // ==========================================

  String get timeLabel {
    final timestamp = createdAt;

    if (timestamp == null) {
      return 'Time unavailable';
    }

    final difference = DateTime.now().difference(timestamp);

    if (difference.isNegative) {
      return 'Just now';
    }

    if (difference.inSeconds < 60) {
      return 'Just now';
    }

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }

    if (difference.inHours < 24) {
      return '${difference.inHours} hr ago';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays} day(s) ago';
    }

    final date = timestamp.toUtc().add(const Duration(hours: 5));

    return '${date.day}/${date.month}/${date.year}';
  }
}
