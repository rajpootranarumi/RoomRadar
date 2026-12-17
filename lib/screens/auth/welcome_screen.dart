import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import '../../widgets/portal_card.dart';
import '../../widgets/auth_layout.dart';
import '../common/appearance_settings_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('RoomRadar Pro'),
        actions: [
          IconButton(
            tooltip: 'Appearance settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const AppearanceSettingsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: AuthLayout(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),

          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),

                decoration: BoxDecoration(
                  color: UiPalette.of(context).tint,

                  borderRadius: BorderRadius.circular(24),
                ),

                child: Icon(
                  Icons.calendar_month_rounded,
                  size: 65,
                  color: UiPalette.of(context).primary,
                ),
              ),

              const SizedBox(height: 20),

              Text(
                'RoomRadar Pro',
                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: UiPalette.of(context).primary,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Your campus. Your schedule.',
                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 16,
                  color: UiPalette.of(context).muted,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                'COMSATS University Islamabad\n'
                'Sahiwal Campus',

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 13,
                  color: UiPalette.of(context).muted,
                ),
              ),

              const SizedBox(height: 32),

              Align(
                alignment: Alignment.centerLeft,

                child: Text(
                  'Select your portal',

                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: UiPalette.of(context).text,
                  ),
                ),
              ),

              const SizedBox(height: 15),

              PortalCard(
                title: 'Student Portal',
                subtitle: 'Timetable and makeup lectures',
                icon: Icons.school_rounded,

                onTap: () {
                  Navigator.pushNamed(context, '/student-login');
                },
              ),

              const SizedBox(height: 10),

              PortalCard(
                title: 'Faculty Portal',
                subtitle: 'Scheduling and reservations',
                icon: Icons.badge_rounded,

                onTap: () {
                  Navigator.pushNamed(context, '/faculty-login');
                },
              ),

              const SizedBox(height: 10),

              PortalCard(
                title: 'Administrator',
                subtitle: 'University management',
                icon: Icons.admin_panel_settings,

                onTap: () {
                  Navigator.pushNamed(context, '/admin-login');
                },
              ),

              const SizedBox(height: 26),

              Divider(color: UiPalette.of(context).outline),

              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,

                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: UiPalette.of(context).muted,
                  ),

                  SizedBox(width: 6),

                  Flexible(
                    child: Text(
                      'Academic Scheduling Platform',

                      style: TextStyle(
                        fontSize: 12,
                        color: UiPalette.of(context).muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
