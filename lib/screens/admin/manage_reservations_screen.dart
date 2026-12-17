import 'package:flutter/material.dart';

import '../common/reservation_management_view.dart';

class ManageReservationsScreen extends StatelessWidget {
  const ManageReservationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ReservationManagementView(isAdmin: true);
  }
}
