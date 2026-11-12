import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../ui/content_width.dart';
import '../../ui/panel.dart';

/// Shown instead of the app when it was built without the database
/// connection (`--dart-define` values — see README.md "تشغيل المشروع").
///
/// The person who opens it is usually a dietitian, not the installer: the
/// card says plainly what is wrong and who can fix it, and keeps the build
/// instructions folded away under "تفاصيل للمطوّر".
class SetupRequiredScreen extends StatelessWidget {
  const SetupRequiredScreen({super.key});

  static const title = 'إعداد التطبيق غير مكتمل';
  static const body = 'هذه النسخة من التطبيق لم تُربط بقاعدة البيانات بعد.';
  static const nextStep = 'يُرجى التواصل مع من ثبّت التطبيق لإكمال الإعداد.';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.symmetric(vertical: m.s8),
            child: ContentWidth(
              size: ContentSize.form,
              child: DecoratedBox(
                decoration: panelDecoration(context),
                child: Padding(
                  padding: EdgeInsetsDirectional.all(m.s6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.cloud_off_outlined,
                        size: m.iconMedium + m.s2,
                        color: p.inkMuted,
                      ),
                      SizedBox(height: m.s4),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: context.text.titleLarge,
                        ),
                      ),
                      SizedBox(height: m.s2),
                      Text(
                        body,
                        textAlign: TextAlign.center,
                        style: context.text.bodyLarge,
                      ),
                      SizedBox(height: m.s1),
                      Text(
                        nextStep,
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium?.copyWith(
                          color: p.inkMuted,
                        ),
                      ),
                      SizedBox(height: m.s6),
                      const Divider(height: 1),
                      SizedBox(height: m.s2),
                      const _DeveloperDetails(),
                    ],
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

/// Collapsed-by-default section with what the installer has to do.
class _DeveloperDetails extends StatefulWidget {
  const _DeveloperDetails();

  @override
  State<_DeveloperDetails> createState() => _DeveloperDetailsState();
}

class _DeveloperDetailsState extends State<_DeveloperDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final duration = resolveMotion(context, context.motion.medium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DetailsToggle(
          expanded: _expanded,
          duration: duration,
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        AnimatedSize(
          duration: duration,
          curve: context.motion.standard,
          alignment: AlignmentDirectional.topCenter,
          child: _expanded
              ? Padding(
                  padding: EdgeInsetsDirectional.only(top: m.s2),
                  child: const _DeveloperInstructions(),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _DetailsToggle extends StatelessWidget {
  const _DetailsToggle({
    required this.expanded,
    required this.duration,
    required this.onTap,
  });

  final bool expanded;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onTap,
        borderRadius: m.controlRadius,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: m.hitTarget),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: m.s2),
            child: Row(
              children: [
                Icon(
                  Icons.code_outlined,
                  size: m.iconMedium,
                  color: p.inkMuted,
                ),
                SizedBox(width: m.s3),
                Expanded(
                  child: Text(
                    'تفاصيل للمطوّر',
                    style: context.text.titleSmall?.copyWith(color: p.inkMuted),
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: duration,
                  curve: context.motion.standard,
                  child: Icon(
                    Icons.expand_more,
                    size: m.iconMedium,
                    color: p.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What the installer needs: the two missing build values, an example
/// command, and where the full instructions live.
class _DeveloperInstructions extends StatelessWidget {
  const _DeveloperInstructions();

  static const command =
      'flutter run \\\n'
      '  --dart-define=SUPABASE_URL=… \\\n'
      '  --dart-define=SUPABASE_ANON_KEY=…';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final muted = context.text.bodyMedium?.copyWith(color: p.inkMuted);
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: m.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'لم تُمرَّر قيمتا الاتصال بقاعدة البيانات عند بناء هذه النسخة. '
            'تُمرَّران مع أمر التشغيل أو البناء هكذا:',
            style: context.text.bodyMedium,
          ),
          SizedBox(height: m.s3),
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.sunken,
              borderRadius: m.controlRadius,
            ),
            child: Padding(
              padding: EdgeInsetsDirectional.all(m.s3),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: SelectableText(
                  command,
                  style: context.text.bodySmall?.copyWith(
                    fontFeatures: context.numbers.figure.fontFeatures,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: m.s3),
          Text(
            'خطوات التشغيل والبناء كاملة في ملف README.md داخل مجلد '
            'التطبيق.',
            style: muted,
          ),
          SizedBox(height: m.s2),
        ],
      ),
    );
  }
}
