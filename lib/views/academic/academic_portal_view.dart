import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../../controllers/academic_controller.dart';
import '../../models/academic_record.dart';
import '../../services/notification_service.dart';
import '../../utils/academic_types.dart';

import 'academic_editor_view.dart';

class AcademicPortalView extends StatefulWidget {
  final String uid;
  final String role;
  final bool embedded;

  const AcademicPortalView({
    super.key,
    required this.uid,
    required this.role,
    this.embedded = false,
  });

  @override
  State<AcademicPortalView> createState() => _AcademicPortalViewState();
}

class _AcademicPortalViewState extends State<AcademicPortalView> {
  late final AcademicController controller;

  late Stream<List<AcademicRecord>> primaryStream;

  Stream<List<AcademicRecord>>? personalStream;

  String selectedType = 'all';

  bool enablingNotifications = false;

  Color get primary => UiPalette.of(context).primary;

  @override
  void initState() {
    super.initState();

    controller = AcademicController(uid: widget.uid, role: widget.role);

    // Initialize streams once
    primaryStream = controller.primaryStream();

    if (!controller.canManage) {
      personalStream = controller.personalStream();
    }
  }

  void refreshRecords() {
    setState(() {
      primaryStream = controller.primaryStream();

      if (!controller.canManage) {
        personalStream = controller.personalStream();
      }
    });
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // ==========================================
  // CREATE OR EDIT
  // ==========================================

  Future<void> openEditor([AcademicRecord? record]) async {
    if (controller.isSaving.value) return;

    final saved = await Navigator.push<bool>(
      context,

      MaterialPageRoute(
        builder: (_) =>
            AcademicEditorView(controller: controller, record: record),
      ),
    );

    if (saved == true && mounted) {
      showMessage(
        record == null
            ? 'Record published successfully.'
            : 'Record updated successfully.',
      );
    }
  }

  // ==========================================
  // DELETE
  // ==========================================

  Future<void> deleteRecord(AcademicRecord record) async {
    if (controller.isSaving.value) return;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Academic Record'),

        content: Text('Permanently delete "${record.title}"?'),

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },

            child: const Text('Cancel'),
          ),

          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },

            child: Text(
              'Delete',
              style: TextStyle(color: UiPalette.of(context).error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await controller.delete(record);

    showMessage(error ?? 'Record deleted successfully.');
  }

  // ==========================================
  // ENABLE FCM NOTIFICATIONS
  // ==========================================

  Future<void> enableNotifications() async {
    if (enablingNotifications) return;

    setState(() {
      enablingNotifications = true;
    });

    final error = await NotificationService().enable();

    if (!mounted) return;

    setState(() {
      enablingNotifications = false;
    });

    showMessage(error ?? 'Push notifications enabled.');
  }

  // ==========================================
  // CATEGORY ICON
  // ==========================================

  IconData categoryIcon(String type) {
    switch (type) {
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
        return Icons.bar_chart;

      default:
        return Icons.school_outlined;
    }
  }

  // ==========================================
  // RECORD CARD
  // ==========================================

  Widget recordCard(AcademicRecord record) {
    return Card(
      elevation: 2,

      margin: const EdgeInsets.only(bottom: 14),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: UiPalette.of(context).tint,

                  child: Icon(categoryIcon(record.type), color: primary),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    record.title,

                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),

                if (controller.canEdit(record))
                  Obx(
                    () => PopupMenuButton<String>(
                      enabled: !controller.isSaving.value,

                      onSelected: (value) {
                        if (value == 'edit') {
                          openEditor(record);
                        }

                        if (value == 'delete') {
                          deleteRecord(record);
                        }
                      },

                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit Record'),
                        ),

                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete Record'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 15),

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: [
                Chip(label: Text(AcademicTypes.label(record.type))),

                if (record.audience != 'all')
                  const Chip(
                    avatar: Icon(Icons.lock_outline, size: 17),

                    label: Text('Private Record'),
                  ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              'Course: ${record.course}',

              style: const TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            Text(record.details),

            const SizedBox(height: 15),

            Row(
              children: [
                Icon(Icons.calendar_month, size: 18, color: primary),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    '${AcademicTypes.dateLabel(record.type)}: '
                    '${AcademicTypes.formatDate(record.eventAt)}',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // REAL-TIME RECORD LIST
  // ==========================================

  Widget recordList(Stream<List<AcademicRecord>> stream) {
    return StreamBuilder<List<AcademicRecord>>(
      stream: stream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  const Icon(Icons.cloud_off_outlined, size: 55),

                  const SizedBox(height: 15),

                  Text(
                    'Unable to load records.\n'
                    '${snapshot.error}',

                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 12),

                  ElevatedButton(
                    onPressed: refreshRecords,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final records = snapshot.data!
            .where(
              (record) => selectedType == 'all' || record.type == selectedType,
            )
            .toList();

        if (records.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(
                  Icons.inbox_outlined,
                  size: 70,
                  color: UiPalette.of(context).muted,
                ),

                SizedBox(height: 15),

                Text('No Academic Records Found'),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),

          itemCount: records.length,

          itemBuilder: (context, index) {
            return recordCard(records[index]);
          },
        );
      },
    );
  }

  // ==========================================
  // CATEGORY FILTER
  // ==========================================

  Widget categoryFilter() {
    return Padding(
      padding: const EdgeInsets.all(16),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Filter Academic Records',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: selectedType,

            decoration: const InputDecoration(
              hintText: 'Select category',
              border: OutlineInputBorder(),
            ),

            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('All Categories'),
              ),

              ...AcademicTypes.labels.entries.map(
                (entry) => DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                ),
              ),
            ],

            onChanged: (value) {
              if (value == null) return;

              setState(() {
                selectedType = value;
              });
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MANAGEMENT SCREEN
  // ==========================================

  Widget managementView() {
    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Academic Management'),
              backgroundColor: primary,
              foregroundColor: UiPalette.of(context).onPrimary,

              automaticallyImplyLeading: false,

              actions: [
                IconButton(
                  onPressed: refreshRecords,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primary,
        foregroundColor: UiPalette.of(context).onPrimary,

        onPressed: () => openEditor(),

        icon: const Icon(Icons.add),

        label: const Text('Publish'),
      ),

      body: Column(
        children: [
          if (widget.embedded)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: refreshRecords,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh records'),
              ),
            ),
          categoryFilter(),

          Expanded(child: recordList(primaryStream)),
        ],
      ),
    );
  }

  // ==========================================
  // STUDENT SCREEN
  // ==========================================

  Widget studentView() {
    return DefaultTabController(
      length: 2,

      child: Scaffold(
        backgroundColor: UiPalette.of(context).background,

        appBar: widget.embedded
            ? null
            : AppBar(
                title: const Text('Academic Updates'),
                backgroundColor: primary,
                foregroundColor: UiPalette.of(context).onPrimary,

                automaticallyImplyLeading: false,

                actions: [
                  IconButton(
                    onPressed: refreshRecords,
                    icon: const Icon(Icons.refresh),
                  ),
                ],

                bottom: TabBar(
                  labelColor: UiPalette.of(context).onPrimary,
                  unselectedLabelColor: UiPalette.of(context).onPrimary
                      .withValues(alpha: 0.88),
                  indicatorColor: UiPalette.of(context).onPrimary,

                  tabs: [
                    Tab(text: 'Campus Updates'),
                    Tab(text: 'My Records'),
                  ],
                ),
              ),

        body: Column(
          children: [
            if (widget.embedded) ...[
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: refreshRecords,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh records'),
                ),
              ),
              const TabBar(
                tabs: [
                  Tab(text: 'Campus Updates'),
                  Tab(text: 'My Records'),
                ],
              ),
            ],
            categoryFilter(),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),

              child: SizedBox(
                width: double.infinity,

                child: OutlinedButton.icon(
                  onPressed: enablingNotifications ? null : enableNotifications,

                  icon: const Icon(Icons.notifications_active_outlined),

                  label: Text(
                    enablingNotifications
                        ? 'Enabling Notifications...'
                        : 'Enable Push Notifications',
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            Expanded(
              child: TabBarView(
                children: [
                  recordList(primaryStream),

                  recordList(personalStream!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return controller.canManage ? managementView() : studentView();
  }
}
