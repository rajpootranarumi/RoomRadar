import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../repositories/reservation_cancellation_repository.dart';

class ReservationCancelButton extends StatefulWidget {
  final String reservationId;
  final String subject;
  final String roomNumber;
  final String status;
  final DateTime? startAt;

  final bool enabled;

  const ReservationCancelButton({
    super.key,
    required this.reservationId,
    required this.subject,
    required this.roomNumber,
    required this.status,
    required this.startAt,
    this.enabled = true,
  });

  @override
  State<ReservationCancelButton> createState() =>
      _ReservationCancelButtonState();
}

class _ReservationCancelButtonState extends State<ReservationCancelButton> {
  final repository = ReservationCancellationRepository();

  bool processing = false;

  bool get canCancel =>
      widget.enabled &&
      !processing &&
      ['pending', 'approved'].contains(widget.status) &&
      widget.startAt != null &&
      widget.startAt!.isAfter(DateTime.now());

  // ==========================================
  // CANCELLATION DIALOG
  // ==========================================

  Future<void> cancelReservation() async {
    if (!canCancel) return;

    final formKey = GlobalKey<FormState>();

    String reason = '';

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Cancel Reservation'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.subject,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 8),

                  Text('Classroom: ${widget.roomNumber}'),

                  const SizedBox(height: 12),

                  Text(
                    widget.status == 'approved'
                        ? 'This will release the confirmed '
                              'classroom booking.'
                        : 'This pending reservation '
                              'request will be withdrawn.',
                  ),

                  const SizedBox(height: 15),

                  Text(
                    'This action cannot be undone.',
                    style: TextStyle(
                      color: UiPalette.of(context).error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 15),

                  TextFormField(
                    maxLength: 1000,
                    maxLines: 3,
                    onChanged: (value) {
                      reason = value;
                    },
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter a reason.';
                      }

                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Cancellation Reason',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Keep Reservation'),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),

              onPressed: () {
                if (formKey.currentState?.validate() != true) {
                  return;
                }

                Navigator.pop(dialogContext, reason.trim());
              },

              child: const Text('Confirm Cancellation'),
            ),
          ],
        );
      },
    );

    if (result == null || !mounted || !canCancel) {
      return;
    }

    setState(() {
      processing = true;
    });

    try {
      final message = await repository.cancel(
        reservationId: widget.reservationId,
        reason: result,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF15803D),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          processing = false;
        });
      }
    }
  }

  // ==========================================
  // CANCEL BUTTON
  // ==========================================

  @override
  Widget build(BuildContext context) {
    if (!['pending', 'approved'].contains(widget.status)) {
      return const SizedBox.shrink();
    }

    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: UiPalette.of(context).error,
      ),
      onPressed: canCancel ? cancelReservation : null,
      icon: processing
          ? const SizedBox(
              height: 17,
              width: 17,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.event_busy),
      label: Text(processing ? 'Cancelling...' : 'Cancel Reservation'),
    );
  }
}
