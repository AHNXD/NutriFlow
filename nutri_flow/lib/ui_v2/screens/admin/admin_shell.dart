import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../../providers/session_providers.dart';
import '../../components/buttons.dart';
import '../../components/page.dart';
import '../../theme/ink_tokens.dart';

/// The admin area. Admins manage accounts, packages, subscriptions and
/// the shared food bank; they never see patients or plans.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = ref.watch(currentAccountProvider);
    final t = context.type;
    final c = context.ink;
    return Scaffold(
      body: SafeArea(
        child: InkWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: InkSpace.s8),
              Semantics(
                header: true,
                child: Text(l10n.adminAreaTitle, style: t.title),
              ),
              if (account != null)
                Text(
                  account.fullName,
                  style: t.body.copyWith(color: c.inkMuted),
                ),
              const Spacer(),
              InkButton.secondary(
                label: l10n.signOutAction,
                onPressed: () => ref.read(sessionProvider.notifier).signOut(),
              ),
              const SizedBox(height: InkSpace.s6),
            ],
          ),
        ),
      ),
    );
  }
}
