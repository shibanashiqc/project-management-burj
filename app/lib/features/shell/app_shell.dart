import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../auth/auth_controller.dart';

const kDesktopBreakpoint = 900.0;

bool isDesktopLayout(BuildContext context) => MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

/// Desktop: collapsible sidebar and top bar. Phone: its own layout with a
/// compact header, a floating tab bar and a central quick-add button.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int selectedIndex(List<NavItem> items) {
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
    final selected = selectedIndex(items);
    if (isDesktopLayout(context)) {
      return _DesktopShell(items: items, selected: selected, location: location, user: user, child: child);
    }
    return _MobileShell(items: items, selected: selected, location: location, user: user, child: child);
  }
}

// ---------------------------------------------------------------- Desktop

/// Polaris-style admin chrome: dark top bar across the window, grey nav column.
class _Chrome {
  static const bar = Color(0xFF0A0A0F);
  static const gradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF09090B), Color(0xFF0B1630), Color(0xFF0E2350)],
    stops: [0.0, 0.55, 1.0],
  );
  static const barField = Color(0x14FFFFFF);
  static const barFieldBorder = Color(0x24FFFFFF);
  static const barText = Color(0xFFE3E3E3);
  static const barMuted = Color(0xFFB5B5B5);
}

class _DesktopShell extends ConsumerWidget {
  const _DesktopShell({required this.items, required this.selected, required this.location, required this.user, required this.child});
  final List<NavItem> items;
  final int selected;
  final String location;
  final AppUser user;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final collapsed = ref.watch(sidebarCollapsedProvider) || MediaQuery.sizeOf(context).width < 1100;
    return Scaffold(
      backgroundColor: _Chrome.bar,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: _Chrome.gradient),
        child: Column(children: [
          const _TopBar(),
          // Sidebar and page share one panel with rounded top corners on both
          // sides, so the dark header wraps it cleanly.
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              child: ColoredBox(
                color: p.sidebar,
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    width: collapsed ? 64 : 240,
                    child: _Sidebar(items: items, selected: selected, collapsed: collapsed),
                  ),
                  Expanded(child: ColoredBox(color: p.bg, child: child)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.items, required this.selected, required this.collapsed});
  final List<NavItem> items;
  final int selected;
  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    Widget tile(int i) => _NavTile(item: items[i], active: i == selected, collapsed: collapsed, badge: items[i].path == '/notifications' ? unread : 0);
    final settingsIdx = items.indexWhere((i) => i.path == '/settings');
    final main = <Widget>[];
    String? lastSection;
    for (var i = 0; i < items.length; i++) {
      if (i == settingsIdx) continue;
      final item = items[i];
      if (item.section != lastSection) {
        if (lastSection != null) {
          main.add(const SizedBox(height: 16));
          if (!collapsed) {
            main.add(Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: Text(item.section, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
            ));
          }
        }
        lastSection = item.section;
      }
      main.add(tile(i));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(8, 12, 8, 8), children: main)),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (settingsIdx >= 0) tile(settingsIdx),
          _NavButton(
            icon: collapsed ? LucideIcons.panelLeftOpen : LucideIcons.panelLeftClose,
            label: 'Collapse menu',
            collapsed: collapsed,
            onTap: () => ref.read(sidebarCollapsedProvider.notifier).toggle(),
          ),
        ]),
      ),
    ]);
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.item, required this.active, required this.collapsed, this.badge = 0});
  final NavItem item;
  final bool active;
  final bool collapsed;
  final int badge;
  @override
  Widget build(BuildContext context) => _NavButton(
        icon: item.icon,
        label: item.label,
        active: active,
        collapsed: collapsed,
        badge: badge,
        onTap: () => context.go(item.path),
      );
}

