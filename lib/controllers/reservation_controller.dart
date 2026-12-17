import 'package:get/get.dart';

import '../models/reservation_model.dart';
import '../models/timetable_version.dart';

import '../repositories/reservation_repository.dart';

class ReservationController extends GetxController {
  final repository = ReservationRepository.instance;

  final isLoading = false.obs;

  // ==========================================
  // LOAD ACTIVE TIMETABLE
  // ==========================================

  Future<TimetableVersion> loadTimetable() {
    return repository.loadActiveTimetable();
  }

  // ==========================================
  // SEARCH SUITABLE CLASSROOMS
  // ==========================================

  Future<List<ReservationRoom>> searchRooms(ReservationPlan plan) async {
    if (isLoading.value) {
      throw Exception('Another operation is in progress.');
    }

    isLoading.value = true;

    try {
      plan.validate();

      return await repository.findRooms(plan);
    } finally {
      isLoading.value = false;
    }
  }

  // ==========================================
  // SUBMIT REQUEST
  // ==========================================

  Future<String> submitRequest({
    required ReservationPlan plan,
    required ReservationRoom room,
  }) async {
    if (isLoading.value) {
      throw Exception('Another operation is in progress.');
    }

    isLoading.value = true;

    try {
      return await repository.submitRequest(plan: plan, selectedRoom: room);
    } finally {
      isLoading.value = false;
    }
  }

  // ==========================================
  // RESERVATION HISTORY
  // ==========================================

  Stream<List<ReservationModel>> watchMyReservations() {
    return repository.watchMyReservations();
  }
}
