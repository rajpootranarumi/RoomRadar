import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/confirmed_booking.dart';
import '../models/availability_model.dart';

class BookingScheduleRepository {
  BookingScheduleRepository._();

  static final instance = BookingScheduleRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ==========================================
  // DAILY CONFIRMED BOOKINGS DOCUMENT
  // ==========================================

  DocumentReference<Map<String, dynamic>> documentForDate(DateTime date) {
    return _db.collection('reservation_day_locks').doc(bookingDateKey(date));
  }

  // ==========================================
  // VALIDATE AND PARSE BOOKING LEDGER
  // ==========================================

  List<ConfirmedBooking> parseBookings(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    // A server-confirmed missing document means
    // there are no confirmed bookings for this date.

    if (!document.exists) {
      return [];
    }

    final data = document.data();

    if (data == null || data['date'] != document.id) {
      throw const FormatException('Invalid daily booking ledger.');
    }

    final bookings = data['bookings'];

    if (bookings is! List) {
      throw const FormatException('Confirmed bookings are unavailable.');
    }

    return bookings.map((item) {
      if (item is! Map) {
        throw const FormatException('Invalid booking record.');
      }

      return ConfirmedBooking.fromMap(Map<String, dynamic>.from(item));
    }).toList();
  }

  // ==========================================
  // READ FRESH CONFIRMED BOOKINGS
  // ==========================================

  Future<List<ConfirmedBooking>> loadBookings(DateTime date) async {
    final document = await documentForDate(date)
        .get(const GetOptions(source: Source.server));

    return parseBookings(document);
  }

  // ==========================================
  // REAL-TIME CONFIRMED BOOKINGS LISTENER
  // ==========================================

  Stream<AvailabilityFeed<List<ConfirmedBooking>>> watchBookings(
    DateTime date,
  ) {
    return documentForDate(date).snapshots(includeMetadataChanges: true).map((
      document,
    ) {
      final fresh =
          !document.metadata.isFromCache && !document.metadata.hasPendingWrites;

      return AvailabilityFeed<List<ConfirmedBooking>>(
        data: parseBookings(document),

        fresh: fresh,
      );
    });
  }
}
