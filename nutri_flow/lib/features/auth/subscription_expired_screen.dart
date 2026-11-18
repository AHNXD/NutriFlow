import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/auth/auth_page.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/surfaces.dart';
import 'package:url_launcher/url_launcher.dart';

/// A dietitian whose subscription has run out. Their data is kept; this
/// says so, and how to reach the admin to renew.
class SubscriptionExpiredScreen extends ConsumerStatefulWidget {
  const SubscriptionExpiredScreen({super.key});

  @override
  ConsumerState<SubscriptionExpiredScreen> createState() =>
      _SubscriptionExpiredScreenState();
}

class _SubscriptionExpiredScreenState
    extends ConsumerState<SubscriptionExpiredScreen> {
  bool _checking = false;

  void _onCheckAgain() => unawaited(_checkAgain());

  /// Never throws: recheck puts any failure in the session, and the gate
  /// shows it.
  Future<void> _checkAgain() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      await ref.read(sessionProvider.notifier).recheck();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(subscriptionStatusProvider);
    final contact = status?.adminContact;
    final ended = status?.endsAt;
    return AuthPage(
      title: l10n.subscriptionExpiredTitle,
      lead: ended == null
          ? l10n.subscriptionExpiredLeadNever
          : l10n.subscriptionExpiredLead(l10n.dayMonthYear(ended)),
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthNotice(l10n.subscriptionDataKept, danger: false),
          const SizedBox(height: InkSpace.s6),
          if (contact != null) _ContactCard(contact: contact),
        ],
      ),
      secondary: InkButton.ghost(
        label: l10n.signOutAction,
        // Never throws (AuthService.signOut).
        onPressed: () =>
            unawaited(ref.read(sessionProvider.notifier).signOut()),
      ),
      action: InkButton(
        label: l10n.subscriptionCheckAgain,
        icon: InkIcons.retry,
        expand: true,
        busy: _checking,
        onPressed: _onCheckAgain,
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.contact});

  final AdminContact contact;

  /// Opens the phone or mail app; says so when the device has none (a
  /// desktop without a dialer, a phone without a mail account).
  Future<void> _open(BuildContext context, Uri uri, String failure) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } on Exception catch (e) {
      debugLog('contact link failed: ${e.runtimeType}');
    }
    if (opened) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failure)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final phone = contact.phone ?? '';
    final email = contact.email ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkSectionHeader(l10n.subscriptionContactAdmin, top: 0),
        InkGroup(
          children: [
            InkRow(
              leading: const InkIcon(InkIcons.shield),
              title: contact.name,
            ),
            if (phone.isNotEmpty)
              InkRow(
                leading: const InkIcon(InkIcons.drink),
                title: Format.ltr(phone),
                subtitle: l10n.contactCall,
                trailing: InkIcon(InkIcons.chevronLeft, color: c.inkMuted),
                onTap: () => unawaited(
                  _open(
                    context,
                    Uri(scheme: 'tel', path: phone.replaceAll(' ', '')),
                    'تعذّر فتح تطبيق الهاتف. الرقم: ${Format.ltr(phone)}',
                  ),
                ),
              ),
            if (email.isNotEmpty)
              InkRow(
                leading: const InkIcon(InkIcons.file),
                title: Format.ltr(email),
                subtitle: l10n.contactEmail,
                trailing: InkIcon(InkIcons.chevronLeft, color: c.inkMuted),
                onTap: () => unawaited(
                  _open(
                    context,
                    Uri(scheme: 'mailto', path: email),
                    'تعذّر فتح تطبيق البريد. العنوان: ${Format.ltr(email)}',
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The last seven days: a banner over the app until renewed. Persistent
/// (not a snackbar): it matters until someone acts on it.
class SubscriptionBanner extends ConsumerWidget {
  const SubscriptionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(subscriptionStatusProvider);
    if (status == null || !status.endingSoon) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final contact = status.adminContact?.name;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: c.accent,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: InkSpace.gutter,
              vertical: InkSpace.s2,
            ),
            child: Row(
              children: [
                InkIcon(InkIcons.hourglass, color: c.onAccent),
                const SizedBox(width: InkSpace.s2),
                Expanded(
                  child: Text(
                    [
                      l10n.subscriptionEndsIn(status.daysLeft),
                      if (contact != null) l10n.subscriptionRenewWith(contact),
                    ].join(' '),
                    style: t.captionStrong.copyWith(color: c.onAccent),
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
