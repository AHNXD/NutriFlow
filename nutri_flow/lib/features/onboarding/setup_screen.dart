import 'package:flutter/material.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/brand.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Shown instead of the app when the build has no database connection. The
/// reader is usually a dietitian, not the installer: it says plainly what
/// is wrong and who can fix it, with the build details folded away.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: InkWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: InkSpace.s16),
                const BrandLockup(),
                const SizedBox(height: InkSpace.s6),
                Semantics(
                  header: true,
                  child: Text(l10n.onboardingSetupTitle, style: t.hero),
                ),
                const SizedBox(height: InkSpace.s4),
                Text(l10n.onboardingSetupNoDatabase, style: t.section),
                const SizedBox(height: InkSpace.s2),
                Text(
                  l10n.onboardingSetupContact,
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
                        title: Text(
                          l10n.onboardingSetupDetails,
                          style: t.bodyStrong,
                        ),
                        childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                          InkSpace.s4,
                          0,
                          InkSpace.s4,
                          InkSpace.s4,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.onboardingSetupRunWith,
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
