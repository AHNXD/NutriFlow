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

/// Email + password. There is no sign-up: accounts are created by an
/// admin.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.reason});

  /// Why the app signed the user out, if it did.
  final SignOutReason? reason;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _hidden = true;
  bool _busy = false;
  AuthFailureCode? _failure;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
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
      await ref
          .read(sessionProvider.notifier)
          .signIn(_email.text.trim(), _password.text);
      TextInput.finishAutofillContext();
    } on AuthFailure catch (f) {
      if (mounted) setState(() => _failure = f.code);
    } on Exception catch (e) {
      debugLog('sign-in failed: ${e.runtimeType}');
      if (mounted) setState(() => _failure = AuthFailureCode.unknown);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final notice = _failure != null
        ? authFailureText(l10n, _failure!)
        : widget.reason != null
        ? signOutReasonText(l10n, widget.reason!)
        : null;
    return AuthPage(
      title: l10n.signInTitle,
      lead: l10n.signInLead,
      form: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (notice != null) ...[
                AuthNotice(notice),
                const SizedBox(height: InkSpace.s4),
              ],
              InkField(
                label: l10n.emailLabel,
                controller: _email,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.none,
                textDirection: TextDirection.ltr,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                validator: (v) => _emailProblem(v, l10n),
                onSubmitted: (_) => _passwordFocus.requestFocus(),
              ),
              const SizedBox(height: InkSpace.s4),
              InkField(
                label: l10n.passwordLabel,
                controller: _password,
                focusNode: _passwordFocus,
                obscureText: _hidden,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.none,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.password],
                validator: (v) => v.isEmpty ? l10n.fieldRequired : null,
                onSubmitted: (_) => _onSubmit(),
                trailing: RevealButton(
                  hidden: _hidden,
                  onToggle: () => setState(() => _hidden = !_hidden),
                ),
              ),
            ],
          ),
        ),
      ),
      action: ListenableBuilder(
        listenable: Listenable.merge([_email, _password]),
        builder: (context, _) => InkButton(
          label: l10n.signInAction,
          expand: true,
          busy: _busy,
          onPressed: _email.text.trim().isNotEmpty && _password.text.isNotEmpty
              ? _onSubmit
              : null,
        ),
      ),
    );
  }
}

String? _emailProblem(String v, AppLocalizations l10n) {
  final s = v.trim();
  if (s.isEmpty) return l10n.fieldRequired;
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
    return l10n.emailInvalid;
  }
  return null;
}
