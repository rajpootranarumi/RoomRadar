import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_notification.dart';

class NotificationRepository {
  NotificationRepository._();

  static final instance = NotificationRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ==========================================
  // VERIFY CURRENT USER
  // ==========================================

  void verifyUser(String uid) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null || currentUser.uid != uid) {
      throw StateError('Notification access requires your own account.');
    }
  }

  // ==========================================
  // USER NOTIFICATION COLLECTION
  // ==========================================

  CollectionReference<Map<String, dynamic>> notifications(String uid) {
    verifyUser(uid);

    return _db.collection('users').doc(uid).collection('notifications');
  }

  // ==========================================
  // REAL-TIME NOTIFICATION HISTORY
  // ==========================================

  Stream<List<AppNotification>> watchNotifications(String uid) {
    return notifications(
      uid,
    ).where('deleted', isEqualTo: false).snapshots().map((snapshot) {
      final records = snapshot.docs.map(AppNotification.fromFirestore).toList();

      records.sort((a, b) {
        final first = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        final second = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        return second.compareTo(first);
      });

      return records;
    });
  }

  // ==========================================
  // UNREAD NOTIFICATION COUNTER
  // ==========================================

  Stream<int> watchUnreadCount(String uid) {
    return watchNotifications(uid).map(
      (records) => records.where((notification) => !notification.isRead).length,
    );
  }

  // ==========================================
  // MARK INDIVIDUAL NOTIFICATION AS READ
  // ==========================================

  Future<void> markAsRead(String uid, String notificationId) async {
    await notifications(uid).doc(notificationId).update({'isRead': true});
  }

  // ==========================================
  // MARK ALL LOADED NOTIFICATIONS AS READ
  // ==========================================

  Future<void> markAllAsRead(String uid, List<AppNotification> records) async {
    verifyUser(uid);

    final unread = records
        .where((notification) => !notification.isRead && !notification.deleted)
        .toList();

    const batchSize = 400;

    for (int start = 0; start < unread.length; start += batchSize) {
      verifyUser(uid);

      final batch = _db.batch();

      final end = start + batchSize < unread.length
          ? start + batchSize
          : unread.length;

      for (int index = start; index < end; index++) {
        final reference = notifications(uid).doc(unread[index].id);

        batch.update(reference, {'isRead': true});
      }

      await batch.commit();
    }
  }

  // ==========================================
  // DELETE NOTIFICATION FROM INBOX
  // ==========================================

  Future<void> deleteNotification(String uid, String notificationId) async {
    await notifications(uid)
        .doc(notificationId)
        .update({'deleted': true, 'isRead': true});
  }
}
