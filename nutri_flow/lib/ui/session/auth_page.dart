import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_service.dart';
import '../components/buttons.dart';
import '../components/ink_icon.dart';
import '../components/page.dart';
import '../icons/ink_icons.dart';
import '../theme/ink_tokens.dart';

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

/// A message about the form as a whole (wrong password, offline…), in
/// the form where it happened, announced when it appears.
class AuthNotice extends StatelessWidget {
  const AuthNotice(this.text, {super.key, this.danger = true});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final fg = danger ? c.dangerText : c.ink;
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: danger ? c.danger.withValues(alpha: 0.10) : c.sunken,
          borderRadius: InkSpace.innerRadius,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkIcon(danger ? InkIcons.error : InkIcons.info, color: fg),
              const SizedBox(width: InkSpace.s2),
              Expanded(
                child: Text(text, style: t.body.copyWith(color: fg)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Show / hide a password field's text.
class RevealButton extends StatelessWidget {
  const RevealButton({super.key, required this.hidden, required this.onToggle});

  final bool hidden;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkIconButton(
      icon: hidden ? InkIcons.eye : InkIcons.eyeOff,
      tooltip: hidden ? l10n.showPassword : l10n.hidePassword,
      onPressed: onToggle,
    );
  }
}

String authFailureText(AppLocalizations l10n, AuthFailureCode code) =>
    switch (code) {
      AuthFailureCode.invalidCredentials => l10n.authInvalidCredentials,
      AuthFailureCode.rateLimited => l10n.authRateLimited,
      AuthFailureCode.network => l10n.authNetwork,
      AuthFailureCode.sessionExpired => l10n.authSessionExpired,
      AuthFailureCode.accountDisabled => l10n.authAccountDisabled,
      AuthFailureCode.noAccount => l10n.authNoAccount,
      AuthFailureCode.weakPassword => l10n.authWeakPassword,
      AuthFailureCode.passwordUnchanged => l10n.authPasswordUnchanged,
      AuthFailureCode.serviceNotConfigured => l10n.authServiceNotConfigured,
      AuthFailureCode.unknown => l10n.authUnknown,
    };

String signOutReasonText(AppLocalizations l10n, SignOutReason reason) =>
    switch (reason) {
      SignOutReason.accountDisabled => l10n.authAccountDisabled,
      SignOutReason.noAccount => l10n.authNoAccount,
      SignOutReason.sessionExpired => l10n.authSessionExpired,
    };
