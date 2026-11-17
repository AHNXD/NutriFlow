import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/auth/auth_page.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';

/// First sign-in with the temporary password an admin gave: nothing else
/// opens until the user picks their own.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _confirmFocus = FocusNode();
  bool _hidden = true;
  bool _busy = false;
  AuthFailureCode? _failure;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  /// For buttons and the keyboard's done key.
  void _onSubmit() => unawaited(_submit());

  /// Never throws: every failure ends up in the notice above the form.
  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await ref.read(sessionProvider.notifier).changePassword(_password.text);
      TextInput.finishAutofillContext();
    } on AuthFailure catch (f) {
      if (!mounted) return;
      setState(() => _failure = f.code);
      // The session itself changed: look again, which signs out with the
      // reason when the server confirms it. (recheck never throws.)
      if (f.code == AuthFailureCode.sessionExpired ||
          f.code == AuthFailureCode.accountDisabled ||
          f.code == AuthFailureCode.noAccount) {
        await ref.read(sessionProvider.notifier).recheck();
      }
    } on Exception catch (e) {
      debugLog('password change failed: ${e.runtimeType}');
      if (mounted) setState(() => _failure = AuthFailureCode.unknown);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthPage(
      title: l10n.changePasswordTitle,
      lead: l10n.changePasswordLead,
      form: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_failure != null) ...[
                AuthNotice(authFailureText(l10n, _failure!)),
                const SizedBox(height: InkSpace.s4),
              ],
              InkField(
                label: l10n.newPasswordLabel,
                controller: _password,
                autofocus: true,
                obscureText: _hidden,
                helper: l10n.passwordRules,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.none,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => switch (passwordProblem(v)) {
                  PasswordProblem.tooShort => l10n.passwordTooShort,
                  PasswordProblem.tooLong => l10n.passwordTooLong,
                  PasswordProblem.tooSimple => l10n.passwordTooSimple,
                  null => null,
                },
                onSubmitted: (_) => _confirmFocus.requestFocus(),
                trailing: RevealButton(
                  hidden: _hidden,
                  onToggle: () => setState(() => _hidden = !_hidden),
                ),
              ),
              const SizedBox(height: InkSpace.s4),
              InkField(
                label: l10n.confirmPasswordLabel,
                controller: _confirm,
                focusNode: _confirmFocus,
                obscureText: _hidden,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.none,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) =>
                    v != _password.text ? l10n.passwordMismatch : null,
                onSubmitted: (_) => _onSubmit(),
              ),
            ],
          ),
        ),
      ),
      secondary: InkButton.ghost(
        label: l10n.signOutAction,
        onPressed: _busy
            ? null
            // Never throws (AuthService.signOut).
            : () => unawaited(ref.read(sessionProvider.notifier).signOut()),
      ),
      action: ListenableBuilder(
        listenable: Listenable.merge([_password, _confirm]),
        builder: (context, _) => InkButton(
          label: l10n.changePasswordAction,
          expand: true,
          busy: _busy,
          onPressed: _password.text.isNotEmpty && _confirm.text.isNotEmpty
              ? _onSubmit
              : null,
        ),
      ),
    );
  }
}
