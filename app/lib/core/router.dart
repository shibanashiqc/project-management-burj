import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../features/accounts/accounts_screen.dart';
import '../features/accounts/invoice_detail_screen.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/clients/clients_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/notices/notices_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/projects/project_detail_screen.dart';
import '../features/projects/project_form_screen.dart';
import '../features/projects/projects_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/users/users_screen.dart';
import 'models.dart';

class _AuthListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = _AuthListenable();
  ref.listen(authControllerProvider, (_, _) => listenable.ping());
  ref.onDispose(listenable.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: listenable,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final atLogin = state.matchedLocation == '/login';
      if (auth.status == AuthStatus.unknown) return state.matchedLocation == '/splash' ? null : '/splash';
      if (auth.status == AuthStatus.signedOut) return atLogin ? null : '/login';
      if (atLogin || state.matchedLocation == '/splash') return '/';
      final role = auth.user!.role;
      final loc = state.matchedLocation;
      if (loc.startsWith('/accounts') && !role.seesFinance) return '/';
      if ((loc.startsWith('/clients') || loc.startsWith('/users')) && !role.canManageProjects) return '/';
      if (loc == '/projects/new' && !role.canManageProjects) return '/projects';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (_, s) => _fade(s, const Scaffold(body: Center(child: CircularProgressIndicator())))),
      GoRoute(path: '/login', pageBuilder: (_, s) => _fade(s, const LoginScreen())),
      ShellRoute(
        pageBuilder: (context, state, child) => NoTransitionPage(child: AppShell(location: state.matchedLocation, child: child)),
        routes: [
          GoRoute(path: '/', pageBuilder: (_, s) => _fade(s, const DashboardScreen())),
          GoRoute(
            path: '/projects',
            pageBuilder: (_, s) => _fade(s, ProjectsScreen(initialStatus: s.uri.queryParameters['status'], initialSearch: s.uri.queryParameters['search'])),
            routes: [
              GoRoute(path: 'new', pageBuilder: (_, s) => _fade(s, const ProjectFormScreen())),
              GoRoute(path: ':id', pageBuilder: (_, s) => _fade(s, ProjectDetailScreen(projectId: s.pathParameters['id']!))),
              GoRoute(path: ':id/edit', pageBuilder: (_, s) => _fade(s, ProjectFormScreen(projectId: s.pathParameters['id']))),
            ],
          ),
          GoRoute(path: '/clients', pageBuilder: (_, s) => _fade(s, const ClientsScreen())),
          GoRoute(path: '/users', pageBuilder: (_, s) => _fade(s, const UsersScreen())),
          GoRoute(
            path: '/accounts',
            pageBuilder: (_, s) => _fade(s, const AccountsScreen()),
            routes: [GoRoute(path: 'invoices/:id', pageBuilder: (_, s) => _fade(s, InvoiceDetailScreen(invoiceId: s.pathParameters['id']!)))],
          ),
          GoRoute(
            path: '/notices',
            pageBuilder: (_, s) => _fade(s, const NoticesScreen()),
            routes: [GoRoute(path: ':id', pageBuilder: (_, s) => _fade(s, NoticeDetailScreen(noticeId: s.pathParameters['id']!)))],
          ),
          GoRoute(path: '/notifications', pageBuilder: (_, s) => _fade(s, const NotificationsScreen())),
          GoRoute(path: '/settings', pageBuilder: (_, s) => _fade(s, const SettingsScreen())),
        ],
      ),
    ],
  );
});

/// Short fade and slide between pages.
CustomTransitionPage<void> _fade(GoRouterState s, Widget child) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      transitionsBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.015), end: Offset.zero).animate(curved), child: child),
        );
      },
    );

/// Navigation entries shown for a role.
class NavItem {
  const NavItem(this.path, this.label, this.icon, this.activeIcon, {this.section = 'Workspace'});
  final String path;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String section;
}

List<NavItem> navItemsFor(Role role) => [
      const NavItem('/', 'Dashboard', LucideIcons.layoutDashboard, LucideIcons.layoutDashboard),
      const NavItem('/projects', 'Projects', LucideIcons.folder, LucideIcons.folder),
      const NavItem('/notices', 'Notices', LucideIcons.megaphone, LucideIcons.megaphone),
      if (role.canManageProjects) const NavItem('/clients', 'Clients', LucideIcons.building2, LucideIcons.building2),
      if (role.seesFinance) const NavItem('/accounts', 'Accounts', LucideIcons.wallet, LucideIcons.wallet, section: 'Finance'),
      if (role.canManageProjects) const NavItem('/users', 'Team', LucideIcons.users, LucideIcons.users, section: 'Organisation'),
      const NavItem('/notifications', 'Alerts', LucideIcons.bell, LucideIcons.bell, section: 'Organisation'),
      const NavItem('/settings', 'Settings', LucideIcons.settings, LucideIcons.settings, section: 'Organisation'),
    ];

/// Page title for the top bar.
String titleFor(String location) {
  if (location == '/') return 'Dashboard';
  if (location == '/projects/new') return 'New project';
  if (location.startsWith('/projects/') && location.endsWith('/edit')) return 'Edit project';
  if (location.startsWith('/projects/')) return 'Project';
  if (location.startsWith('/projects')) return 'Projects';
  if (location.startsWith('/accounts/invoices')) return 'Invoice';
  if (location.startsWith('/accounts')) return 'Accounts';
  if (location.startsWith('/clients')) return 'Clients';
  if (location.startsWith('/users')) return 'Team';
  if (location.startsWith('/notices/')) return 'Notice';
  if (location.startsWith('/notices')) return 'Notice board';
  if (location.startsWith('/notifications')) return 'Alerts';
  if (location.startsWith('/settings')) return 'Settings';
  return '';
}
