import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/providers.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';

/// Sidebar layout on Windows and tablets, drawer and bottom bar on phones.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int _selected(List<NavItem> items) {
    for (var i = items.length - 1; i >= 0; i--) {
      final p = items[i].path;
      if (p == '/' ? location == '/' : location.startsWith(p)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final items = navItemsFor(user.role);
    final selected = _selected(items);
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    Widget icon(NavItem item) {
      final i = Icon(item.icon);
      if (item.path == '/notifications' && unread > 0) return Badge(label: Text('$unread'), child: i);
      return i;
    }

    final userMenu = PopupMenuButton<String>(
      tooltip: 'Account',
      onSelected: (v) {
        if (v == 'logout') ref.read(authControllerProvider.notifier).logout();
        if (v == 'settings') context.go('/settings');
      },
      itemBuilder: (_) => [
        PopupMenuItem(enabled: false, child: Text('${user.name}\n${user.role.label}')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'settings', child: Text('Settings')),
        const PopupMenuItem(value: 'logout', child: Text('Sign out')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CircleAvatar(radius: 16, backgroundColor: AppColors.accent, child: Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase(), style: const TextStyle(color: Colors.white))),
      ),
    );

    final appBar = AppBar(
      title: const Text('Burj Project Manager'),
      actions: [
        IconButton(tooltip: 'Alerts', onPressed: () => context.go('/notifications'), icon: unread > 0 ? Badge(label: Text('$unread'), child: const Icon(Icons.notifications_outlined)) : const Icon(Icons.notifications_outlined)),
        userMenu,
      ],
      bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1)),
    );

    if (wide) {
      return Scaffold(
        appBar: appBar,
        body: Row(children: [
          NavigationRail(
            extended: MediaQuery.sizeOf(context).width >= 1200,
            minExtendedWidth: 220,
            selectedIndex: selected,
            onDestinationSelected: (i) => context.go(items[i].path),
            labelType: MediaQuery.sizeOf(context).width >= 1200 ? NavigationRailLabelType.none : NavigationRailLabelType.all,
            destinations: [for (final i in items) NavigationRailDestination(icon: icon(i), label: Text(i.label))],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ]),
      );
    }

    // Phones: the first four destinations in a bottom bar, the rest in the drawer.
    final bottom = items.take(4).toList();
    final bottomIndex = selected < bottom.length ? selected : null;
    return Scaffold(
      appBar: appBar,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(children: [
            ListTile(title: Text(user.name, style: Theme.of(context).textTheme.titleMedium), subtitle: Text(user.role.label)),
            const Divider(),
            for (final (i, item) in items.indexed)
              ListTile(
                leading: icon(item),
                title: Text(item.label),
                selected: i == selected,
                onTap: () {
                  Navigator.pop(context);
                  context.go(item.path);
                },
              ),
            const Divider(),
            ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () => ref.read(authControllerProvider.notifier).logout()),
          ]),
        ),
      ),
      body: child,
      bottomNavigationBar: NavigationBar(
        height: 64,
        selectedIndex: bottomIndex ?? 0,
        indicatorColor: bottomIndex == null ? Colors.transparent : null,
        onDestinationSelected: (i) => context.go(bottom[i].path),
        destinations: [for (final i in bottom) NavigationDestination(icon: icon(i), label: i.label)],
      ),
    );
  }
}
