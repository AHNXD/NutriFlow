import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/sheets.dart';

/// A voluntary password change from Settings: the current password (the
/// server asks for it, so a stolen session alone cannot take the account
/// over), the new one and its confirmation. On success the device signs
/// in again with the new password (the server ends every session) and a
/// snackbar says it worked.
Future<void> showChangePasswordSheet(BuildContext context) =>
    showInkSheet<void>(context, builder: (_) => const _ChangePasswordSheet());

class _ChangePasswordSheet extends ConsumerStatefulWidget {
  const _ChangePasswordSheet();

  @override
  ConsumerState<_ChangePasswordSheet> createState() =>
      _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<_ChangePasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  bool _hidden = true;
  bool _busy = false;
  AuthFailureCode? _failure;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  /// For the button and the keyboard's done key: [_change] says its own
  /// failures in the sheet.
  void _submit() => unawaited(_change());

  Future<void> _change() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    // The sheet can be swiped away (or the session end) while the change
    // runs; what follows must not depend on it.
    final nav = Navigator.of(context);
    final route = ModalRoute.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final session = ref.read(sessionProvider.notifier);
    try {
      await session.changePassword(
        _password.text,
        currentPassword: _current.text,
      );
    } on AuthFailure catch (f) {
      // The account itself changed: look again, which signs out with the
      // reason when the server confirms it (recheck never throws). An
      // ended session has signed out already.
      if (f.code == AuthFailureCode.accountDisabled ||
          f.code == AuthFailureCode.noAccount) {
        await session.recheck();
      }
      _fail(f.code, messenger, l10n);
      return;
    } on Exception catch (e) {
      debugLog('password change failed: ${e.runtimeType}');
      _fail(AuthFailureCode.unknown, messenger, l10n);
      return;
    }
    TextInput.finishAutofillContext();
    if (mounted) setState(() => _busy = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.settingsPasswordChanged)));
    // Swiped away meanwhile: popping now would close the page beneath.
    if (route != null && route.isCurrent) nav.pop();
  }

  /// Says [code] in the sheet or, once it was swiped away meanwhile, in a
  /// snackbar: the user must not take the closed sheet for a change.
  void _fail(
    AuthFailureCode code,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
  ) {
    if (mounted) {
      setState(() {
        _busy = false;
        _failure = code;
      });
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_failureText(l10n, code))));
  }

  String _failureText(AppLocalizations l10n, AuthFailureCode code) =>
      switch (code) {
        // The shared wording speaks of the temporary password.
        AuthFailureCode.passwordUnchanged => l10n.settingsPasswordSameAsCurrent,
        _ => authFailureText(l10n, code),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: InkSheetScaffold(
        title: l10n.settingsChangePassword,
        subtitle: l10n.settingsChangePasswordLead,
        primary: ListenableBuilder(
          listenable: Listenable.merge([_current, _password, _confirm]),
          builder: (context, _) => InkButton(
            label: l10n.settingsChangePassword,
            expand: true,
            busy: _busy,
            onPressed:
                _current.text.isNotEmpty &&
                    _password.text.isNotEmpty &&
                    _confirm.text.isNotEmpty
                ? _submit
                : null,
          ),
        ),
        children: [
          AutofillGroup(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_failure case final failure?) ...[
                    AuthNotice(_failureText(l10n, failure)),
                    const SizedBox(height: InkSpace.s4),
                  ],
                  InkField(
                    label: l10n.currentPasswordLabel,
                    controller: _current,
                    required: true,
                    obscureText: _hidden,
                    autofocus:
                        true, // focus-ok: a sheet the user opened to type this
                    keyboardType: TextInputType.visiblePassword,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.none,
                    textDirection: TextDirection.ltr,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _passwordFocus.requestFocus(),
                    trailing: RevealButton(
                      hidden: _hidden,
                      onToggle: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                  const SizedBox(height: InkSpace.s4),
                  InkField(
                    label: l10n.newPasswordLabel,
                    controller: _password,
                    focusNode: _passwordFocus,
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
                      null when v == _current.text =>
                        l10n.settingsPasswordSameAsCurrent,
                      null => null,
                    },
                    onSubmitted: (_) => _confirmFocus.requestFocus(),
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
                    onSubmitted: (_) => _submit(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