class _NavButton extends StatefulWidget {
  const _NavButton({required this.icon, required this.label, required this.onTap, required this.collapsed, this.active = false, this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool collapsed, active;
  final int badge;
  @override
  State<_NavButton> createState() => _NavButtonState();
}

class _NavButtonState extends State<_NavButton> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final active = widget.active;
    final icon = Icon(widget.icon, size: 18, color: active ? p.text : p.muted);
    final tile = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          margin: const EdgeInsets.symmetric(vertical: 1),
          height: 32,
          padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 8),
          decoration: BoxDecoration(
            color: active ? (context.isDark ? p.surfaceAlt : const Color(0xFFFAFAFA)) : (_hover ? (context.isDark ? p.surface : const Color(0xFFF1F1F1)) : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            boxShadow: active && !context.isDark ? [const BoxShadow(color: Color(0x14000000), blurRadius: 0, offset: Offset(0, 1))] : null,
          ),
          child: Row(mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
            widget.badge > 0 && widget.collapsed ? Badge(smallSize: 8, backgroundColor: p.danger, child: icon) : icon,
            if (!widget.collapsed) ...[
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.text, fontSize: 13, fontWeight: active ? FontWeight.w600 : FontWeight.w500)),
              ),
              if (widget.badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(6)),
                  child: Text('${widget.badge}', style: TextStyle(color: p.text, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
            ],
          ]),
        ),
      ),
    );
    return widget.collapsed ? Tooltip(message: widget.label, preferBelow: false, child: tile) : tile;
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final company = ref.watch(settingsProvider).value?.companyName ?? 'Burj Sydney';
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        SizedBox(
          width: 224,
          child: Row(children: [
            const BrandMark(size: 28),
            const SizedBox(width: 10),
            Flexible(
              child: Text('Burj PM',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2), overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
        Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: _SearchBox()))),
        const SizedBox(width: 16),
        if (ref.watch(demoRoleProvider) != null) ...[const _DemoPill(), const SizedBox(width: 8)],
        _ThemeButton(),
        _BellButton(unread: unread),
        const SizedBox(width: 6),
        _AccountMenu(company: company),
      ]),
    );
  }
}

class _SearchBox extends StatefulWidget {
  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c));
    return SizedBox(
      height: 34,
      child: TextField(
        controller: _c,
        textInputAction: TextInputAction.search,
        cursorColor: Colors.white,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search projects, LPO numbers, clients',
          hintStyle: const TextStyle(color: _Chrome.barMuted, fontSize: 13),
          prefixIcon: const Icon(LucideIcons.search, size: 16, color: _Chrome.barMuted),
          suffixIcon: Container(
            margin: const EdgeInsets.all(6),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(4)),
            child: const Center(widthFactor: 1, child: Text('Enter', style: TextStyle(color: _Chrome.barMuted, fontSize: 11, fontWeight: FontWeight.w600))),
          ),
          filled: true,
          fillColor: _Chrome.barField,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: b(_Chrome.barFieldBorder),
          enabledBorder: b(_Chrome.barFieldBorder),
          focusedBorder: b(const Color(0x66FFFFFF)),
        ),
        onSubmitted: (v) {
          if (v.trim().isEmpty) return;
          context.go(Uri(path: '/projects', queryParameters: {'search': v.trim()}).toString());
          _c.clear();
        },
      ),
    );
  }
}

class _ThemeButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.isDark;
    return IconButton(
      tooltip: dark ? 'Light mode' : 'Dark mode',
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness),
      icon: Icon(dark ? LucideIcons.sun : LucideIcons.moon, size: 18, color: _Chrome.barText),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.unread});
  final int unread;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Alerts',
        onPressed: () => context.go('/notifications'),
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text('$unread'),
          backgroundColor: context.pal.danger,
          child: const Icon(LucideIcons.bell, size: 18, color: _Chrome.barText),
        ),
      );
}

