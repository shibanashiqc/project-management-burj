import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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

/// Classic SaaS admin sidebar colours: always dark, in both themes.
class _Side {
  static const bg = Color(0xFF0F172A);
  static const bgDeep = Color(0xFF0B1222);
  static const text = Color(0xFFE2E8F0);
  static const muted = Color(0xFF94A3B8);
  static const faint = Color(0xFF64748B);
  static const hover = Color(0x14FFFFFF);
  static const line = Color(0x1FFFFFFF);
  static const active = Color(0xFF4F46E5);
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
    final collapsed = ref.watch(sidebarCollapsedProvider) || MediaQuery.sizeOf(context).width < 1100;
    return Scaffold(
      body: Row(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: collapsed ? 72 : 244,
          color: _Side.bg,
          child: _Sidebar(items: items, selected: selected, collapsed: collapsed, user: user),
        ),
        Expanded(
          child: Column(children: [
            _TopBar(location: location, items: items, selected: selected),
            Expanded(child: child),
          ]),
        ),
      ]),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.items, required this.selected, required this.collapsed, required this.user});
  final List<NavItem> items;
  final int selected;
  final bool collapsed;
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final company = ref.watch(settingsProvider).value?.companyName ?? 'Burj Sydney';
    final navChildren = <Widget>[];
    String? lastSection;
    for (final (i, item) in items.indexed) {
      if (item.section != lastSection) {
        if (lastSection != null) navChildren.add(const SizedBox(height: 18));
        if (!collapsed) {
          navChildren.add(Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(item.section.toUpperCase(), style: const TextStyle(color: _Side.faint, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
          ));
        } else if (lastSection != null) {
          navChildren.add(const Divider(indent: 14, endIndent: 14, color: _Side.line, height: 1));
          navChildren.add(const SizedBox(height: 10));
        }
        lastSection = item.section;
      }
      navChildren.add(_NavTile(item: item, active: i == selected, collapsed: collapsed, badge: item.path == '/notifications' ? unread : 0));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        height: 60,
        color: _Side.bgDeep,
        padding: EdgeInsets.symmetric(horizontal: collapsed ? 18 : 16),
        child: Row(children: [
          const BrandMark(size: 34),
          if (!collapsed) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(company, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                const Text('Project Manager', style: TextStyle(color: _Side.muted, fontSize: 11.5)),
              ]),
            ),
          ],
        ]),
      ),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(10, 18, 10, 8), children: navChildren)),
      const Divider(height: 1, color: _Side.line),
      Container(
        color: _Side.bgDeep,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: collapsed
            ? IconButton(
                tooltip: 'Expand sidebar',
                onPressed: () => ref.read(sidebarCollapsedProvider.notifier).toggle(),
                icon: const Icon(Icons.keyboard_double_arrow_right_rounded, color: _Side.muted),
              )
            : Row(children: [
                const Icon(Icons.help_outline_rounded, size: 18, color: _Side.muted),
                const SizedBox(width: 10),
                const Expanded(child: Text('v1.0 · Help & support', style: TextStyle(color: _Side.muted, fontSize: 12.5))),
                IconButton(
                  tooltip: 'Collapse sidebar',
                  onPressed: () => ref.read(sidebarCollapsedProvider.notifier).toggle(),
                  icon: const Icon(Icons.keyboard_double_arrow_left_rounded, size: 20, color: _Side.muted),
                ),
              ]),
      ),
    ]);
  }
}

class _NavTile extends StatefulWidget {
  const _NavTile({required this.item, required this.active, required this.collapsed, this.badge = 0});
  final NavItem item;
  final bool active;
  final bool collapsed;
  final int badge;
  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final fg = active ? Colors.white : (_hover ? _Side.text : _Side.muted);
    final icon = Icon(active ? widget.item.activeIcon : widget.item.icon, size: 19, color: fg);
    final tile = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => context.go(widget.item.path),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(vertical: 1.5),
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 12),
          decoration: BoxDecoration(
            color: active ? _Side.active : (_hover ? _Side.hover : Colors.transparent),
            borderRadius: BorderRadius.circular(7),
            boxShadow: active ? [BoxShadow(color: _Side.active.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2))] : null,
          ),
          child: Row(mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
            widget.badge > 0 && widget.collapsed ? Badge(label: Text('${widget.badge}'), backgroundColor: const Color(0xFFEF4444), child: icon) : icon,
            if (!widget.collapsed) ...[
              const SizedBox(width: 12),
              Expanded(child: Text(widget.item.label, style: TextStyle(color: fg, fontSize: 13.5, fontWeight: active ? FontWeight.w600 : FontWeight.w500))),
              if (widget.badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: active ? Colors.white.withValues(alpha: 0.25) : const Color(0xFFEF4444), borderRadius: BorderRadius.circular(999)),
                  child: Text('${widget.badge}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
            ],
          ]),
        ),
      ),
    );
    return widget.collapsed ? Tooltip(message: widget.item.label, preferBelow: false, child: tile) : tile;
  }
}

