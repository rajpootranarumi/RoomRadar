import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../controllers/appearance_controller.dart';

import '../../ui/appearance_theme.dart';
import '../../ui/appearance_sidebar.dart';
import '../../ui/portal_navigation.dart';

import '../../services/notification_service.dart';
import '../../repositories/notification_repository.dart';

import '../../screens/common/academic_profile_screen.dart';
import '../../screens/common/appearance_settings_screen.dart';
import '../../screens/common/campus_services_screen.dart';
import '../../screens/common/notification_center_screen.dart';

import 'academic_portal_view.dart';
import 'dashboard_overview.dart';

class AcademicHomeShell extends StatefulWidget {
  final String uid;
  final String role;
  final Widget dashboard;

  const AcademicHomeShell({
    super.key,
    required this.uid,
    required this.role,
    required this.dashboard,
  });

  @override
  State<AcademicHomeShell> createState() => _AcademicHomeShellState();
}

class _AcademicHomeShellState extends State<AcademicHomeShell> {
  final appearance = AppearanceController.instance;

  final notificationService = NotificationService();

  final notificationRepository = NotificationRepository.instance;

  late PortalPage selectedPage;

  final Set<PortalPage> openedPages = {};

  StreamSubscription<RemoteMessage>? notificationSubscription;

  Stream<int>? unreadStream;

  // ==========================================
  // ROLE-BASED ACCESS
  // ==========================================

  bool get hasAcademicProfile =>
      widget.role == 'student' || widget.role == 'faculty';

  bool get hasNotificationAccess =>
      widget.role == 'student' ||
      widget.role == 'faculty' ||
      widget.role == 'admin';

  List<PortalDestination> get destinations =>
      PortalNavigation.destinations(widget.role);

  PortalDestination get currentDestination => destinations.firstWhere(
    (item) => item.page == selectedPage,
    orElse: () => destinations.first,
  );

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    initializeNavigation();

