import 'package:flutter/material.dart';

import '../../controllers/appearance_controller.dart';
import '../../ui/appearance_theme.dart';

class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  // ==========================================
  // SETTINGS SECTION
  // ==========================================

  Widget section(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: AppearanceTheme.panel(context),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(title, style: theme.textTheme.titleLarge),

          const SizedBox(height: 6),

          Text(subtitle, style: theme.textTheme.bodySmall),

          const SizedBox(height: 20),

          child,
        ],
      ),
    );
  }

  // ==========================================
  // LIGHT / DARK / SYSTEM OPTIONS
  // ==========================================

  Widget modeOptions(BuildContext context, AppearanceController controller) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,

      children: [
        modeOption(
          controller,
          ThemeMode.light,
          'Light',
          Icons.light_mode_outlined,
        ),

        modeOption(
          controller,
          ThemeMode.dark,
          'Dark',
          Icons.dark_mode_outlined,
        ),

        modeOption(
          controller,
          ThemeMode.system,
          'System',
          Icons.settings_brightness_outlined,
        ),
      ],
    );
  }

  Widget modeOption(
    AppearanceController controller,
    ThemeMode mode,
    String label,
    IconData icon,
  ) {
    return ChoiceChip(
      avatar: Icon(icon, size: 19),

      label: Text(label),

      selected: controller.preferences.mode == mode,

      onSelected: controller.saving ? null : (_) => controller.setMode(mode),
    );
  }

  // ==========================================
  // ACCENT COLOR OPTIONS
  // ==========================================

  Widget accentOptions(BuildContext context, AppearanceController controller) {
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600
            ? 3
            : constraints.maxWidth >= 300
            ? 2
            : 1;

        const gap = 12.0;

        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,

          children: [
            for (final accent in RoomRadarAccent.values)
              SizedBox(
                width: width,

                child: Material(
                  color: scheme.surface,

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),

                    side: BorderSide(
                      color: controller.preferences.accent == accent
                          ? scheme.primary
                          : scheme.outlineVariant,

                      width: controller.preferences.accent == accent ? 2 : 1,
                    ),
                  ),

                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),

                    onTap: controller.saving
                        ? null
                        : () => controller.setAccent(accent),

                    child: Padding(
                      padding: const EdgeInsets.all(12),

                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 23,

                            backgroundColor: accent.color,

                            child: controller.preferences.accent == accent
                                ? Icon(
                                    Icons.check,

                                    color:
                                        ThemeData.estimateBrightnessForColor(
                                              accent.color,
                                            ) ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Colors.black,
                                  )
                                : null,
                          ),

                          const SizedBox(height: 10),

                          Text(accent.label, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ==========================================
  // LIVE THEME PREVIEW
  // ==========================================

  Widget themePreview(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,

        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: scheme.outlineVariant),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: double.infinity,

            padding: const EdgeInsets.all(20),

            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  scheme.primary,
                  scheme.primary.withValues(alpha: 0.85),
                ],
              ),

              borderRadius: BorderRadius.circular(14),
            ),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Icon(Icons.school_outlined, color: scheme.onPrimary, size: 35),

                const SizedBox(height: 12),

                Text(
                  'Welcome to RoomRadar',

                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  'Your campus. Your schedule. Your space.',

                  style: TextStyle(color: scheme.onPrimary),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,

            padding: const EdgeInsets.all(18),

            decoration: AppearanceTheme.panel(context),

            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,

                  child: Icon(
                    Icons.calendar_month_outlined,

                    color: scheme.onPrimaryContainer,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        'Example dashboard card',

                        style: theme.textTheme.titleMedium,
                      ),

                      const SizedBox(height: 4),

                      Text(
                        'Preview of your selected appearance',

                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SETTINGS SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final controller = AppearanceController.instance;

    return AnimatedBuilder(
      animation: controller,

      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        return Scaffold(
          appBar: AppBar(title: const Text('Appearance')),

          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 950),

              child: ListView(
                padding: const EdgeInsets.all(18),

                children: [
                  Text(
                    'Appearance & Personalization',

                    style: theme.textTheme.headlineMedium,
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Customize RoomRadar to suit '
                    'your personal preferences.',

                    style: theme.textTheme.bodyMedium,
                  ),

                  const SizedBox(height: 24),

                  if (controller.saving) const LinearProgressIndicator(),

                  if (controller.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),

                      child: Text(
                        controller.error!,

                        style: TextStyle(color: scheme.error),
                      ),
                    ),

                  section(
                    context,

                    title: 'Theme Mode',

                    subtitle:
                        'Choose a light or dark appearance '
                        'or follow your device settings.',

                    child: modeOptions(context, controller),
                  ),

                  const SizedBox(height: 18),

                  section(
                    context,

                    title: 'Accent Color',

                    subtitle: 'Select your preferred RoomRadar color.',

                    child: accentOptions(context, controller),
                  ),

                  const SizedBox(height: 18),

                  section(
                    context,

                    title: 'Sidebar Preferences',

                    subtitle: 'Control desktop navigation width.',

                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,

                      title: const Text('Collapsed Sidebar'),

                      subtitle: const Text(
                        'Display icons only to create '
                        'more workspace.',
                      ),

                      value: controller.preferences.sidebarCollapsed,

                      onChanged: controller.saving
                          ? null
                          : (_) => controller.toggleSidebar(),
                    ),
                  ),

                  const SizedBox(height: 18),

                  section(
                    context,

                    title: 'Live Preview',

                    subtitle: 'See how the new theme will look.',

                    child: themePreview(context),
                  ),

                  const SizedBox(height: 24),

                  OutlinedButton.icon(
                    onPressed: controller.saving ? null : controller.reset,

                    icon: const Icon(Icons.restart_alt),

                    label: const Text('Restore Default Appearance'),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Preferences are saved on this '
                    'device or browser.',

                    textAlign: TextAlign.center,

                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