/// Breadcrumb trail for the current location, e.g. Home › Projects › Project.
List<String> _crumbs(String location, List<NavItem> items, int selected) {
  if (location == '/') return const ['Home', 'Dashboard'];
  final section = items[selected].label;
  final title = titleFor(location);
  return ['Home', section, if (title != section) title];
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.location, required this.items, required this.selected});
  final String location;
  final List<NavItem> items;
  final int selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final crumbs = _crumbs(location, items, selected);
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.border))),
      child: Row(children: [
        Icon(Icons.home_outlined, size: 17, color: p.faint),
        const SizedBox(width: 8),
        for (final (i, c) in crumbs.indexed) ...[
          if (i > 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.chevron_right_rounded, size: 16, color: p.faint)),
          i == 0
              ? InkWell(onTap: () => context.go('/'), child: Text(c, style: context.tt.bodyMedium?.copyWith(color: p.muted)))
              : Text(c, style: i == crumbs.length - 1 ? context.tt.bodyMedium?.copyWith(color: p.text, fontWeight: FontWeight.w600) : context.tt.bodyMedium?.copyWith(color: p.muted)),
        ],
        const Spacer(),
        SizedBox(width: 320, child: _SearchBox()),
        const SizedBox(width: 8),
        _ThemeButton(),
        _BellButton(unread: unread),
        Container(width: 1, height: 28, margin: const EdgeInsets.symmetric(horizontal: 10), color: p.border),
        _AccountMenu(),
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
    final p = context.pal;
    return SizedBox(
      height: 38,
      child: TextField(
        controller: _c,
        textInputAction: TextInputAction.search,
        style: context.tt.bodyMedium,
        decoration: InputDecoration(
          hintText: 'Search projects, LPO, clients…',
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          filled: true,
          fillColor: p.surfaceAlt,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: p.border)),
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
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (c, a) => RotationTransition(turns: Tween(begin: 0.75, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
        child: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, key: ValueKey(dark)),
      ),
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
          child: const Icon(Icons.notifications_none_rounded),
        ),
      );
}

class _AccountMenu extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 48),
      onSelected: (v) {
        if (v == 'logout') ref.read(authControllerProvider.notifier).logout();
        if (v == 'settings') context.go('/settings');
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Row(children: [
            AppAvatar(user.name, size: 34),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.name, style: context.tt.titleSmall),
              Text(user.email ?? user.role.label, style: context.tt.bodySmall),
            ]),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'settings', child: ListTile(dense: true, leading: Icon(Icons.settings_outlined, size: 18), title: Text('Settings'))),
        const PopupMenuItem(value: 'logout', child: ListTile(dense: true, leading: Icon(Icons.logout_rounded, size: 18), title: Text('Sign out'))),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AppAvatar(user.name, size: 32),
          if (isDesktopLayout(context)) ...[
            const SizedBox(width: 10),
            Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.name, style: context.tt.titleSmall?.copyWith(fontSize: 13)),
              Text(user.role.label, style: context.tt.bodySmall?.copyWith(fontSize: 11.5)),
            ]),
            const SizedBox(width: 6),
            Icon(Icons.expand_more_rounded, size: 18, color: context.pal.muted),
          ],
        ]),
      ),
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

    return Scaffold(
      extendBody: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          color: p.bg,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 60,
              child: Row(children: [
                const SizedBox(width: 8),
                if (!isRoot)
                  IconButton(onPressed: () => context.canPop() ? context.pop() : context.go(current.path), icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: p.text))
                else ...[
                  const SizedBox(width: 8),
                  const BrandMark(size: 30),
                ],
                const SizedBox(width: 10),
                Expanded(child: Text(isRoot ? current.label : titleFor(location), style: context.tt.titleLarge, overflow: TextOverflow.ellipsis)),
                _BellButton(unread: unread),
                GestureDetector(
                  onTap: () => _showMore(context, ref),
                  child: Padding(padding: const EdgeInsets.fromLTRB(4, 4, 16, 4), child: AppAvatar(user.name, size: 34)),
                ),
              ]),
            ),
          ),
        ),
      ),
      body: child,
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
                trailing: Icon(Icons.chevron_right_rounded, color: p.faint),
                onTap: () {
                  Navigator.pop(c);
                  context.go(i.path);
                },
              ),
            ListTile(
              leading: IconBadge(c.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 36),
              title: Text(c.isDark ? 'Light mode' : 'Dark mode'),
              onTap: () {
                Navigator.pop(c);
                ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness);
              },
            ),
            ListTile(
              leading: const IconBadge(Icons.logout_rounded, tone: BadgeTone.critical, size: 36),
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
      if (role.canManageProjects) (Icons.create_new_folder_outlined, 'New project', 'Client, LPO, scope and team', BadgeTone.brand, () => context.go('/projects/new')),
      if (role.canRecordSite) (Icons.edit_note_rounded, 'Daily report', 'Open a project, then Site work', BadgeTone.success, () => context.go('/projects?status=ONGOING')),
      if (role.canWriteFinance) (Icons.receipt_long_outlined, 'New invoice', 'Raise an invoice with VAT', BadgeTone.violet, () => context.go('/accounts')),
      if (role.canManageProjects) (Icons.business_outlined, 'New client', 'Company, TRN and contacts', BadgeTone.info, () => context.go('/clients')),
      (Icons.notifications_none_rounded, 'Alerts', 'Deadlines, payments and more', BadgeTone.warning, () => context.go('/notifications')),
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
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]),
              boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 5))],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
          ),
        ),
      );
}
