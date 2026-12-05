import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/accounts/accounts_screen.dart';
import '../features/accounts/invoice_detail_screen.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/clients/clients_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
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
      GoRoute(path: '/splash', builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator()))),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const DashboardScreen()),
          GoRoute(
            path: '/projects',
            builder: (_, s) => ProjectsScreen(initialStatus: s.uri.queryParameters['status']),
            routes: [
              GoRoute(path: 'new', builder: (_, _) => const ProjectFormScreen()),
              GoRoute(path: ':id', builder: (_, s) => ProjectDetailScreen(projectId: s.pathParameters['id']!)),
              GoRoute(path: ':id/edit', builder: (_, s) => ProjectFormScreen(projectId: s.pathParameters['id'])),
            ],
          ),
          GoRoute(path: '/clients', builder: (_, _) => const ClientsScreen()),
          GoRoute(path: '/users', builder: (_, _) => const UsersScreen()),
          GoRoute(
            path: '/accounts',
            builder: (_, _) => const AccountsScreen(),
            routes: [GoRoute(path: 'invoices/:id', builder: (_, s) => InvoiceDetailScreen(invoiceId: s.pathParameters['id']!))],
          ),
          GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
    ],
  );
});

/// Navigation entries shown for a role.
class NavItem {
  const NavItem(this.path, this.label, this.icon);
  final String path;
  final String label;
  final IconData icon;
}

List<NavItem> navItemsFor(Role role) => [
      const NavItem('/', 'Dashboard', Icons.space_dashboard_outlined),
      const NavItem('/projects', 'Projects', Icons.work_outline),
      if (role.canManageProjects) const NavItem('/clients', 'Clients', Icons.business_outlined),
      if (role.seesFinance) const NavItem('/accounts', 'Accounts', Icons.receipt_long_outlined),
      if (role.canManageProjects) const NavItem('/users', 'Team', Icons.groups_outlined),
      const NavItem('/notifications', 'Alerts', Icons.notifications_outlined),
      const NavItem('/settings', 'Settings', Icons.settings_outlined),
    ];
