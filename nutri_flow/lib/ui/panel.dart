import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'buttons.dart';
import 'ui_strings.dart';

/// The L1 frame every list sits in: surface fill, hairline edge, soft lift,
/// rounded corners, and hairline dividers between rows.
BoxDecoration panelDecoration(BuildContext context) {
  final p = context.palette;
  final m = context.metrics;
  return BoxDecoration(
    color: p.surface,
    borderRadius: m.panelRadius,
    border: Border.all(color: p.hairline, width: m.hairlineWidth),
    boxShadow: p.shadowSoft,
  );
}

/// A framed panel for a short, fixed set of rows (a day's five meal slots,
/// a settings group). For long or variable lists use [SliverPanel].
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return DecoratedBox(
      decoration: panelDecoration(context),
      child: ClipRRect(
        borderRadius: m.panelRadius,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const PanelDivider(),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A lazily built framed list — the body of every list page.
class SliverPanel extends StatelessWidget {
  const SliverPanel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final r = Radius.circular(m.radiusPanel);
    return DecoratedSliver(
      decoration: panelDecoration(context),
      sliver: SliverList.separated(
        itemCount: itemCount,
        separatorBuilder: (_, _) => const PanelDivider(),
        itemBuilder: (context, i) {
          // Clip the first and last rows to the panel's corners so their ink
          // stays inside the frame.
          final radius = BorderRadius.vertical(
            top: i == 0 ? r : Radius.zero,
            bottom: i == itemCount - 1 ? r : Radius.zero,
          );
          return ClipRRect(
            borderRadius: radius,
            child: Material(
              type: MaterialType.transparency,
              child: itemBuilder(context, i),
            ),
          );
        },
      ),
    );
  }
}

/// A one-off framed block inside a sliver list (empty, loading and error
/// states keep the list's frame).
class SliverPanelBox extends StatelessWidget {
  const SliverPanelBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(child: Panel(children: [child]));
  }
}

class PanelDivider extends StatelessWidget {
  const PanelDivider({super.key});

  @override
  Widget build(BuildContext context) => const Divider(height: 1);
}

/// One row of a list. Rows that open something get a chevron so they read
/// as tappable without hover; [menu] adds a ⋯ button with more actions.
///
/// Heights are minimums: a row grows with the text scale.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.menu,
    this.selected = false,
    this.showChevron,
    this.titleStyle,
    this.semanticLabel,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? menu;
  final bool selected;

  /// Defaults to `onTap != null`.
  final bool? showChevron;

  /// Override for muted placeholder rows ("لم تُضَف وجبة").
  final TextStyle? titleStyle;

  /// Replaces the merged title + subtitle as the accessible name.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final chevron = showChevron ?? onTap != null;

    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: m.rowMinHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: m.s4,
          end: chevron || menu != null ? m.s1 : m.s4,
          top: m.s2,
          bottom: m.s2,
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, SizedBox(width: m.s3)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: titleStyle ?? context.text.titleMedium),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: context.text.bodyMedium?.copyWith(
                        color: p.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[SizedBox(width: m.s3), trailing!],
            ?menu,
            if (chevron)
              Padding(
                padding: EdgeInsetsDirectional.only(start: m.s1, end: m.s2),
                // chevron_right mirrors in RTL, so it always points "forward".
                child: Icon(
                  Icons.chevron_right,
                  color: p.inkMuted,
                  size: m.iconMedium,
                ),
              ),
          ],
        ),
      ),
    );

    return Semantics(
      button: onTap != null,
      selected: selected,
      label: semanticLabel,
      child: Material(
        color: selected ? p.accentWeak : Colors.transparent,
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// One entry in a row's ⋯ menu.
class RowMenuItem {
  const RowMenuItem({
    required this.label,
    required this.onSelected,
    this.icon,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onSelected;
  final IconData? icon;

  /// Coloured as danger; the action itself must still confirm by name.
  final bool destructive;
}

/// The ⋯ button at the end of a row or header.
class RowMenu extends StatelessWidget {
  const RowMenu({
    super.key,
    required this.items,
    this.tooltip = UiStrings.moreActions,
  });

  final List<RowMenuItem> items;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return MenuAnchor(
      menuChildren: [
        for (final item in items)
          MenuItemButton(
            leadingIcon: item.icon == null
                ? null
                : Icon(
                    item.icon,
                    color: item.destructive ? p.danger : p.inkMuted,
                  ),
            style: MenuItemButton.styleFrom(
              foregroundColor: item.destructive ? p.danger : p.ink,
              minimumSize: Size(m.hitTarget * 3, m.hitTarget),
              textStyle: context.text.bodyLarge,
            ),
            onPressed: item.onSelected,
            child: Text(item.label),
          ),
      ],
      builder: (context, controller, _) => AppIconButton(
        icon: Icons.more_horiz,
        tooltip: tooltip,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// A checklist row: the whole row toggles.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: AppListRow(
        title: label,
        subtitle: subtitle,
        showChevron: false,
        titleStyle: context.text.bodyLarge,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        leading: Checkbox(
          value: value,
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
        ),
      ),
    );
  }
}

/// A row with a switch at its end, for an instant on/off setting.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: AppListRow(
        title: label,
        subtitle: subtitle,
        showChevron: false,
        titleStyle: context.text.bodyLarge,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        trailing: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}

/// A single-choice row. Wrap a group of these in [RadioGroup].
class RadioRow<T> extends StatelessWidget {
  const RadioRow({
    super.key,
    required this.value,
    required this.label,
    this.subtitle,
  });

  final T value;
  final String label;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final registry = RadioGroup.maybeOf<T>(context);
    return MergeSemantics(
      child: AppListRow(
        title: label,
        subtitle: subtitle,
        showChevron: false,
        titleStyle: context.text.bodyLarge,
        onTap: registry == null ? null : () => registry.onChanged(value),
        leading: Radio<T>(value: value),
      ),
    );
  }
}

/// A round initial for a person (plans list).
class InitialAvatar extends StatelessWidget {
  const InitialAvatar(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final initial = name.trim().isEmpty ? '' : name.trim().characters.first;
    return ExcludeSemantics(
      child: SizedBox.square(
        // Grows with the text size so the initial never spills out.
        dimension: MediaQuery.textScalerOf(context).scale(m.avatar),
        child: DecoratedBox(
          decoration: BoxDecoration(color: p.sunken, shape: BoxShape.circle),
          child: Center(
            child: Text(
              initial,
              style: context.text.titleMedium?.copyWith(color: p.inkMuted),
            ),
          ),
        ),
      ),
    );
  }
}

/// A square image thumbnail with a neutral placeholder.
class ImageThumb extends StatelessWidget {
  const ImageThumb({
    super.key,
    this.url,
    this.placeholderIcon = Icons.restaurant,
  });

  final String? url;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final placeholder = ColoredBox(
      color: p.sunken,
      child: Center(
        child: Icon(placeholderIcon, size: m.iconMedium, color: p.inkMuted),
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: m.controlRadius,
        child: SizedBox.square(
          dimension: m.thumb,
          child: url == null || url!.isEmpty
              ? placeholder
              : CachedNetworkImage(
                  imageUrl: url!,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => placeholder,
                  errorWidget: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }
}
