import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../models/app_notification.dart';
import '../../repositories/notification_repository.dart';
import '../../services/notification_service.dart';

import '../admin/manage_reservations_screen.dart';

import 'my_reservations_screen.dart';

class NotificationCenterScreen extends StatefulWidget {
  final String uid;
  final String role;

  final VoidCallback onOpenAcademics;

  const NotificationCenterScreen({
    super.key,
    required this.uid,
    required this.role,
    required this.onOpenAcademics,
  });

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final repository = NotificationRepository.instance;

  final notificationService = NotificationService();

  final searchController = TextEditingController();

  late final Stream<List<AppNotification>> notificationStream;

  String selectedFilter = 'All';

  bool enablingNotifications = false;

  bool processing = false;

  Color get primaryColor => UiPalette.of(context).primary;

  Color get backgroundColor => UiPalette.of(context).background;

  @override
  void initState() {
    super.initState();

    notificationStream = repository.watchNotifications(widget.uid);
  }

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }

  // ==========================================
  // SHOW FEEDBACK
  // ==========================================

  void showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),

        backgroundColor: error
            ? const Color(0xFFB91C1C)
            : const Color(0xFF15803D),
      ),
    );
  }

  // ==========================================
  // ENABLE PUSH NOTIFICATIONS
  // ==========================================

  Future<void> enableNotifications() async {
    if (enablingNotifications) return;

    setState(() {
      enablingNotifications = true;
    });

    try {
      notificationService.prepare(widget.uid);

      final error = await notificationService.enable();

      showMessage(
        error ?? 'Push notifications enabled successfully.',

        error: error != null,
      );
    } finally {
      if (mounted) {
        setState(() {
          enablingNotifications = false;
        });
      }
    }
  }

  // ==========================================
  // MARK INDIVIDUAL NOTIFICATION AS READ
  // ==========================================

  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;

    try {
      await repository.markAsRead(widget.uid, notification.id);
    } catch (e) {
      showMessage('Unable to mark notification as read.', error: true);
    }
  }

  // ==========================================
  // MARK ALL NOTIFICATIONS AS READ
  // ==========================================

  Future<void> markAllRead(List<AppNotification> records) async {
    if (processing) return;

    setState(() {
      processing = true;
    });

    try {
      await repository.markAllAsRead(widget.uid, records);

      showMessage('All loaded notifications marked as read.');
    } catch (e) {
      showMessage('Unable to mark all notifications as read.', error: true);
    } finally {
      if (mounted) {
        setState(() {
          processing = false;
        });
      }
    }
  }

  // ==========================================
  // DELETE NOTIFICATION
  // ==========================================

  Future<void> deleteNotification(AppNotification notification) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Notification'),

          content: const Text('Remove this notification from your inbox?'),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),

              child: const Text('Cancel'),
            ),

            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),

              child: Text(
                'Delete',
                style: TextStyle(color: UiPalette.of(context).error),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await repository.deleteNotification(widget.uid, notification.id);

      showMessage('Notification removed.');
    } catch (e) {
      showMessage('Unable to delete notification.', error: true);
    }
  }

  // ==========================================
  // OPEN NOTIFICATION'S RELATED MODULE
  // ==========================================

  Future<void> openNotification(AppNotification notification) async {
    await markRead(notification);

    if (!mounted) return;

    if (notification.isReservation) {
      if (widget.role == 'admin') {
        Navigator.push(
          context,

          MaterialPageRoute(builder: (_) => const ManageReservationsScreen()),
        );
      } else {
        Navigator.push(
          context,

          MaterialPageRoute(builder: (_) => const MyReservationsScreen()),
        );
      }
    } else if (notification.isAcademic) {
      Navigator.pop(context);

      widget.onOpenAcademics();
    }
  }

  // ==========================================
  // NOTIFICATION ICONS
  // ==========================================

  IconData notificationIcon(String type) {
    switch (type) {
      case 'reservation_request':
        return Icons.event_available;

      case 'reservation_approved':
        return Icons.check_circle_outline;

      case 'reservation_rejected':
        return Icons.cancel_outlined;

      case 'assignment':
        return Icons.assignment_outlined;

      case 'announcement':
        return Icons.campaign_outlined;

      case 'class_schedule':
        return Icons.schedule;

      case 'exam':
        return Icons.quiz_outlined;

      case 'attendance':
        return Icons.fact_check_outlined;

      case 'result':
        return Icons.school_outlined;

      default:
        return Icons.notifications_outlined;
    }
  }

  Color notificationColor(String type) {
    switch (type) {
      case 'reservation_approved':
        return UiPalette.of(context).success;

      case 'reservation_rejected':
        return UiPalette.of(context).error;

      case 'reservation_request':
        return UiPalette.of(context).warning;

      case 'assignment':
        return UiPalette.of(context).primary;

      case 'announcement':
        return UiPalette.of(context).secondary;

      case 'exam':
        return UiPalette.of(context).secondary;

      default:
        return primaryColor;
    }
  }

  // ==========================================
  // FILTER NOTIFICATIONS
  // ==========================================

  List<AppNotification> filterNotifications(List<AppNotification> records) {
    final query = searchController.text.trim().toLowerCase();

    return records.where((notification) {
      final matchesSearch =
          notification.title.toLowerCase().contains(query) ||
          notification.body.toLowerCase().contains(query);

      if (!matchesSearch) return false;

      switch (selectedFilter) {
        case 'Unread':
          return !notification.isRead;

        case 'Academic':
          return notification.isAcademic;

        case 'Reservations':
          return notification.isReservation;

        default:
          return true;
      }
    }).toList();
  }

  // ==========================================
  // NOTIFICATION SUMMARY
  // ==========================================

  Widget summaryCard(List<AppNotification> records) {
    final unread = records.where((notification) => !notification.isRead).length;

    return Card(
      color: primaryColor,

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Row(
          children: [
            CircleAvatar(
              radius: 27,

              backgroundColor: UiPalette.of(context).onPrimary
                  .withValues(alpha: 0.16),

              child: Icon(
                Icons.notifications_active,

                color: UiPalette.of(context).onPrimary,

                size: 30,
              ),
            ),

            const SizedBox(width: 15),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    'Notification Center',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    '${records.length} notifications'
                    ' • $unread unread',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary
                          .withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PUSH NOTIFICATION SETTINGS
  // ==========================================

  Widget settingsCard() {
    if (!notificationService.supported) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.notifications_off),

          title: Text('Push notifications unavailable'),

          subtitle: Text('Notification history is still available.'),
        ),
      );
    }

    return Card(
      child: ListTile(
        leading: Icon(
          notificationService.isRegistered
              ? Icons.notifications_active
              : Icons.notifications_outlined,

          color: notificationService.isRegistered
              ? UiPalette.of(context).success
              : primaryColor,
        ),

        title: const Text('Push Notifications'),

        subtitle: Text(
          notificationService.isRegistered
              ? 'This device is registered'
              : 'Enable instant alerts on this device',
        ),

        trailing: TextButton(
          onPressed: enablingNotifications ? null : enableNotifications,

          child: Text(
            enablingNotifications
                ? 'Enabling...'
                : notificationService.isRegistered
                ? 'Enabled'
                : 'Enable',
          ),
        ),
      ),
    );
  }

  // ==========================================
  // SEARCH AND FILTER PANEL
  // ==========================================

  Widget filterPanel() {
    return Column(
      children: [
        TextField(
          controller: searchController,

          onChanged: (_) => setState(() {}),

          decoration: InputDecoration(
            hintText: 'Search notifications',

            prefixIcon: const Icon(Icons.search),

            suffixIcon: IconButton(
              icon: const Icon(Icons.close),

              onPressed: () {
                setState(() {
                  searchController.clear();
                });
              },
            ),

            border: const OutlineInputBorder(),
          ),
        ),

        const SizedBox(height: 15),

        Align(
          alignment: Alignment.centerLeft,

          child: Wrap(
            spacing: 8,

            runSpacing: 8,

            children: [
              for (final filter in [
                'All',
                'Unread',
                'Academic',
                'Reservations',
              ])
                ChoiceChip(
                  label: Text(filter),

                  selected: selectedFilter == filter,

                  onSelected: (_) {
                    setState(() {
                      selectedFilter = filter;
                    });
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // INDIVIDUAL NOTIFICATION CARD
  // ==========================================

  Widget notificationCard(AppNotification notification) {
    final color = notificationColor(notification.type);

    return Card(
      color: notification.isRead
          ? UiPalette.of(context).surface
          : UiPalette.of(context).tint,

      margin: const EdgeInsets.only(bottom: 10),

      child: Padding(
        padding: const EdgeInsets.all(8),

        child: ListTile(
          onTap: () => openNotification(notification),

          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),

            child: Icon(notificationIcon(notification.type), color: color),
          ),

          title: Row(
            children: [
              if (!notification.isRead) ...[
                Icon(
                  Icons.circle,
                  size: 9,
                  color: UiPalette.of(context).primary,
                ),

                const SizedBox(width: 7),
              ],

              Expanded(
                child: Text(
                  notification.title,

                  style: TextStyle(
                    fontWeight: notification.isRead
                        ? FontWeight.w500
                        : FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(notification.body),

                const SizedBox(height: 8),

                Text(
                  notification.timeLabel,

                  style: TextStyle(
                    color: UiPalette.of(context).muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'read') {
                markRead(notification);
              } else if (value == 'delete') {
                deleteNotification(notification);
              }
            },

            itemBuilder: (_) => [
              if (!notification.isRead)
                const PopupMenuItem(value: 'read', child: Text('Mark as read')),

              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY NOTIFICATION STATE
  // ==========================================

  Widget emptyState() {
    return Padding(
      padding: EdgeInsets.all(40),

      child: Column(
        children: [
          Icon(
            Icons.notifications_none,
            color: UiPalette.of(context).muted,
            size: 70,
          ),

          SizedBox(height: 15),

          Text(
            'No notifications found',

            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          SizedBox(height: 8),

          Text(
            'New academic and reservation updates '
            'will appear here.',

            textAlign: TextAlign.center,

            style: TextStyle(color: UiPalette.of(context).muted),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MAIN NOTIFICATION CENTER
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      appBar: AppBar(
        backgroundColor: primaryColor,

        foregroundColor: UiPalette.of(context).onPrimary,

        title: const Text('Notifications'),
      ),

      body: StreamBuilder<List<AppNotification>>(
        stream: notificationStream,

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),

                child: Text(
                  'Unable to load notifications.\n'
                  '${snapshot.error}',

                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final records = snapshot.data!;

          final filtered = filterNotifications(records);

          final hasUnread = records.any((notification) => !notification.isRead);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),

              child: ListView.builder(
                padding: const EdgeInsets.all(16),

                itemCount: filtered.length + 1,

                itemBuilder: (context, index) {
                  if (index > 0) {
                    return notificationCard(filtered[index - 1]);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      summaryCard(records),

                      const SizedBox(height: 12),

                      settingsCard(),

                      const SizedBox(height: 18),

                      filterPanel(),

                      const SizedBox(height: 12),

                      Align(
                        alignment: Alignment.centerRight,

                        child: TextButton.icon(
                          onPressed: hasUnread && !processing
                              ? () => markAllRead(records)
                              : null,

                          icon: const Icon(Icons.done_all),

                          label: Text(
                            processing ? 'Updating...' : 'Mark all as read',
                          ),
                        ),
                      ),

                      Text(
                        '${filtered.length} Notifications',

                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      if (filtered.isEmpty) emptyState(),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
