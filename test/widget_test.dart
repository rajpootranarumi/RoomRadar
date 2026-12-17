import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roomradar/screens/auth/welcome_screen.dart';

void main() {
  testWidgets('RoomRadar welcome screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.text('Student Portal'), findsOneWidget);

    expect(find.text('Faculty Portal'), findsOneWidget);

    expect(find.text('Administrator'), findsOneWidget);
  });
}
