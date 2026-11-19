import 'package:flutter/material.dart';

import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';
import 'package:nutri_flow/widgets/page.dart';

/// Opens a Fresh Ink sheet: springs up (instant under reduced motion),
/// drag handle, radius 28. Forms and pickers all open this way.
Future<T?> showInkSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool fullHeight = false,
}) {
  final motion = context.motion;
  final reduce = context.reduceMotion;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: AnimationStyle(
      duration: reduce ? Duration.zero : motion.sheet,
      reverseDuration: reduce ? Duration.zero : motion.change,
      curve: motion.spring,
      reverseCurve: motion.easeOut,
    ),
    constraints: BoxConstraints(
      maxWidth: InkSpace.maxContent,
      maxHeight: MediaQuery.sizeOf(context).height * (fullHeight ? 0.94 : 0.9),
    ),
    builder: (context) => fullHeight
        ? SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.94,
            child: builder(context),
          )
        : builder(context),
  );
}

/// The body of a form sheet: a title, scrolling content, and the primary
/// action pinned at the bottom (always in the bottom third, above the
/// keyboard).
class InkSheetScaffold extends StatelessWidget {
  const InkSheetScaffold({
    required this.title,
    required this.children,
    super.key,
    this.subtitle,
    this.primary,
    this.secondary,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// Usually an expanded [InkButton].
  final Widget? primary;
  final Widget? secondary;

  /// Next to the title (a delete button, say).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: t.title)),
              if (subtitle != null)
                Text(subtitle!, style: t.body.copyWith(color: c.inkMuted)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
    // With large text (or a short screen) a pinned title can take the
    // whole sheet: it then scrolls with the content, and only the action
    // stays pinned.
    final pinHeader =
        !largeText(context) && MediaQuery.sizeOf(context).height >= 480;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pinHeader)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                InkSpace.gutter,
                0,
                InkSpace.s3,
                InkSpace.s3,
              ),
              child: header,
            ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsetsDirectional.fromSTEB(
                InkSpace.gutter,
                pinHeader ? InkSpace.s2 : 0,
                InkSpace.gutter,
                InkSpace.s6,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!pinHeader) ...[
                    header,
                    const SizedBox(height: InkSpace.s5),
                  ],
                  ...children,
                ],
              ),
            ),
          ),
          if (primary != null || secondary != null)
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    InkSpace.gutter,
                    InkSpace.s3,
                    InkSpace.gutter,
                    InkSpace.s3,
                  ),
                  child: Row(
                    children: [
                      if (secondary != null) ...[
                        secondary!,
                        const SizedBox(width: InkSpace.s3),
                      ],
                      if (primary != null) Expanded(child: primary!),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Destructive confirmation as a short sheet: what goes, and the button
/// that does it named for the action.
Future<bool> confirmInk(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
}) async {
  final ok = await showInkSheet<bool>(
    context,
    builder: (context) => InkSheetScaffold(
      title: title,
      primary: InkButton(
        label: confirmLabel,
        kind: InkButtonKind.danger,
        expand: true,
        onPressed: () => Navigator.of(context).pop(true),
      ),
      secondary: InkButton.secondary(
        label: inkL10n(context).actionCancel,
        onPressed: () => Navigator.of(context).pop(false),
      ),
      children: [
        Text(
          body,
          style: context.type.body.copyWith(color: context.ink.inkMuted),
        ),
      ],
    ),
  );
  return ok ?? false;
}
