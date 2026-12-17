import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ReservationCancellationRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const backendUrl = String.fromEnvironment(
    'TIMETABLE_API_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );

  // ==========================================
  // AUTHENTICATED API REQUEST
  // ==========================================

  Future<Map<String, dynamic>> post({
    required String reservationId,
    required String action,
    required Map<String, dynamic> payload,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Login required.');
    }

    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(reservationId)) {
      throw Exception('Invalid reservation ID.');
    }

    if (!kIsWeb && !backendUrl.startsWith('https://')) {
      throw Exception(
        'Use the web portal. Mobile access '
        'requires a deployed HTTPS backend.',
      );
    }

    final token = await user.getIdToken();

    if (token == null || _auth.currentUser?.uid != user.uid) {
      throw Exception('Login session changed.');
    }

    final baseUrl = backendUrl.replaceFirst(RegExp(r'/+$'), '');

    final response = await http
        .post(
          Uri.parse('$baseUrl/reservations/$reservationId/$action'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'Unexpected backend response: '
        '${response.statusCode}',
      );
    }

    if (response.statusCode != 200) {
      throw Exception(
        data is Map
            ? data['error']?.toString() ?? 'Request failed.'
            : 'Request failed.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw Exception('Invalid backend response.');
    }

    return data;
  }

  // ==========================================
  // CANCEL RESERVATION
  // ==========================================

  Future<String> cancel({
    required String reservationId,
    required String reason,
  }) async {
    final value = reason.trim();

    if (value.isEmpty || value.length > 1000) {
      throw Exception('Enter a valid cancellation reason.');
    }

    final result = await post(
      reservationId: reservationId,
      action: 'cancel',
      payload: {'reason': value},
    );

    if (result['status'] != 'cancelled') {
      throw Exception('Unable to confirm cancellation.');
    }

    return result['message']?.toString() ??
        'Reservation cancelled successfully.';
  }

  // ==========================================
  // ADMIN APPROVAL OR REJECTION
  // ==========================================

  Future<String> decide({
    required String reservationId,
    required String decision,
    required String note,
  }) async {
    if (!['approved', 'rejected'].contains(decision)) {
      throw Exception('Invalid decision.');
    }

    if (note.trim().length > 1000) {
      throw Exception('Decision note is too long.');
    }

    if (decision == 'rejected' && note.trim().isEmpty) {
      throw Exception('Rejection reason is required.');
    }

    final result = await post(
      reservationId: reservationId,
      action: 'decision',
      payload: {'decision': decision, 'note': note.trim()},
    );

    if (result['status'] != decision) {
      throw Exception('Unable to confirm reservation decision.');
    }

    return 'Reservation $decision successfully.';
  }
}
