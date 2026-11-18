import 'package:flutter/material.dart';

import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';

enum InkButtonKind { primary, secondary, ghost, danger, accent }

/// A pill button. Primary is the one commit action of a screen or sheet and
/// lives in the bottom third. Pressing scales it slightly (instant under
/// reduced motion); a busy button shows a spinner and ignores taps.
class InkButton extends StatefulWidget {
  const InkButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.kind = InkButtonKind.primary,
    this.expand = false,
    this.busy = false,
    this.compact = false,
  });

  const InkButton.secondary({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.expand = false,
    this.busy = false,
    this.compact = false,
  }) : kind = InkButtonKind.secondary;

  const InkButton.ghost({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.expand = false,
    this.compact = false,
  }) : kind = InkButtonKind.ghost,
       busy = false;

  final String label;
  final VoidCallback? onPressed;
  final InkIcons? icon;
  final InkButtonKind kind;
  final bool expand;
  final bool busy;

  /// 40 pt tall instead of 52, for buttons inside cards and rows. The hit
  /// area stays 48.
  final bool compact;

  @override
  State<InkButton> createState() => _InkButtonState();
}

class _InkButtonState extends State<InkButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final enabled = widget.onPressed != null && !widget.busy;
    var (bg, fg) = switch (widget.kind) {
      InkButtonKind.primary => (c.primary, c.onPrimary),
      InkButtonKind.secondary => (c.sunken, c.ink),
      InkButtonKind.ghost => (Colors.transparent, c.ink),
      InkButtonKind.danger => (c.danger, c.onDanger),
      InkButtonKind.accent => (c.accent, c.onAccent),
    };
    // Disabled reads as disabled through its own colours, not through
    // opacity, so its label keeps 4.5:1.
    if (!enabled && !widget.busy && widget.kind != InkButtonKind.ghost) {
      (bg, fg) = (c.disabled, c.onDisabled);
    }
    final height = widget.compact ? 40.0 : InkSpace.controlHeight;
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.busy)
          SizedBox.square(
            dimension: InkSpace.iconSmall,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (widget.icon != null)
          InkIcon(widget.icon!, size: InkSpace.iconSmall, color: fg),
        if (widget.busy || widget.icon != null)
          const SizedBox(width: InkSpace.s2),
        Flexible(
          child: Text(
            widget.label,
            style: context.type.button.copyWith(color: fg),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: context.motionFor(context.motion.quick),
        curve: context.motion.easeOut,
        child: Material(
          color: bg,
          shape: InkSpace.pill,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? widget.onPressed : null,
            onHighlightChanged: (v) => setState(() => _down = v),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height, minWidth: height),
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: widget.compact ? InkSpace.s4 : InkSpace.s6,
                  vertical: InkSpace.s2,
                ),
                child: Center(widthFactor: 1, child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round icon-only button with a 48 pt hit area and a tooltip that
/// doubles as its accessible name.
class InkIconButton extends StatelessWidget {
  const InkIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
    this.filled = false,
    this.color,
    this.background,
    this.size = 44,
  });

  final InkIcons icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final Color? color;
  final Color? background;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return Tooltip(
      message: tooltip,
      // excludeSemantics drops the InkWell's own tap action, so the node
      // carries it itself; without it a screen reader cannot press.
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        onTap: onPressed,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: InkSpace.hit,
          child: Center(
            child: Material(
              color: background ?? (filled ? c.sunken : Colors.transparent),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox.square(
                  dimension: size,
                  child: Center(
                    child: InkIcon(
                      icon,
                      color: (color ?? c.ink).withValues(
                        alpha: onPressed == null ? 0.4 : 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The back button for pushed pages; mirrors with reading direction.
class InkBackButton extends StatelessWidget {
  const InkBackButton({super.key, this.color, this.background});

  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) => InkIconButton(
    // Drawn for LTR (points left, to the start); mirrors to point right in
    // Arabic.
    icon: InkIcons.arrowLeft,
    tooltip: inkL10n(context).actionBack,
    color: color,
    background: background,
    filled: background == null,
    onPressed: () => Navigator.of(context).maybePop(),
  );
}