class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({required this.company});
  final String company;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 44),
      onSelected: (v) {
        if (v == 'logout') ref.read(authControllerProvider.notifier).logout();
        if (v == 'settings') context.go('/settings');
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Row(children: [
            AppAvatar(user.name, size: 32),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.name, style: context.tt.titleSmall),
              Text('${user.role.label} · ${user.email ?? ''}', style: context.tt.bodySmall),
            ]),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'settings', child: ListTile(dense: true, leading: Icon(LucideIcons.settings, size: 16), title: Text('Settings'))),
        const PopupMenuItem(value: 'logout', child: ListTile(dense: true, leading: Icon(LucideIcons.logOut, size: 16), title: Text('Log out'))),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        decoration: BoxDecoration(color: _Chrome.barField, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _SquareAvatar(company),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(company, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _Chrome.barText, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}

/// Small square initials badge, like the store badge in the admin top bar.
class _SquareAvatar extends StatelessWidget {
  const _SquareAvatar(this.name);
  final String name;
  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : parts.take(2).map((w) => w[0].toUpperCase()).join();
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(color: const Color(0xFF36FBA1), borderRadius: BorderRadius.circular(6)),
      alignment: Alignment.center,
      child: Text(initials, style: const TextStyle(color: Color(0xFF0C5132), fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

// ---------------------------------------------------------------- Mobile

class _MobileShell extends ConsumerWidget {
  const _MobileShell({required this.items, required this.selected, required this.location, required this.user, required this.child});
  final List<NavItem> items;
  final int selected;
  final String location;
  final AppUser user;
  final Widget child;

  /// Tabs on the bar: the first two and last two primary destinations around the add button.
  List<NavItem> get _tabs {
    final primary = items.where((i) => i.path != '/settings' && i.path != '/users' && i.path != '/clients').toList();
    return primary.take(4).toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final tabs = _tabs;
    final current = items[selected];
    final tabIndex = tabs.indexWhere((t) => t.path == current.path);
    final isRoot = items.any((i) => i.path == location);
    final demo = ref.watch(demoRoleProvider) != null;

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF0B1630),
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(demo ? 102 : 60),
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: _Chrome.gradient),
          child: SafeArea(
            bottom: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: 60,
                child: Row(children: [
                  const SizedBox(width: 4),
                  if (!isRoot)
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => context.canPop() ? context.pop() : context.go(current.path),
                      icon: const Icon(LucideIcons.chevronLeft, size: 22, color: Colors.white),
                    )
                  else ...[
                    const SizedBox(width: 12),
                    const BrandMark(size: 30),
                  ],
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(isRoot ? current.label : titleFor(location),
                        style: context.tt.titleLarge?.copyWith(color: Colors.white, fontSize: 17), overflow: TextOverflow.ellipsis),
                  ),
                  _BellButton(unread: unread),
                  GestureDetector(
                    onTap: () => _showMore(context, ref),
                    child: Padding(padding: const EdgeInsets.fromLTRB(4, 4, 14, 4), child: AppAvatar(user.name, size: 32)),
                  ),
                ]),
              ),
              if (demo) const _DemoBanner(),
            ]),
          ),
        ),
      ),
      // Page sheet with rounded top corners tucked under the gradient header.
      body: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: ColoredBox(color: p.bg, child: child),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.border),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: context.isDark ? 0.4 : 0.08), blurRadius: 24, offset: const Offset(0, 8))],
            ),
            child: Row(children: [
              for (final (i, t) in tabs.indexed) ...[
                if (i == (tabs.length / 2).ceil()) _AddButton(onTap: () => _quickAdd(context, ref)),
                Expanded(child: _MobileTab(item: t, active: i == tabIndex, badge: t.path == '/notifications' ? unread : 0)),
              ],
              if (tabs.length < 2) _AddButton(onTap: () => _quickAdd(context, ref)),
            ]),
          ),
        ),
      ),
    );
  }

  void _showMore(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              AppAvatar(user.name, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user.name, style: c.tt.titleMedium),
                  const SizedBox(height: 2),
                  StatusBadge(user.role.label, tone: BadgeTone.brand, dot: false),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            for (final i in items.where((i) => !_tabs.contains(i)))
              ListTile(
                leading: IconBadge(i.icon, tone: BadgeTone.brand, size: 36),
                title: Text(i.label),
                trailing: Icon(LucideIcons.chevronRight, color: p.faint),
                onTap: () {
                  Navigator.pop(c);
                  context.go(i.path);
                },
              ),
            ListTile(
              leading: IconBadge(c.isDark ? LucideIcons.sun : LucideIcons.moon, size: 36),
              title: Text(c.isDark ? 'Light mode' : 'Dark mode'),
              onTap: () {
                Navigator.pop(c);
                ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness);
              },
            ),
            ListTile(
              leading: const IconBadge(LucideIcons.logOut, tone: BadgeTone.critical, size: 36),
              title: Text('Sign out', style: TextStyle(color: p.danger)),
              onTap: () {
                Navigator.pop(c);
                ref.read(authControllerProvider.notifier).logout();
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _quickAdd(BuildContext context, WidgetRef ref) {
    final role = user.role;
    final actions = <(IconData, String, String, BadgeTone, VoidCallback)>[
      if (role.canManageProjects) (LucideIcons.folderPlus, 'New project', 'Client, LPO, scope and team', BadgeTone.brand, () => context.go('/projects/new')),
      if (role.canRecordSite) (LucideIcons.notebookPen, 'Daily report', 'Open a project, then Site work', BadgeTone.success, () => context.go('/projects?status=ONGOING')),
      if (role.canWriteFinance) (LucideIcons.receiptText, 'New invoice', 'Raise an invoice with VAT', BadgeTone.violet, () => context.go('/accounts')),
      if (role.canManageProjects) (LucideIcons.building2, 'New client', 'Company, TRN and contacts', BadgeTone.info, () => context.go('/clients')),
      (LucideIcons.bell, 'Alerts', 'Deadlines, payments and more', BadgeTone.warning, () => context.go('/notifications')),
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Quick actions', style: c.tt.titleLarge),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.45,
              children: [
                for (final a in actions)
                  Material(
                    color: c.pal.surfaceAlt,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.pal.border)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.pop(c);
                        a.$5();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          IconBadge(a.$1, tone: a.$4, size: 38),
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(a.$2, style: c.tt.titleSmall),
                            Text(a.$3, style: c.tt.bodySmall?.copyWith(fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ]),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

class _MobileTab extends StatelessWidget {
  const _MobileTab({required this.item, required this.active, this.badge = 0});
  final NavItem item;
  final bool active;
  final int badge;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final icon = Icon(active ? item.activeIcon : item.icon, color: active ? p.brand : p.faint, size: 24);
    return InkResponse(
      onTap: () => context.go(item.path),
      radius: 32,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: active ? p.brandSoft : Colors.transparent, borderRadius: BorderRadius.circular(999)),
          child: badge > 0 ? Badge(label: Text('$badge'), backgroundColor: p.danger, child: icon) : icon,
        ),
        const SizedBox(height: 2),
        Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, height: 1.2, fontWeight: active ? FontWeight.w600 : FontWeight.w500, color: active ? p.brand : p.muted)),
      ]),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            key: const Key('quick-add'),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B3A7A), Color(0xFF09090B)]),
              boxShadow: [BoxShadow(color: const Color(0x401A1A1A), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: const Icon(LucideIcons.plus, color: Colors.white, size: 28),
          ),
        ),
      );
}

/// Shown while exploring sample data, with a way back to the real sign-in.
class _DemoPill extends ConsumerWidget {
  const _DemoPill();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Tooltip(
        message: 'You are exploring sample data. Nothing is sent to a server.',
        child: Material(
          color: const Color(0xFFFFE600),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => ref.read(authControllerProvider.notifier).logout(),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(LucideIcons.flaskConical, size: 14, color: Color(0xFF4F4700)),
                SizedBox(width: 6),
                Text('Demo mode · Exit', style: TextStyle(color: Color(0xFF4F4700), fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );
}

class _DemoBanner extends ConsumerWidget {
  const _DemoBanner();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        height: 34,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(color: const Color(0xFFFFE600), borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          const Icon(LucideIcons.flaskConical, size: 14, color: Color(0xFF4F4700)),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Demo mode: sample data only', style: TextStyle(color: Color(0xFF4F4700), fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF4F4700), minimumSize: const Size(0, 30)),
            child: const Text('Exit'),
          ),
        ]),
      );
}
