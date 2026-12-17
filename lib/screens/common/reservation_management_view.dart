import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../repositories/reservation_cancellation_repository.dart';

import 'reservation_cancel_button.dart';

class ReservationManagementView extends StatefulWidget {
  final bool isAdmin;

  const ReservationManagementView({super.key, required this.isAdmin});

  @override
  State<ReservationManagementView> createState() =>
      _ReservationManagementViewState();
}

class _ReservationManagementViewState extends State<ReservationManagementView> {
  final FirebaseFirestore db = FirebaseFirestore.instance;

  final FirebaseAuth auth = FirebaseAuth.instance;

  final repository = ReservationCancellationRepository();

  final searchController = TextEditingController();

  final Set<String> processing = {};

  final Map<String, Future<String>> requesterNames = {};

  Stream<QuerySnapshot<Map<String, dynamic>>>? reservationStream;

  String selectedFilter = 'all';

  Color get primaryColor => UiPalette.of(context).primary;

  Color get backgroundColor => UiPalette.of(context).background;

  @override
  void initState() {
    super.initState();

    final user = auth.currentUser;

    if (user == null) return;

    Query<Map<String, dynamic>> query = db.collection('reservations');

    if (!widget.isAdmin) {
      query = query.where('requestedBy', isEqualTo: user.uid);
    }

    reservationStream = query.snapshots(includeMetadataChanges: true);
  }

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }

  // ==========================================
  // TIMESTAMP HELPERS
  // ==========================================

  DateTime? dateTime(dynamic value) {
    return value is Timestamp ? value.toDate() : null;
  }

  String dateLabel(dynamic value) {
    final date = dateTime(value);

    if (date == null) return 'Unavailable';

    final local = date.toUtc().add(const Duration(hours: 5));

    return '${local.day}/${local.month}/${local.year}';
  }

  String timeLabel(dynamic value) {
    final date = dateTime(value);

    if (date == null) return '--';

    final local = date.toUtc().add(const Duration(hours: 5));

    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;

    final minute = local.minute.toString().padLeft(2, '0');

    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  String text(Map<String, dynamic> data, String key) {
    return data[key]?.toString() ?? '';
  }

  // ==========================================
  // STATUS COLORS
  // ==========================================

  Color statusColor(String status) {
    switch (status) {
      case 'approved':
        return UiPalette.of(context).success;

      case 'pending':
        return UiPalette.of(context).warning;

      case 'rejected':
        return UiPalette.of(context).error;

      case 'cancelled':
        return UiPalette.of(context).muted;

      default:
        return UiPalette.of(context).muted;
    }
  }

  // ==========================================
  // USER FEEDBACK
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
  // LOAD REQUESTER NAME FOR ADMIN
  // ==========================================

  Future<String> requesterName(String uid) {
    if (uid.isEmpty || uid.contains('/')) {
      return Future.value('Unknown requester');
    }

    return requesterNames.putIfAbsent(uid, () async {
      try {
        final snapshot = await db.collection('users').doc(uid).get();

        return snapshot.data()?['fullName']?.toString() ?? 'Unknown requester';
      } catch (_) {
        return 'Unknown requester';
      }
    });
  }

  // ==========================================
  // APPROVAL / REJECTION DIALOG
  // ==========================================

  Future<void> decideReservation(
    String reservationId,
    String subject,
    String decision,
  ) async {
    if (!widget.isAdmin || processing.contains(reservationId)) {
      return;
    }

    final approving = decision == 'approved';

    final formKey = GlobalKey<FormState>();

    String note = '';

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(approving ? 'Approve Reservation' : 'Reject Reservation'),

          content: SingleChildScrollView(
            child: Form(
              key: formKey,

              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(subject),

                  const SizedBox(height: 15),

                  TextFormField(
                    maxLength: 1000,
                    maxLines: 3,

                    onChanged: (value) {
                      note = value;
                    },

                    validator: (value) {
                      if (!approving &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Rejection reason is required.';
                      }

                      return null;
                    },

                    decoration: InputDecoration(
                      labelText: approving
                          ? 'Approval Note (Optional)'
                          : 'Rejection Reason',

                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),

              child: const Text('Back'),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: approving
                    ? const Color(0xFF15803D)
                    : const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),

              onPressed: () {
                if (formKey.currentState?.validate() != true) {
                  return;
                }

                Navigator.pop(dialogContext, note.trim());
              },

              child: Text(approving ? 'Approve' : 'Reject'),
            ),
          ],
        );
      },
    );

    if (!mounted || result == null || processing.contains(reservationId)) {
      return;
    }

    setState(() {
      processing.add(reservationId);
    });

    try {
      final message = await repository.decide(
        reservationId: reservationId,

        decision: decision,

        note: result,
      );

      showMessage(message);
    } catch (error) {
      showMessage(
        error.toString().replaceFirst('Exception: ', ''),

        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          processing.remove(reservationId);
        });
      }
    }
  }

  // ==========================================
  // STATISTICS CARD
  // ==========================================

  Widget statisticsCard(String label, int count, Color color) {
    return SizedBox(
      width: 160,

      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(17),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                label,

                style: TextStyle(
                  fontSize: 14,
                  color: UiPalette.of(context).muted,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                count.toString(),

                style: TextStyle(
                  color: color,
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // SUMMARY STATISTICS
  // ==========================================

  Widget summary(List<QueryDocumentSnapshot<Map<String, dynamic>>> records) {
    int count(String status) {
      return records
          .where((record) => record.data()['status'] == status)
          .length;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,

      children: [
        statisticsCard('Total', records.length, primaryColor),

        statisticsCard(
          'Pending',
          count('pending'),
          UiPalette.of(context).warning,
        ),

        statisticsCard(
          'Approved',
          count('approved'),
          UiPalette.of(context).success,
        ),

        statisticsCard(
          'Rejected',
          count('rejected'),
          UiPalette.of(context).error,
        ),

        statisticsCard(
          'Cancelled',
          count('cancelled'),
          UiPalette.of(context).muted,
        ),
      ],
    );
  }

  // ==========================================
  // SEARCH AND STATUS FILTERS
  // ==========================================

  Widget filters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        TextField(
          controller: searchController,

          onChanged: (_) => setState(() {}),

          decoration: InputDecoration(
            hintText:
                'Search subject, classroom, '
                'teacher or section',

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

        const SizedBox(height: 12),

        Wrap(
          spacing: 8,

          runSpacing: 8,

          children: [
            for (final status in [
              'all',
              'pending',
              'approved',
              'rejected',
              'cancelled',
            ])
              ChoiceChip(
                label: Text(status[0].toUpperCase() + status.substring(1)),

                selected: selectedFilter == status,

                onSelected: (_) {
                  setState(() {
                    selectedFilter = status;
                  });
                },
              ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // RESERVATION DETAIL ROW
  // ==========================================

  Widget detail(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: primaryColor, size: 18),

          const SizedBox(width: 9),

          Expanded(child: Text('$label: $value')),
        ],
      ),
    );
  }

  // ==========================================
  // RESERVATION CARD
  // ==========================================

  Widget reservationCard(
    QueryDocumentSnapshot<Map<String, dynamic>> record,
    bool fresh,
  ) {
    final data = record.data();

    final status = text(data, 'status');

    final color = statusColor(status);

    final subject = text(data, 'subject');

    final roomNumber = text(data, 'roomNumber');

    final start = dateTime(data['startAt']);

    final future = start != null && start.isAfter(DateTime.now());

    final busy = processing.contains(record.id);

    final canDecide = fresh && !busy;

    final decisionNote = text(data, 'decisionNote');

    final cancellationReason = text(data, 'cancellationReason');

    return Card(
      key: ValueKey(record.id),

      margin: const EdgeInsets.only(bottom: 15),

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Expanded(
                  child: Text(
                    subject.isEmpty ? 'Classroom Reservation' : subject,

                    style: const TextStyle(
                      fontSize: 20,

                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Chip(
                  backgroundColor: color.withValues(alpha: 0.12),

                  side: BorderSide.none,

                  label: Text(
                    status.toUpperCase(),

                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            detail(Icons.meeting_room_outlined, 'Classroom', roomNumber),

            detail(Icons.person_outline, 'Teacher', text(data, 'teacher')),

            detail(Icons.groups_outlined, 'Section', text(data, 'section')),

            detail(Icons.people_outline, 'Students', text(data, 'attendees')),

            detail(
              Icons.calendar_today_outlined,
              'Date',
              dateLabel(data['startAt']),
            ),

            detail(
              Icons.access_time,
              'Time',
              '${timeLabel(data['startAt'])}'
                  ' - '
                  '${timeLabel(data['endAt'])} PKT',
            ),

            detail(Icons.description_outlined, 'Reason', text(data, 'reason')),

            if (widget.isAdmin) ...[
              FutureBuilder<String>(
                future: requesterName(text(data, 'requestedBy')),

                builder: (context, snapshot) {
                  return detail(
                    Icons.account_circle_outlined,
                    'Requested by',
                    snapshot.data ?? 'Loading requester...',
                  );
                },
              ),

              detail(
                Icons.badge_outlined,
                'Requester role',
                text(data, 'requesterRole'),
              ),
            ],

            if (decisionNote.isNotEmpty)
              detail(Icons.notes, 'Decision note', decisionNote),

            // ==================================
            // CANCELLED RESERVATION DETAILS
            // ==================================
            if (status == 'cancelled') ...[
              const Divider(),

              detail(
                Icons.event_busy,
                'Cancellation reason',
                cancellationReason,
              ),

              detail(
                Icons.person_off_outlined,
                'Cancelled by role',
                text(data, 'cancelledByRole'),
              ),

              detail(
                Icons.history,
                'Previous status',
                text(data, 'previousStatus'),
              ),

              detail(
                Icons.calendar_today_outlined,
                'Cancelled on',
                dateLabel(data['cancelledAt']),
              ),

              if (data['previousStatus'] == 'approved')
                Text(
                  'Confirmed classroom booking released.',

                  style: TextStyle(
                    color: UiPalette.of(context).success,

                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],

            // ==================================
            // PENDING STATUS MESSAGE
            // ==================================
            if (!widget.isAdmin && status == 'pending')
              Padding(
                padding: EdgeInsets.only(top: 6),

                child: Text(
                  'Waiting for administrator approval.',

                  style: TextStyle(color: UiPalette.of(context).warning),
                ),
              ),

            // ==================================
            // RESERVATION ACTIONS
            // ==================================
            if (status == 'pending' || status == 'approved') ...[
              const Divider(height: 25),

              if (!future)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),

                  child: Text(
                    'The scheduled start time has passed.',

                    style: TextStyle(color: UiPalette.of(context).muted),
                  ),
                ),

              Wrap(
                spacing: 10,

                runSpacing: 10,

                children: [
                  if (widget.isAdmin && status == 'pending') ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF15803D),
                        foregroundColor: Colors.white,
                      ),

                      onPressed: canDecide && future
                          ? () => decideReservation(
                              record.id,
                              subject,
                              'approved',
                            )
                          : null,

                      icon: const Icon(Icons.check),

                      label: const Text('Approve'),
                    ),

                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: UiPalette.of(context).error,
                      ),

                      onPressed: canDecide
                          ? () => decideReservation(
                              record.id,
                              subject,
                              'rejected',
                            )
                          : null,

                      icon: const Icon(Icons.close),

                      label: const Text('Reject'),
                    ),
                  ],

                  ReservationCancelButton(
                    key: ValueKey('cancel_${record.id}'),

                    reservationId: record.id,

                    subject: subject,

                    roomNumber: roomNumber,

                    status: status,

                    startAt: start,

                    enabled: fresh && !busy,
                  ),
                ],
              ),
            ],

            if (busy)
              const Padding(
                padding: EdgeInsets.only(top: 12),

                child: LinearProgressIndicator(),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget emptyState() {
    return Padding(
      padding: EdgeInsets.all(35),

      child: Column(
        children: [
          Icon(
            Icons.event_note_outlined,
            size: 65,
            color: UiPalette.of(context).muted,
          ),

          SizedBox(height: 15),

          Text(
            'No reservations found',

            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          SizedBox(height: 8),

          Text(
            'Your matching reservations will appear here.',

            textAlign: TextAlign.center,

            style: TextStyle(color: UiPalette.of(context).muted),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      appBar: AppBar(
        backgroundColor: primaryColor,

        foregroundColor: UiPalette.of(context).onPrimary,

        title: Text(widget.isAdmin ? 'Manage Reservations' : 'My Reservations'),
      ),

      body: reservationStream == null
          ? const Center(child: Text('Please log in.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: reservationStream,

              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Unable to load reservations.'),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final fresh =
                    !snapshot.data!.metadata.isFromCache &&
                    !snapshot.data!.metadata.hasPendingWrites;

                final records = snapshot.data!.docs.toList();

                records.sort((a, b) {
                  final first = dateTime(a.data()['createdAt']);

                  final second = dateTime(b.data()['createdAt']);

                  return (second?.millisecondsSinceEpoch ?? 0).compareTo(
                    first?.millisecondsSinceEpoch ?? 0,
                  );
                });

                final search = searchController.text.trim().toLowerCase();

                final filtered = records.where((record) {
                  final data = record.data();

                  final status = text(data, 'status');

                  if (selectedFilter != 'all' && status != selectedFilter) {
                    return false;
                  }

                  final searchable = [
                    text(data, 'subject'),
                    text(data, 'teacher'),
                    text(data, 'section'),
                    text(data, 'roomNumber'),
                    text(data, 'reason'),
                    text(data, 'requestedBy'),
                    status,
                  ].join(' ').toLowerCase();

                  return searchable.contains(search);
                }).toList();

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),

                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),

                      itemCount: filtered.length + 1,

                      itemBuilder: (context, index) {
                        if (index > 0) {
                          return reservationCard(filtered[index - 1], fresh);
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            Text(
                              widget.isAdmin
                                  ? 'Reservation Management'
                                  : 'My Classroom Reservations',

                              style: const TextStyle(
                                fontSize: 23,

                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 15),

                            if (!fresh)
                              const Card(
                                child: ListTile(
                                  leading: Icon(Icons.cloud_off),

                                  title: Text('Showing cached information'),

                                  subtitle: Text(
                                    'Actions are disabled until '
                                    'the server data is synchronized.',
                                  ),
                                ),
                              ),

                            summary(records),

                            const SizedBox(height: 20),

                            filters(),

                            const SizedBox(height: 20),

                            Text(
                              '${filtered.length} Reservations',

                              style: const TextStyle(
                                fontSize: 18,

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
