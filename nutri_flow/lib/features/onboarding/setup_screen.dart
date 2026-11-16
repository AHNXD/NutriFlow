import 'package:flutter/material.dart';

import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/surfaces.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// Shown instead of the app when the build has no database connection. The
/// reader is usually a dietitian, not the installer: it says plainly what
/// is wrong and who can fix it, with the build details folded away.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: InkWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: InkSpace.s16),
                Text('NutriFlow', style: t.number.copyWith(color: c.inkMuted)),
                const SizedBox(height: InkSpace.s3),
                Semantics(
                  header: true,
                  child: Text('الإعداد لم يكتمل.', style: t.hero),
                ),
                const SizedBox(height: InkSpace.s4),
                Text(
                  'هذه النسخة لم تُربط بقاعدة البيانات بعد.',
                  style: t.section,
                ),
                const SizedBox(height: InkSpace.s2),
                Text(
                  'تواصل مع من ثبّت التطبيق لإكمال الإعداد.',
                  style: t.body.copyWith(color: c.inkMuted),
                ),
                const SizedBox(height: InkSpace.s8),
                InkTile.card(
                  tone: InkTileTone.sunken,
                  padding: EdgeInsetsDirectional.zero,
                  child: Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: Material(
                      type: MaterialType.transparency,
                      child: ExpansionTile(
                        title: Text('تفاصيل للمطوّر', style: t.bodyStrong),
                        childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                          InkSpace.s4,
                          0,
                          InkSpace.s4,
                          InkSpace.s4,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'شغّل التطبيق مع:',
                            style: t.caption.copyWith(color: c.inkMuted),
                          ),
                          const SizedBox(height: InkSpace.s2),
                          SelectableText(
                            '--dart-define=SUPABASE_URL=…\n'
                            '--dart-define=SUPABASE_ANON_KEY=…\n'
                            '--dart-define=PDF_SERVICE_URL=…',
                            textDirection: TextDirection.ltr,
                            style: t.numberSmall,
                          ),
                        ],
                      ),
                    ),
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
