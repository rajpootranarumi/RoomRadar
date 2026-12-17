import 'package:flutter/material.dart';

import 'portal_navigation.dart';

class AppearanceSidebar extends StatelessWidget {
  final String role;
  final bool collapsed;
  final bool saving;

  final PortalPage selectedPage;
  final List<PortalDestination> destinations;

  final ValueChanged<PortalPage> onSelected;

  final VoidCallback onToggle;
  final VoidCallback onSettings;

  const AppearanceSidebar({
    super.key,
    required this.role,
    required this.collapsed,
    required this.saving,
    required this.selectedPage,
    required this.destinations,
    required this.onSelected,
    required this.onToggle,
    required this.onSettings,
  });

  // ==========================================
  // SIDEBAR NAVIGATION ITEM
  // ==========================================

  Widget navigationItem({
    required String label,
    required IconData icon,
    required Color foreground,
    required VoidCallback? onTap,
    bool selected = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),

      child: Tooltip(
        message: label,

        child: Material(
          color: selected
              ? foreground.withValues(alpha: 0.17)
              : Colors.transparent,

          borderRadius: BorderRadius.circular(12),

          child: InkWell(
            borderRadius: BorderRadius.circular(12),

            onTap: onTap,

            child: Container(
              constraints: const BoxConstraints(minHeight: 48),

              padding: EdgeInsets.symmetric(
                horizontal: collapsed ? 4 : 12,
                vertical: 12,
              ),

              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,

                children: [
                  Icon(
                    icon,

                    size: 22,

                    color: foreground.withValues(alpha: selected ? 1 : 0.85),
                  ),

                  if (!collapsed) ...[
                    const SizedBox(width: 12),

                    Expanded(
                      child: Text(
                        label,

                        maxLines: 2,

                        overflow: TextOverflow.ellipsis,

                        style: TextStyle(
                          fontSize: 13,

                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,

                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // BRAND
  // ==========================================

  Widget brand(Color foreground) {
    return Column(
      children: [
        Container(
          width: collapsed ? 42 : 74,
          height: collapsed ? 42 : 74,

          decoration: BoxDecoration(
            color: foreground.withValues(alpha: 0.15),

            borderRadius: BorderRadius.circular(collapsed ? 12 : 22),
          ),

          child: Icon(
            Icons.radar,

            color: foreground,

            size: collapsed ? 25 : 43,
          ),
        ),

        if (!collapsed) ...[
          const SizedBox(height: 13),

          Text(
            'RoomRadar Pro',

            textAlign: TextAlign.center,

            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            PortalNavigation.roleLabel(role),

            textAlign: TextAlign.center,

            style: TextStyle(
              color: foreground.withValues(alpha: 0.8),
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================
  // SIDEBAR
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final background = dark
        ? Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.14),
            scheme.surfaceContainerHigh,
          )
        : scheme.primary;

    final foreground = dark ? scheme.onSurface : scheme.onPrimary;

    return Container(
      margin: EdgeInsets.fromLTRB(
        collapsed ? 6 : 12,
        12,
        collapsed ? 6 : 0,
        12,
      ),

      decoration: BoxDecoration(
        color: background,

        borderRadius: BorderRadius.circular(20),
      ),

      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),

        child: ListView(
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 6 : 13,
            vertical: 20,
          ),

          children: [
            brand(foreground),

            const SizedBox(height: 24),

            navigationItem(
              label: collapsed ? 'Expand Sidebar' : 'Collapse Sidebar',

              icon: collapsed
                  ? Icons.keyboard_double_arrow_right
                  : Icons.keyboard_double_arrow_left,

              foreground: foreground,

              onTap: saving ? null : onToggle,
            ),

            const SizedBox(height: 12),

            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),

                child: Text(
                  'WORKSPACE',

                  style: TextStyle(
                    color: foreground.withValues(alpha: 0.7),

                    fontSize: 10,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            // ==================================
            // EXISTING ROLE-BASED DESTINATIONS
            // ==================================
            for (final destination in destinations)
              navigationItem(
                label: destination.label,

                icon: selectedPage == destination.page
                    ? destination.selectedIcon
                    : destination.icon,

                foreground: foreground,

                selected: selectedPage == destination.page,

                onTap: () => onSelected(destination.page),
              ),

            const SizedBox(height: 20),

            Divider(color: foreground.withValues(alpha: 0.2)),

            const SizedBox(height: 20),

            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),

                child: Text(
                  'PREFERENCES',

                  style: TextStyle(
                    color: foreground.withValues(alpha: 0.7),

                    fontSize: 10,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            navigationItem(
              label: 'Appearance & Settings',

              icon: Icons.settings_outlined,

              foreground: foreground,

              onTap: onSettings,
            ),

            if (!collapsed) ...[
              const SizedBox(height: 24),

              Text(
                'RoomRadar Pro • v1.0',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: foreground.withValues(alpha: 0.7),

                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
