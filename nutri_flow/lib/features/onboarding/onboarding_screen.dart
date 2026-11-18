import 'package:flutter/material.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/profile_form.dart';

/// Pattern: Form, centred. First run, when the clinic has no name: the name
/// is what every PDF is signed with, so it is asked for once, up front.
/// "Later" goes straight to the app.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<ProfileFormState>();
  bool _busy = false;

  Future<void> _continue() async {
    final form = _form.currentState;
    if (form == null || !form.hasName) {
      widget.onDone();
      return;
    }
    setState(() => _busy = true);
    final ok = await form.save();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: InkWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: InkSpace.s12),
                      Text(
                        'NutriFlow',
                        style: t.number.copyWith(color: c.inkMuted),
                      ),
                      const SizedBox(height: InkSpace.s3),
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.onboardingTitle,
                          style: t.hero.copyWith(color: c.ink),
                        ),
                      ),
                      const SizedBox(height: InkSpace.s3),
                      Text(
                        l10n.onboardingLead,
                        style: t.body.copyWith(color: c.inkMuted),
                      ),
                      const SizedBox(height: InkSpace.s8),
                      ProfileForm(
                        key: _form,
                        autofocus: true,
                        onChanged: () => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            InkWidth(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: InkSpace.s3,
                ),
                child: Row(
                  children: [
                    InkButton.ghost(
                      label: l10n.onboardingLater,
                      onPressed: widget.onDone,
                    ),
                    const SizedBox(width: InkSpace.s3),
                    Expanded(
                      child: InkButton(
                        label: l10n.onboardingContinue,
                        expand: true,
                        busy: _busy,
                        onPressed: (_form.currentState?.hasName ?? false)
                            ? _continue
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
