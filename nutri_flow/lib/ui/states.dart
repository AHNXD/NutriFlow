import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/tokens.dart';
import 'buttons.dart';
import 'dialogs.dart';
import 'panel.dart';
import 'ui_strings.dart';

/// A plain-language message for something that failed. Never shows raw
/// exception text to the user; the original error stays in the logs.
String friendlyMessage(Object error) {
  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error.toString().contains('SocketException') ||
      error.toString().contains('ClientException') ||
      error.toString().contains('Failed host lookup')) {
    return UiStrings.offlineBody;
  }
  return UiStrings.genericErrorBody;
}

/// The block shown inside a panel when there is nothing to list, nothing
/// matched, or loading failed. It keeps the page's structure: the header and
/// the list frame stay, only the frame's content changes.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.title,
    this.body,
    this.icon,
    this.action,
    this.tone = StateTone.neutral,
  });

  final String title;
  final String? body;
  final IconData? icon;
  final Widget? action;
  final StateTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final iconColor = tone == StateTone.error ? p.danger : p.inkMuted;
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: m.s6,
        vertical: m.s8,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: m.emptyStateMaxWidth),
          child: Semantics(
            liveRegion: tone == StateTone.error,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: m.iconMedium + m.s1, color: iconColor),
                  SizedBox(height: m.s3),
                ],
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: context.text.titleMedium,
                ),
                if (body != null) ...[
                  SizedBox(height: m.s1),
                  Text(
                    body!,
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(color: p.inkMuted),
                  ),
                ],
                if (action != null) ...[SizedBox(height: m.s4), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum StateTone { neutral, error }

/// Error state with a retry button, for inside a panel.
class ErrorMessage extends StatelessWidget {
  const ErrorMessage({
    super.key,
    required this.error,
    this.onRetry,
    this.title = UiStrings.loadFailedTitle,
  });

  final Object error;
  final VoidCallback? onRetry;
  final String title;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return StateMessage(
      tone: StateTone.error,
      icon: Icons.error_outline,
      title: title,
      body: friendlyMessage(error),
      action: Wrap(
        alignment: WrapAlignment.center,
        spacing: m.s2,
        runSpacing: m.s2,
        children: [
          if (onRetry != null)
            AppButton(
              label: UiStrings.retry,
              icon: Icons.refresh,
              onPressed: onRetry,
            ),
          // Technical detail for support, never on screen.
          AppButton.subtle(
            label: UiStrings.copyErrorDetails,
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: '${error.runtimeType}: $error'),
              );
              if (context.mounted) {
                showFeedback(context, UiStrings.errorDetailsCopied);
              }
            },
          ),
        ],
      ),
    );
  }
}

/// Shows nothing for a moment, then [child] — so a load that finishes fast
/// never flashes a skeleton.
class DelayedReveal extends StatefulWidget {
  const DelayedReveal({super.key, required this.child});

  final Widget child;

  @override
  State<DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<DelayedReveal> {
  Timer? _timer;
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer ??= Timer(context.motion.medium, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? widget.child : const SizedBox.shrink();
}

/// One placeholder bar, for skeletons shaped like a specific layout.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({super.key, this.widthFactor = 1, required this.height});

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.palette.sunken,
            borderRadius: context.metrics.controlRadius,
          ),
        ),
      ),
    );
  }
}

/// Placeholder rows shaped like the real ones, shown while a list loads, so
/// the frame does not jump when data arrives. Static: no shimmer.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({super.key, this.count = 4, this.withLeading = true});

  final int count;
  final bool withLeading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.sunken,
            borderRadius: m.controlRadius,
          ),
        ),
      ),
    );
    return Semantics(
      label: UiStrings.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const PanelDivider(),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: m.rowMinHeight + m.s2),
                child: Padding(
                  padding: EdgeInsetsDirectional.symmetric(
                    horizontal: m.s4,
                    vertical: m.s3,
                  ),
                  child: Row(
                    children: [
                      if (withLeading) ...[
                        SizedBox.square(
                          dimension: m.avatar,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: p.sunken,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        SizedBox(width: m.s3),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            bar(i.isEven ? 0.55 : 0.4, m.s3),
                            SizedBox(height: m.s2),
                            bar(i.isEven ? 0.3 : 0.45, m.s2 + m.s1 / 2),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Maps an [AsyncValue] list onto the framed list states: skeleton while
/// loading, an error with retry, the empty state, the no-results state when
/// a [query] filtered everything out, or the rows.
class AsyncSliverPanel<T> extends StatelessWidget {
  const AsyncSliverPanel({
    super.key,
    required this.value,
    required this.itemBuilder,
    required this.empty,
    this.filter,
    this.query = '',
    this.onRetry,
    this.onClearQuery,
    this.skeletonLeading = true,
  });

  final AsyncValue<List<T>> value;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Shown when the list itself is empty (first use).
  final Widget empty;

  /// Narrows the loaded items for the current [query].
  final List<T> Function(List<T> items)? filter;
  final String query;
  final VoidCallback? onRetry;

  /// Offered in the no-results state: one tap back to the full list.
  final VoidCallback? onClearQuery;
  final bool skeletonLeading;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnRefresh: true,
      data: (items) => _data(context, items),
      error: (error, _) => SliverPanelBox(
        child: ErrorMessage(error: error, onRetry: onRetry),
      ),
      loading: () => SliverPanelBox(
        child: DelayedReveal(child: SkeletonRows(withLeading: skeletonLeading)),
      ),
    );
  }

  Widget _data(BuildContext context, List<T> items) {
    if (items.isEmpty) return SliverPanelBox(child: empty);
    final shown = filter == null ? items : filter!(items);
    if (shown.isEmpty) {
      return SliverPanelBox(
        child: StateMessage(
          icon: Icons.search_off,
          title: UiStrings.noResultsFor(query.trim()),
          body: UiStrings.noResultsBody,
          action: onClearQuery == null
              ? null
              : AppButton.secondary(
                  label: UiStrings.clearSearch,
                  onPressed: onClearQuery,
                ),
        ),
      );
    }
    return SliverPanel(
      itemCount: shown.length,
      itemBuilder: (context, i) => itemBuilder(context, shown[i]),
    );
  }
}
