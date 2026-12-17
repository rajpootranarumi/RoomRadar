import 'package:flutter/material.dart';

import 'ui_palette.dart';

import 'roomradar_design.dart';

// ==========================================
// AVAILABLE PORTAL DESTINATIONS
// ==========================================

enum PortalPage { overview, dashboard, campusServices, academics }

// ==========================================
// NAVIGATION DESTINATION MODEL
// ==========================================

class PortalDestination {
  final PortalPage page;

  final String label;

  final String shortLabel;

  final IconData icon;

  final IconData selectedIcon;

  const PortalDestination({
    required this.page,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.selectedIcon,
  });
}

// ==========================================
// ROLE-BASED DESTINATIONS
// ==========================================

class PortalNavigation {
  PortalNavigation._();

  static const overview = PortalDestination(
    page: PortalPage.overview,

    label: 'Overview',

    shortLabel: 'Overview',

    icon: Icons.space_dashboard_outlined,

    selectedIcon: Icons.space_dashboard,
  );

  static const dashboard = PortalDestination(
    page: PortalPage.dashboard,

    label: 'Dashboard',

    shortLabel: 'Dashboard',

    icon: Icons.home_outlined,

    selectedIcon: Icons.home,
  );

  static const campusServices = PortalDestination(
    page: PortalPage.campusServices,

    label: 'Campus Services',

    shortLabel: 'Campus',

    icon: Icons.apartment_outlined,

    selectedIcon: Icons.apartment,
  );

  static const academics = PortalDestination(
    page: PortalPage.academics,

    label: 'Academics',

    shortLabel: 'Academics',

    icon: Icons.school_outlined,

    selectedIcon: Icons.school,
  );

  static List<PortalDestination> destinations(String role) {
    final isCampusUser = ['student', 'faculty', 'admin'].contains(role);

    final hasCampusServices = role == 'student' || role == 'faculty';

    return [
      if (isCampusUser) overview,

      dashboard,

      if (hasCampusServices) campusServices,

      academics,
    ];
  }

  // ==========================================
  // ROLE DISPLAY LABEL
  // ==========================================

  static String roleLabel(String role) {
    switch (role) {
      case 'student':
        return 'Student Portal';

      case 'faculty':
        return 'Faculty Portal';

      case 'admin':
        return 'Admin Portal';

      case 'faculty_pending':
        return 'Faculty Approval Pending';

      default:
        return 'RoomRadar Portal';
    }
  }
}

// ==========================================
// DESKTOP SIDEBAR
// ==========================================

class PortalSidebar extends StatelessWidget {
  final String role;

  final PortalPage selectedPage;

  final List<PortalDestination> destinations;

  final ValueChanged<PortalPage> onSelected;

  const PortalSidebar({
    super.key,
    required this.role,
    required this.selectedPage,
    required this.destinations,
    required this.onSelected,
  });

  // ==========================================
  // ROOMRADAR LOGO
  // ==========================================

