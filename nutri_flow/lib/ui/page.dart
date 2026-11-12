import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'content_width.dart';
import 'ui_strings.dart';

/// The top of every page: a back control when there is somewhere to go
/// back to, the title, one supporting line (a sentence on lists, metadata on
/// records), and the page's actions — the primary one labelled, the rest in
/// an overflow menu.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Defaults to "whenever the current navigator can pop".
  final bool? showBack;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final compact = context.isCompact;
    final canPop = showBack ?? ModalRoute.of(context)?.canPop ?? false;
    final titleStyle = compact
        ? context.text.titleLarge
        : context.text.headlineSmall;

    final titleBlock = Padding(
      // Lines the title's first baseline up with a 48 px control.
      padding: EdgeInsetsDirectional.only(top: m.s1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: titleStyle)),
          if (subtitle != null)
            Text(
              subtitle!,
              style: context.text.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
        ],
      ),
    );
    final actionBar = Wrap(
      spacing: m.s2,
      runSpacing: m.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );
    // With large text on a phone the actions move under the title, so the
    // title keeps the full width instead of breaking letter by letter.
    final stack = compact && context.textIsLarge;

    return Padding(
      padding: EdgeInsetsDirectional.only(top: m.s2, bottom: m.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: m.s3,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (canPop) ...[
                AppIconButton(
                  icon: Icons.adaptive.arrow_back,
                  tooltip: UiStrings.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                SizedBox(width: m.s1),
              ],
              Expanded(child: titleBlock),
              if (actions.isNotEmpty && !stack) ...[
                SizedBox(width: m.s2),
                actionBar,
              ],
            ],
          ),
          if (actions.isNotEmpty && stack) actionBar,
        ],
      ),
    );
  }
}

/// A scrolling page: [header] on top, then [slivers], all capped to
/// [size] and centred. [footer] stays pinned to the bottom and above the
/// keyboard. [onRefresh] adds pull-to-refresh.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.header,
    required this.slivers,
    this.size = ContentSize.content,
    this.footer,
    this.onRefresh,
    this.controller,
  });

  final Widget header;
  final List<Widget> slivers;
  final ContentSize size;
  final Widget? footer;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    Widget scroll = CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverContentWidth(
          size: size,
          bottom: m.s12,
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(child: header),
              ...slivers,
            ],
          ),
        ),
      ],
    );
    if (onRefresh != null) {
      scroll = RefreshIndicator(onRefresh: onRefresh!, child: scroll);
    }
    return Scaffold(
      backgroundColor: context.palette.canvas,
      body: SafeArea(
        bottom: footer == null,
        child: Column(
          children: [
            Expanded(child: scroll),
            ?footer,
          ],
        ),
      ),
    );
  }
}

/// The bar pinned under a form or a preview: the primary action first (the
/// start side), secondary after it. On a phone the primary button fills the
/// remaining width.
class StickyFooter extends StatelessWidget {
  const StickyFooter({
    super.key,
    required this.primary,
    this.secondary,
    this.size = ContentSize.form,
  });

  final Widget primary;
  final Widget? secondary;
  final ContentSize size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(
          top: BorderSide(color: p.hairline, width: m.hairlineWidth),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ContentWidth(
          size: size,
          top: m.s3,
          bottom: m.s3,
          // Large text on a phone: the buttons stack at full width so
          // neither label has to break mid-word.
          child: context.isCompact && context.textIsLarge
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: m.s2,
                  children: [primary, ?secondary],
                )
              : Row(
                  children: [
                    Expanded(child: primary),
                    if (secondary != null) ...[
                      SizedBox(width: m.s3),
                      secondary!,
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// A section's heading inside a page: a short label and an optional action
/// on the same line (e.g. "تحديد الكل").
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.top});

  final String title;
  final Widget? action;

  /// Space above; defaults to the section gap.
  final double? top;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsetsDirectional.only(top: top ?? m.s6, bottom: m.s2),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.text.titleSmall),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Joins metadata parts with a middle dot: "7 أيام · صيام 16 ساعة".
class MetaLine extends StatelessWidget {
  const MetaLine(this.parts, {super.key, this.style});

  final List<String> parts;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text(
      parts.where((p) => p.isNotEmpty).join(' · '),
      style:
          style ??
          context.text.bodyMedium?.copyWith(color: context.palette.inkMuted),
    );
  }
}
