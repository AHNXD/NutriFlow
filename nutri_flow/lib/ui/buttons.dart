import 'package:flutter/material.dart';

import '../theme/tokens.dart';

enum AppButtonKind {
  /// The one main action on a screen or footer.
  primary,

  /// An alternative action next to the primary one.
  secondary,

  /// Low-emphasis actions: Cancel, inline "add", links in empty states.
  ghost,

  /// Confirms an irreversible action. Only inside a confirmation dialog.
  danger,

  /// A quiet, neutral text action next to a stronger one ("نسخ تفاصيل الخطأ").
  subtle,
}

/// The app's button. Always carries a visible verb-first label; icon-only
/// controls use [AppIconButton].
///
/// [busy] shows progress in place of the icon and ignores further taps while
/// an action is in flight — the button keeps its size and stays focusable,
/// so the layout does not jump and a screen reader still finds it.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.icon,
    this.busy = false,
    this.expand = false,
    this.autofocus = false,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.expand = false,
    this.autofocus = false,
  }) : kind = AppButtonKind.secondary;

  const AppButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.expand = false,
    this.autofocus = false,
  }) : kind = AppButtonKind.ghost;

  const AppButton.subtle({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.expand = false,
    this.autofocus = false,
  }) : kind = AppButtonKind.subtle;

  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.expand = false,
    this.autofocus = false,
  }) : kind = AppButtonKind.danger;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final IconData? icon;
  final bool busy;

  /// Fill the available width (stacked footer buttons on a phone).
  final bool expand;

  /// Takes keyboard focus when it appears (Cancel in a confirmation).
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final onTap = busy ? () {} : onPressed;

    final Widget? leading = busy
        ? SizedBox.square(
            dimension: m.iconSmall,
            child: CircularProgressIndicator(
              strokeWidth: m.focusWidth,
              color: switch (kind) {
                AppButtonKind.primary => p.onAccent,
                AppButtonKind.danger => p.onDanger,
                AppButtonKind.secondary ||
                AppButtonKind.ghost ||
                AppButtonKind.subtle => p.accent,
              },
            ),
          )
        : icon == null
        ? null
        : Icon(icon, size: m.iconMedium);

    // Wraps at large text sizes; never cut with an ellipsis.
    final child = Text(label, textAlign: TextAlign.center);

    final button = switch (kind) {
      AppButtonKind.primary =>
        leading == null
            ? FilledButton(onPressed: onTap, autofocus: autofocus, child: child)
            : FilledButton.icon(
                onPressed: onTap,
                autofocus: autofocus,
                icon: leading,
                label: child,
              ),
      AppButtonKind.danger => FilledButton.icon(
        onPressed: onTap,
        autofocus: autofocus,
        style: FilledButton.styleFrom(
          backgroundColor: p.danger,
          foregroundColor: p.onDanger,
        ),
        icon: leading,
        label: child,
      ),
      AppButtonKind.secondary =>
        leading == null
            ? OutlinedButton(
                onPressed: onTap,
                autofocus: autofocus,
                child: child,
              )
            : OutlinedButton.icon(
                onPressed: onTap,
                autofocus: autofocus,
                icon: leading,
                label: child,
              ),
      AppButtonKind.subtle => TextButton.icon(
        onPressed: onTap,
        autofocus: autofocus,
        style: TextButton.styleFrom(foregroundColor: p.inkMuted),
        icon: leading,
        label: child,
      ),
      AppButtonKind.ghost =>
        leading == null
            ? TextButton(onPressed: onTap, autofocus: autofocus, child: child)
            : TextButton.icon(
                onPressed: onTap,
                autofocus: autofocus,
                icon: leading,
                label: child,
              ),
    };

    final semantic = Semantics(
      button: true,
      enabled: onPressed != null,
      liveRegion: busy,
      child: button,
    );
    return expand
        ? SizedBox(width: double.infinity, child: semantic)
        : semantic;
  }
}

/// A square, icon-only control. The [tooltip] is required: it shows on hover
/// and long-press, and is also the control's accessible name. Write it as
/// the verb-first label the button would have had ("حذف الوجبة", not "حذف").
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.shortcut,
    this.selected = false,
    this.selectedIcon,
    this.color,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Shown after the label in the tooltip, e.g. "Ctrl+F".
  final String? shortcut;

  final bool selected;

  /// Override for the rare icon that carries meaning (e.g. danger).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final p = context.palette;
    final message = shortcut == null ? tooltip : '$tooltip  $shortcut';
    return Tooltip(
      message: message,
      excludeFromSemantics: true,
      child: Semantics(
        label: tooltip,
        button: true,
        selected: selected,
        enabled: onPressed != null,
        excludeSemantics: true,
        child: IconButton(
          onPressed: onPressed,
          isSelected: selected,
          icon: Icon(icon),
          selectedIcon: Icon(selectedIcon ?? icon),
          color: color ?? (selected ? p.accent : null),
          style: IconButton.styleFrom(
            fixedSize: Size.square(m.hitTarget),
            minimumSize: Size.square(m.hitTarget),
            backgroundColor: selected ? p.accentWeak : null,
          ),
        ),
      ),
    );
  }
}
