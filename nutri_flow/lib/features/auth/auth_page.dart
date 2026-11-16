import 'package:flutter/material.dart';

import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// Pattern: Form, centred. The frame of the sign-in and password screens:
/// a heading and lead, the form, and the one commit action at the bottom.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.lead,
    required this.form,
    required this.action,
    this.secondary,
  });

  final String title;
  final String lead;
  final Widget form;
  final Widget action;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: InkWidth(
                  max: InkSpace.maxForm,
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
                          title,
                          style: t.hero.copyWith(color: c.ink),
                        ),
                      ),
                      const SizedBox(height: InkSpace.s3),
                      Text(lead, style: t.body.copyWith(color: c.inkMuted)),
                      const SizedBox(height: InkSpace.s8),
                      form,
                    ],
                  ),
                ),
              ),
            ),
            InkWidth(
              max: InkSpace.maxForm,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: InkSpace.s3,
                ),
                child: Row(
                  children: [
                    if (secondary != null) ...[
                      secondary!,
                      const SizedBox(width: InkSpace.s3),
                    ],
                    Expanded(child: action),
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
