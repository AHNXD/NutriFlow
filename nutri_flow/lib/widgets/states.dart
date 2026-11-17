import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/haptics.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';

/// Empty state: one line and one action. No illustration.
class InkEmpty extends StatelessWidget {
  const InkEmpty({
    required this.line,
    super.key,
    this.actionLabel,
    this.onAction,
    this.actionIcon = InkIcons.plus,
  });

  final String line;
  final String? actionLabel;
  final VoidCallback? onAction;
  final InkIcons actionIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: InkSpace.s8,
        horizontal: InkSpace.s2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(line, style: context.type.section),
          if (actionLabel != null) ...[
            const SizedBox(height: InkSpace.s4),
            InkButton(
              label: actionLabel!,
              icon: actionIcon,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Inline error: what failed, in words, and retry. Sits where the content
/// would have been.
class InkErrorInline extends StatelessWidget {
  const InkErrorInline({
    required this.title,
    required this.error,
    required this.onRetry,
    super.key,
  });

  final String title;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: InkSpace.cardRadius,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: InkIcon(InkIcons.offline, color: c.dangerText),
              ),
              const SizedBox(width: InkSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.bodyStrong),
                    Text(
                      describeError(error),
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                    const SizedBox(height: InkSpace.s3),
                    InkButton.secondary(
                      label: 'إعادة المحاولة',
                      icon: InkIcons.retry,
                      compact: true,
                      onPressed: onRetry,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sentence a dietitian can act on, never a stack trace.
String describeError(Object error) {
  if (error is PdfServiceNotConfiguredException) {
    return 'هذه النسخة غير متصلة بخدمة إنشاء الملفات.';
  }
  switch (gateCodeOf(error)) {
    case 'subscription_expired':
      return 'انتهى الاشتراك. بياناتك محفوظة؛ جدّده مع المسؤول.';
    case 'account_disabled':
      return 'هذا الحساب موقوف. تواصل مع المسؤول.';
    case 'password_change_required':
      return 'غيّر كلمة المرور المؤقتة أولًا.';
    case 'no_account':
      return 'هذا المستخدم ليس له حساب في التطبيق.';
  }
  final s = error.toString().toLowerCase();
  if (s.contains('socket') ||
      s.contains('network') ||
      s.contains('clientexception') ||
      s.contains('failed host lookup') ||
      s.contains('offline')) {
    return 'لا اتصال بالإنترنت. تحقق من الشبكة ثم أعد المحاولة.';
  }
  if (s.contains('timeout')) return 'استغرق الخادم وقتًا طويلًا في الرد.';
  return 'حدث خطأ في الخادم. البيانات المحفوظة لم تتأثر.';
}

/// A placeholder block in the real layout's shape. Pulses gently; holds
/// still under reduced motion.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius = InkSpace.innerRadius,
    this.onBrand = false,
  });

  final double? width;
  final double height;
  final BorderRadius radius;
  final bool onBrand;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const InkMotion().count * 2,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ambient animation: stops under reduced motion and off-screen (the
    // ticker is muted by TickerMode when the route is not current).
    if (context.reduceMotion) {
      _pulse
        ..stop()
        ..value = 0.5;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final base = widget.onBrand ? c.onBrand.withValues(alpha: 0.14) : c.sunken;
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.55, end: 1).animate(_pulse),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: base, borderRadius: widget.radius),
        ),
      ),
    );
  }
}

/// Runs [action] with feedback: a short message on success (and the
/// commit haptic), a plain-language one on failure. Returns success.
///
/// Only [Exception]s are failures the user is told about. An [Error] is a
/// bug, not an outcome: it propagates rather than being dressed up as a
/// server message.
Future<bool> runInk(
  BuildContext context,
  Future<void> Function() action, {
  required String failure,
  String? success,
  String? undoLabel,
  VoidCallback? onUndo,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await action();
    commitHaptic();
    if (success != null) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(success),
            action: onUndo == null
                ? null
                : SnackBarAction(
                    label: undoLabel ?? 'تراجع',
                    onPressed: onUndo,
                  ),
          ),
        );
    }
    return true;
  } on Exception catch (e) {
    debugLog('runInk: $failure $e');
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$failure ${describeError(e)}')));
    if (context.mounted) {
      recheckOnGateError(ProviderScope.containerOf(context, listen: false), e);
    }
    return false;
  }
}

/// Shows [child] only after a short delay, so a fast load never flashes a
/// skeleton.
class DelayedReveal extends StatefulWidget {
  const DelayedReveal({required this.child, super.key});
  final Widget child;
  @override
  State<DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<DelayedReveal> {
  bool _show = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const InkMotion().quick, () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _show ? widget.child : const SizedBox.shrink();
}
