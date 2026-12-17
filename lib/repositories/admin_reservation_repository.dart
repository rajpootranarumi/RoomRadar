import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AdminReservationRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const backendUrl = String.fromEnvironment(
    'TIMETABLE_API_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );

  // ==========================================
  // WATCH ALL RESERVATIONS
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>> watchReservations() {
    return _db
        .collection('reservations')
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // GET REQUESTER NAME
  // ==========================================

  Future<String> getRequesterName(String uid) async {
    final snapshot = await _db.collection('users').doc(uid).get();

    return snapshot.data()?['fullName']?.toString() ?? 'Unknown requester';
  }

  // ==========================================
  // PROCESS RESERVATION DECISION
  // ==========================================

  Future<String> decide({
    required String reservationId,
    required String decision,
    required String note,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Administrator login required.');
    }

    if (!kIsWeb && !backendUrl.startsWith('https://')) {
      throw Exception(
        'For now, use the administrator web portal. '
        'Mobile approval requires a deployed HTTPS backend.',
      );
    }

    final token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to obtain authentication token.');
    }

    final baseUrl = backendUrl.replaceFirst(RegExp(r'/+$'), '');

    final uri = Uri.parse('$baseUrl/reservations/$reservationId/decision');

    final response = await http
        .post(
          uri,

          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },

          body: jsonEncode({'decision': decision, 'note': note}),
        )
        .timeout(const Duration(seconds: 60));

    final dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'Unexpected backend response: '
        '${response.statusCode}',
      );
    }

    if (response.statusCode != 200) {
      final message = data is Map ? data['error']?.toString() : null;

      throw Exception(message ?? 'Reservation operation failed.');
    }

    if (data is! Map || data['status'] != decision) {
      throw Exception('Unable to verify reservation decision.');
    }

    return data['message']?.toString() ?? 'Reservation processed successfully.';
  }
}
