import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Polaris-style modal: header with title and close button, divider,
/// scrollable body, divider, footer with right-aligned actions.
///
/// On phones it docks to the bottom of the screen as a rounded card with
/// full-width footer buttons, so it feels native rather than a shrunk desktop modal.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, this.content, this.actions = const [], this.maxWidth = 620, this.icon, this.subtitle});

  final Widget title;
  final Widget? subtitle;
  final Widget? content;
  final List<Widget> actions;
  final double maxWidth;

  /// Optional leading icon in the header (for example a warning for destructive confirms).
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final radius = BorderRadius.circular(narrow ? 20 : 12);
    // Forms pass their preferred width as SizedBox(width: …); size the modal to fit it.
    final c = content;
    final width = c is SizedBox && c.width != null ? math.min(maxWidth, c.width! + 32) : maxWidth;

    final header = Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 20 : 16, narrow ? 6 : 12, 8, narrow ? 12 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[icon!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultTextStyle.merge(
                  style: TextStyle(fontSize: narrow ? 16 : 14, fontWeight: FontWeight.w600, color: p.text, height: 1.3, letterSpacing: -0.1),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  child: title,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  DefaultTextStyle.merge(
                    style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.35),
                    child: subtitle!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          ModalCloseButton(onPressed: () => Navigator.maybePop(context)),
        ],
      ),
    );

    final footer = actions.isEmpty
        ? null
        : Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, narrow ? 16 : 12),
            child: narrow
                ? Row(
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: SizedBox(height: 44, child: actions[i]))],
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), actions[i]],
                    ],
                  ),
          );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (narrow) const SheetHandle(),
        header,
        Divider(height: 1, thickness: 1, color: p.border),
        if (content != null)
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(narrow ? 20 : 16, 16, narrow ? 20 : 16, 16),
              child: DefaultTextStyle.merge(
                style: TextStyle(fontSize: 13, color: p.text, height: 1.45),
                child: content!,
              ),
            ),
          ),
        if (footer != null) ...[Divider(height: 1, thickness: 1, color: p.border), footer],
      ],
    );

    return Dialog(
      alignment: narrow ? Alignment.bottomCenter : Alignment.center,
      insetPadding: narrow ? const EdgeInsets.fromLTRB(8, 48, 8, 8) : const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: radius,
            border: context.isDark ? Border.all(color: p.border) : null,
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 32, offset: Offset(0, 16), spreadRadius: -4),
              BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1)),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Material(type: MaterialType.transparency, child: body),
          ),
        ),
      ),
    );
  }
}

/// Small square ghost button with an X, used in modal and sheet headers.
class ModalCloseButton extends StatelessWidget {
  const ModalCloseButton({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: 'Close',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: const Key('modal-close'),
          borderRadius: BorderRadius.circular(8),
          hoverColor: p.neutralSoft,
          onTap: onPressed,
          child: SizedBox(width: 32, height: 32, child: Icon(LucideIcons.x, size: 18, color: p.muted)),
        ),
      ),
    );
  }
}

/// Rounded grab handle shown at the top of mobile sheets.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 8, bottom: 6),
      width: 36,
      height: 4,
      decoration: BoxDecoration(color: context.pal.borderStrong.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(99)),
    ),
  );
}

/// Bottom sheet with a grab handle, a title row with close button, and a scrollable body.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  Widget? leading,
  required WidgetBuilder builder,
  EdgeInsets padding = const EdgeInsets.fromLTRB(16, 4, 16, 16),
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (c) {
      final p = c.pal;
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 10, 12),
              child: Row(
                children: [
                  if (leading != null) ...[leading, const SizedBox(width: 12)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text, letterSpacing: -0.2, height: 1.25),
                        ),
                        if (subtitle != null) ...[const SizedBox(height: 3), Text(subtitle, style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.35))],
                      ],
                    ),
                  ),
                  ModalCloseButton(onPressed: () => Navigator.pop(c)),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(padding: padding, child: builder(c)),
            ),
          ],
        ),
      );
    },
  );
}

/// A tappable row for sheets: icon badge, title, optional description, chevron.
class SheetOption extends StatelessWidget {
  const SheetOption({super.key, required this.icon, required this.title, this.description, this.onTap, this.iconBg, this.iconFg, this.danger = false});
  final IconData icon;
  final String title;
  final String? description;
  final VoidCallback? onTap;
  final Color? iconBg, iconFg;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: iconBg ?? (danger ? p.dangerSoft : p.neutralSoft), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 19, color: iconFg ?? (danger ? p.danger : p.text)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: danger ? p.danger : p.text),
                      ),
                      if (description != null)
                        Text(
                          description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.muted, height: 1.35),
                        ),
                    ],
                  ),
                ),
                if (!danger) Icon(LucideIcons.chevronRight, size: 18, color: p.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
