import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/app_settings.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/preference_controls.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Settings / Configuration. What the whole app shares, kept on
/// the server: the support contact every exported PDF prints in its
/// footer. Then this device's language and appearance, which the admin
/// has nowhere else to change.
class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final settings = ref.watch(appSettingsProvider);
    return InkRootPage(
      title: l10n.adminTabSettings,
      slivers: [
        SliverInkWidth(
          sliver: SliverList.list(
            children: [
              InkSectionHeader(l10n.adminSettingsSupportSection, top: 0),
              Text(
                l10n.adminSettingsSupportLead,
                style: t.caption.copyWith(color: c.inkMuted),
              ),
              const SizedBox(height: InkSpace.s4),
              // A save keeps the form on screen (the provider holds the
              // stored row); only the first load shows the skeleton.
              switch (settings) {
                AsyncError(:final error) when !settings.hasValue =>
                  InkErrorInline(
                    title: l10n.adminSettingsLoadFailed,
                    error: error,
                    onRetry: () => ref.invalidate(appSettingsProvider),
                  ),
                AsyncValue(valueOrNull: final value?) => _SupportForm(
                  initial: value,
                ),
                _ => const DelayedReveal(child: _SupportFormSkeleton()),
              },
              InkSectionHeader(l10n.appearanceTitle),
              const AppearanceControl(),
              InkSectionHeader(l10n.languageTitle),
              const LanguageControl(),
              const SizedBox(height: InkSpace.navClearance),
            ],
          ),
        ),
      ],
    );
  }
}

/// The support phone, email and website, and Save. Each value is
/// optional; the rules are the database's (see [AppSettings]).
class _SupportForm extends ConsumerStatefulWidget {
  const _SupportForm({required this.initial});

  final AppSettings initial;

  @override
  ConsumerState<_SupportForm> createState() => _SupportFormState();
}

class _SupportFormState extends ConsumerState<_SupportForm> {
  final _form = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.initial.supportPhone);
  late final _email = TextEditingController(text: widget.initial.supportEmail);
  late final _website = TextEditingController(
    text: widget.initial.supportWebsite,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _website.dispose();
    super.dispose();
  }

  /// For the save button and the last field: [_save] says its own
  /// outcome, never dropped.
  void _submit() => unawaited(_save());

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(appSettingsProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    final AppSettings saved;
    try {
      saved = await notifier.save(
        AppSettings.fromForm(
          phone: _phone.text,
          email: _email.text,
          website: _website.text,
        ),
      );
    } on Exception catch (e, s) {
      debugLog('admin: save app settings failed: $e\n$s');
      final text = adminFailureText(e, l10n);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = text;
        });
      } else {
        // Gone meanwhile (signed out): the failure is still said.
        showAdminMessage(messenger, text);
      }
      return;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        // What the server stored: trimmed, Latin digits, blank cleared.
        _phone.text = saved.supportPhone ?? '';
        _email.text = saved.supportEmail ?? '';
        _website.text = saved.supportWebsite ?? '';
      });
    }
    showAdminMessage(messenger, l10n.adminSettingsSaved);
  }

  String? _phoneError(String value, AppLocalizations l10n) =>
      AppSettings.phoneIsValid(AppSettings.normalPhone(value))
      ? null
      : l10n.adminSettingsPhoneInvalid;

  String? _emailError(String value, AppLocalizations l10n) {
    final email = value.trim();
    if (email.isEmpty) return null;
    if (email.length > AppSettings.maxLength) {
      return l10n.adminSettingsTooLong(AppSettings.maxLength);
    }
    return AppSettings.emailIsValid(email)
        ? null
        : l10n.adminSettingsEmailInvalid;
  }

  String? _websiteError(String value, AppLocalizations l10n) {
    final website = AppSettings.normalWebsite(value);
    if (website == null) return null;
    if (website.length > AppSettings.maxLength) {
      return l10n.adminSettingsTooLong(AppSettings.maxLength);
    }
    return AppSettings.websiteIsValid(website)
        ? null
        : l10n.adminSettingsWebsiteInvalid;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkField(
            label: l10n.adminSettingsPhoneLabel,
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.none,
            textDirection: TextDirection.ltr,
            validator: (v) => _phoneError(v, l10n),
          ),
          const SizedBox(height: InkSpace.s4),
          InkField(
            label: l10n.adminSettingsEmailLabel,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.none,
            textDirection: TextDirection.ltr,
            validator: (v) => _emailError(v, l10n),
          ),
          const SizedBox(height: InkSpace.s4),
          InkField(
            label: l10n.adminSettingsWebsiteLabel,
            controller: _website,
            helper: l10n.adminSettingsWebsiteHelper,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.none,
            textDirection: TextDirection.ltr,
            validator: (v) => _websiteError(v, l10n),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: InkSpace.s5),
          if (_error case final error?) ...[
            AuthNotice(error),
            const SizedBox(height: InkSpace.s4),
          ],
          InkButton(
            label: l10n.actionSave,
            expand: true,
            busy: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

/// The form's shape while it loads: three labelled fields and the button.
class _SupportFormSkeleton extends StatelessWidget {
  const _SupportFormSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 3; i++) ...const [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Skeleton(width: 140, height: 14),
          ),
          SizedBox(height: InkSpace.s2),
          Skeleton(height: 52),
          SizedBox(height: InkSpace.s4),
        ],
        const SizedBox(height: InkSpace.s1),
        const Skeleton(height: 52),
      ],
    );
  }
}