    initializeNotifications();
  }

  void initializeNavigation() {
    openedPages.clear();

    selectedPage = hasNotificationAccess
        ? PortalPage.overview
        : PortalPage.dashboard;

    openedPages.add(selectedPage);

    openedPages.add(PortalPage.dashboard);
  }

  @override
  void didUpdateWidget(covariant AcademicHomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.uid != widget.uid || oldWidget.role != widget.role) {
      notificationSubscription?.cancel();

      notificationSubscription = null;

      unreadStream = null;

      initializeNavigation();

      initializeNotifications();
    }
  }

  // ==========================================
  // FIREBASE NOTIFICATIONS
  // ==========================================

  void initializeNotifications() {
    if (!hasNotificationAccess) return;

    final uid = widget.uid;
    final role = widget.role;

    unreadStream = notificationRepository.watchUnreadCount(uid);

    if (!notificationService.supported) return;

    notificationService.prepare(uid);

    notificationSubscription = FirebaseMessaging.onMessage.listen((message) {
      if (!mounted ||
          widget.uid != uid ||
          widget.role != role ||
          notificationService.currentUid != uid ||
          !hasNotificationAccess) {
        return;
      }

      showNotification(message);
    });
  }

  // ==========================================
  // NAVIGATION
  // ==========================================

  void selectPage(PortalPage page) {
    if (!mounted) return;

    final allowed = destinations.any((item) => item.page == page);

    if (!allowed) return;

    setState(() {
      selectedPage = page;
      openedPages.add(page);
    });
  }

  void openAppearanceSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AppearanceSettingsScreen()),
    );
  }

  void openAcademicProfile() {
    if (!hasAcademicProfile) return;

    final uid = widget.uid;
    final role = widget.role;

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AcademicProfileScreen(uid: uid, role: role),
      ),
    );
  }

  void openNotificationCenter() {
    if (!hasNotificationAccess) return;

    final uid = widget.uid;
    final role = widget.role;

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NotificationCenterScreen(
          uid: uid,
          role: role,

          onOpenAcademics: () {
            if (!mounted || widget.uid != uid || widget.role != role) {
              return;
            }

            selectPage(PortalPage.academics);
          },
        ),
      ),
    );
  }

  // ==========================================
  // FOREGROUND NOTIFICATIONS
  // ==========================================

  void showNotification(RemoteMessage message) {
    final type = message.data['type']?.toString() ?? '';

    if (type == 'reservation_request' && widget.role != 'admin') {
      return;
    }

    if ((type == 'reservation_approved' || type == 'reservation_rejected') &&
        widget.role == 'admin') {
      return;
    }

    final title = message.notification?.title ?? 'RoomRadar Update';

    final body = message.notification?.body ?? '';

    final Color color;
    final IconData icon;

    switch (type) {
      case 'reservation_approved':
        color = const Color(0xFF15803D);
        icon = Icons.check_circle_outline;
        break;

      case 'reservation_rejected':
        color = const Color(0xFFB91C1C);
        icon = Icons.cancel_outlined;
        break;

      case 'reservation_request':
        color = const Color(0xFFB45309);
        icon = Icons.event_available;
        break;

      case 'reservation_cancelled':
        color = const Color(0xFF475569);
        icon = Icons.event_busy;
        break;

      default:
        color = const Color(0xFF4338CA);
        icon = Icons.notifications_outlined;
    }

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: color,

        behavior: SnackBarBehavior.floating,

        duration: const Duration(seconds: 6),

        content: Row(
          children: [
            Icon(icon, color: Colors.white),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    title,

                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 5),

                    Text(body, style: const TextStyle(color: Colors.white)),
                  ],
                ],
              ),
            ),
          ],
        ),

        action: SnackBarAction(
          label: 'View',
          textColor: Colors.white,
          onPressed: openNotificationCenter,
        ),
      ),
    );
  }

  // ==========================================
  // NOTIFICATION BELL
  // ==========================================

  Widget notificationBell(BuildContext context, int? unreadCount) {
    final scheme = Theme.of(context).colorScheme;

    final unread = unreadCount ?? 0;

    return IconButton(
      tooltip: unreadCount == null
          ? 'Notifications — count unavailable'
          : 'Notifications ($unread unread)',

      onPressed: openNotificationCenter,

      icon: Badge(
        isLabelVisible: unread > 0,

        label: Text(unread > 99 ? '99+' : unread.toString()),

        backgroundColor: scheme.error,

        textColor: scheme.onError,

        child: Icon(
          Icons.notifications_outlined,
          color: scheme.onSurface,
          size: 24,
        ),
      ),
    );
  }

  // ==========================================
  // LIGHT / DARK THEME SWITCHER
  // ==========================================

  Widget themeToggle(BuildContext context) {
    final theme = Theme.of(context);

    final dark = theme.brightness == Brightness.dark;

    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',

      onPressed: appearance.saving
          ? null
          : () => appearance.toggleDarkMode(theme.brightness),

      icon: Icon(
        dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,

        color: theme.colorScheme.onSurface,
      ),
    );
  }

  // ==========================================
  // PROFILE BUTTON
  // ==========================================

  Widget profileButton(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: 'Academic Profile',

      onPressed: openAcademicProfile,

      icon: CircleAvatar(
        radius: 17,

        backgroundColor: scheme.primaryContainer,

        child: Icon(
          Icons.person_outline,
          color: scheme.onPrimaryContainer,
          size: 21,
        ),
      ),
    );
  }

  // ==========================================
  // THEME-AWARE HEADER
  // ==========================================

  Widget portalHeader(
    BuildContext context, {
    required bool desktop,
    required int? unreadCount,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      margin: EdgeInsets.fromLTRB(desktop ? 14 : 8, 12, desktop ? 18 : 8, 8),

      padding: EdgeInsets.symmetric(horizontal: desktop ? 20 : 8, vertical: 10),

      decoration: AppearanceTheme.panel(context),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              mainAxisSize: MainAxisSize.min,

              children: [
                Text(
                  currentDestination.label,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    fontSize: desktop ? 21 : 16,

                    fontWeight: FontWeight.w700,

                    color: scheme.onSurface,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  PortalNavigation.roleLabel(widget.role),

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),

          themeToggle(context),

          if (hasNotificationAccess) notificationBell(context, unreadCount),

          if (hasAcademicProfile) profileButton(context),

          IconButton(
            tooltip: 'Appearance Settings',

            onPressed: openAppearanceSettings,

            icon: Icon(Icons.settings_outlined, color: scheme.onSurface),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ROLE-BASED PORTAL PAGES
  // ==========================================

  Widget buildPage(PortalPage page, int? unreadCount) {
    if (!openedPages.contains(page)) {
      return const SizedBox.shrink();
    }

    switch (page) {
      case PortalPage.overview:
        return DashboardOverview(
          key: ValueKey('overview_${widget.uid}_${widget.role}'),

          uid: widget.uid,
          role: widget.role,
          unreadCount: unreadCount,

          onOpenProfile: openAcademicProfile,

          onOpenDashboard: () => selectPage(PortalPage.dashboard),
        );

      case PortalPage.dashboard:
        return widget.dashboard;

      case PortalPage.campusServices:

        // NEW: Campus Services now inherits
        // the global application theme.

        return CampusServicesScreen(role: widget.role, embedded: true);

      case PortalPage.academics:
        return AcademicPortalView(
          uid: widget.uid,
          role: widget.role,
          embedded: true,
        );
    }
  }

  // ==========================================
  // PRESERVE PORTAL PAGE STATE
  // ==========================================

  Widget portalContent(int? unreadCount) {
    final items = destinations;

    final index = items.indexWhere((item) => item.page == selectedPage);

    return IndexedStack(
      key: ValueKey('${widget.uid}_${widget.role}_pages'),

      index: index < 0 ? 0 : index,

      sizing: StackFit.expand,

      children: [
        for (final item in items)
          KeyedSubtree(
            key: ValueKey(item.page),

            child: buildPage(item.page, unreadCount),
          ),
      ],
    );
  }

  // ==========================================
  // MOBILE NAVIGATION
  // ==========================================

  Widget mobileNavigation(BuildContext context) {
    final items = destinations;

    final index = items.indexWhere((item) => item.page == selectedPage);

    final compact = MediaQuery.sizeOf(context).width < 420;

    return NavigationBar(
      selectedIndex: index < 0 ? 0 : index,

      labelBehavior: compact
          ? NavigationDestinationLabelBehavior.onlyShowSelected
          : NavigationDestinationLabelBehavior.alwaysShow,

      onDestinationSelected: (index) {
        selectPage(items[index].page);
      },

      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: Icon(item.icon),

            selectedIcon: Icon(item.selectedIcon),

            label: item.shortLabel,
          ),
      ],
    );
  }

  // ==========================================
  // RESPONSIVE APPLICATION SHELL
  // ==========================================

  Widget buildShell(int? unreadCount) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);

        final desktop =
            constraints.maxWidth >= AppearanceTheme.desktopBreakpoint;

        final collapsed = appearance.preferences.sidebarCollapsed;

        final sidebarWidth = collapsed
            ? AppearanceTheme.collapsedSidebarWidth
            : AppearanceTheme.expandedSidebarWidth;

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,

          body: SafeArea(
            bottom: desktop,

            child: Row(
              children: [
                SizedBox(
                  width: desktop ? sidebarWidth : 0,

                  child: desktop
                      ? AppearanceSidebar(
                          role: widget.role,

                          collapsed: collapsed,

                          saving: appearance.saving,

                          selectedPage: selectedPage,

                          destinations: destinations,

                          onSelected: selectPage,

                          onToggle: () {
                            appearance.toggleSidebar();
                          },

                          onSettings: openAppearanceSettings,
                        )
                      : const SizedBox.shrink(),
                ),

                Expanded(
                  child: Column(
                    children: [
                      portalHeader(
                        context,
                        desktop: desktop,
                        unreadCount: unreadCount,
                      ),

                      Expanded(child: portalContent(unreadCount)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          bottomNavigationBar: desktop ? null : mobileNavigation(context),
        );
      },
    );
  }

  // ==========================================
  // CLEANUP
  // ==========================================

  @override
  void dispose() {
    notificationSubscription?.cancel();

    super.dispose();
  }

  // ==========================================
  // REACTIVE PORTAL
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appearance,

      builder: (context, child) {
        return StreamBuilder<int>(
          key: ValueKey('${widget.uid}_${widget.role}_notifications'),

          stream: unreadStream,

          builder: (context, snapshot) {
            final unreadCount = snapshot.hasError ? null : snapshot.data;

            return buildShell(unreadCount);
          },
        );
      },
    );
  }
}