  Widget brand(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,

          height: 44,

          decoration: BoxDecoration(
            color: UiPalette.of(context).primary,

            borderRadius: BorderRadius.circular(RoomRadarDesign.radiusMD),
          ),

          child: Icon(
            Icons.radar,
            color: UiPalette.of(context).onPrimary,
            size: 28,
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                'RoomRadar Pro',

                maxLines: 1,

                overflow: TextOverflow.ellipsis,

                style: TextStyle(
                  color: UiPalette.of(context).onPrimary,

                  fontSize: 17,

                  fontWeight: FontWeight.w700,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Intelligent Campus Finder',

                maxLines: 1,

                overflow: TextOverflow.ellipsis,

                style: TextStyle(
                  color: UiPalette.of(context).onPrimary,

                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // PORTAL ROLE CARD
  // ==========================================

  Widget roleCard(BuildContext context) {
    IconData icon;

    switch (role) {
      case 'admin':
        icon = Icons.admin_panel_settings_outlined;
        break;

      case 'faculty':
      case 'faculty_pending':
        icon = Icons.badge_outlined;
        break;

      default:
        icon = Icons.school_outlined;
    }

    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: UiPalette.of(context).onPrimary.withValues(alpha: 0.06),

        borderRadius: BorderRadius.circular(RoomRadarDesign.radiusMD),

        border: Border.all(
          color: UiPalette.of(context).onPrimary.withValues(alpha: 0.08),
        ),
      ),

      child: Row(
        children: [
          Icon(icon, color: UiPalette.of(context).onPrimary, size: 22),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              PortalNavigation.roleLabel(role),

              style: TextStyle(
                color: UiPalette.of(context).onPrimary,

                fontSize: 13,

                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SIDEBAR NAVIGATION ITEM
  // ==========================================

  Widget navigationItem(BuildContext context, PortalDestination destination) {
    final selected = selectedPage == destination.page;

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),

      child: ListTile(
        selected: selected,

        selectedTileColor: UiPalette.of(context).selection,

        selectedColor: UiPalette.of(context).onPrimary,

        textColor: UiPalette.of(context).onPrimary,

        iconColor: UiPalette.of(context).onPrimary,

        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RoomRadarDesign.radiusMD),
        ),

        leading: Icon(
          selected ? destination.selectedIcon : destination.icon,

          size: 22,
        ),

        title: Text(
          destination.label,

          style: TextStyle(
            fontSize: 13,

            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),

        trailing: selected
            ? Container(
                width: 4,

                height: 22,

                decoration: BoxDecoration(
                  color: UiPalette.of(context).onPrimary,

                  borderRadius: BorderRadius.circular(4),
                ),
              )
            : null,

        onTap: () {
          onSelected(destination.page);
        },
      ),
    );
  }

  // ==========================================
  // DESKTOP SIDEBAR LAYOUT
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Material(
      color: UiPalette.of(context).primary,

      child: SafeArea(
        top: false,

        child: ListView(
          padding: const EdgeInsets.all(16),

          children: [
            const SizedBox(height: 8),

            brand(context),

            const SizedBox(height: 30),

            roleCard(context),

            const SizedBox(height: 30),

            Padding(
              padding: EdgeInsets.only(left: 12, bottom: 12),

              child: Text(
                'WORKSPACE',

                style: TextStyle(
                  color: UiPalette.of(context).onPrimary,

                  fontSize: 10,

                  fontWeight: FontWeight.w600,

                  letterSpacing: 1.4,
                ),
              ),
            ),

            for (final destination in destinations)
              navigationItem(context, destination),

            const SizedBox(height: 24),

            Divider(
              color: UiPalette.of(context).onPrimary.withValues(alpha: 0.12),
            ),

            const SizedBox(height: 20),

            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    'RoomRadar Pro',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary,

                      fontSize: 12,

                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  SizedBox(height: 5),

                  Text(
                    'Campus Space Management',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary,

                      fontSize: 11,
                    ),
                  ),

                  SizedBox(height: 5),

                  Text(
                    'Version 1.0',

                    style: TextStyle(
                      color: UiPalette.of(context).onPrimary,

                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// MOBILE BOTTOM NAVIGATION
// ==========================================

class PortalBottomNavigation extends StatelessWidget {
  final PortalPage selectedPage;

  final List<PortalDestination> destinations;

  final ValueChanged<PortalPage> onSelected;

  const PortalBottomNavigation({
    super.key,
    required this.selectedPage,
    required this.destinations,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final index = destinations.indexWhere(
      (destination) => destination.page == selectedPage,
    );

    final compact = RoomRadarDesign.isCompact(MediaQuery.sizeOf(context).width);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: UiPalette.of(context).outline)),
      ),

      child: NavigationBar(
        selectedIndex: index < 0 ? 0 : index,

        labelBehavior: compact
            ? NavigationDestinationLabelBehavior.onlyShowSelected
            : NavigationDestinationLabelBehavior.alwaysShow,

        onDestinationSelected: (selectedIndex) {
          onSelected(destinations[selectedIndex].page);
        },

        destinations: [
          for (final destination in destinations)
            NavigationDestination(
              icon: Icon(destination.icon),

              selectedIcon: Icon(destination.selectedIcon),

              label: destination.shortLabel,
            ),
        ],
      ),
    );
  }
}
