import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/admin/dietitian_sheets.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Dashboard. Where the dietitians stand: running, ending within
/// seven days, ended. Each figure opens the list filtered to it.
class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final overview = ref.watch(adminOverviewProvider);
    final account = ref.watch(currentAccountProvider);
    return InkRootPage(
      title: l10n.adminAreaTitle,
      eyebrow: account?.fullName,
      onRefresh: () => ref.refresh(adminOverviewProvider.future),
      actions: [
        InkIconButton(
          icon: InkIcons.signOut,
          tooltip: l10n.signOutAction,
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
        ),
      ],
      slivers: [
        SliverInkWidth(
          sliver: SliverToBoxAdapter(
            child: switch (overview) {
              AsyncError(:final error) when !overview.hasValue =>
                InkErrorInline(
                  title: l10n.adminOverviewLoadFailed,
                  error: error,
                  onRetry: () => ref.invalidate(adminOverviewProvider),
                ),
              _ when !overview.hasValue => const DelayedReveal(
                child: Skeleton(height: 240),
              ),
              // No account at all: say so, with the way to make one,
              // rather than a page of zeros.
              _ when overview.requireValue.isEmpty => InkEmpty(
                line: l10n.adminDietitiansEmpty,
                actionLabel: l10n.adminDietitiansCreateFirst,
                actionIcon: InkIcons.userPlus,
                onAction: () => unawaited(showNewDietitianSheet(context)),
              ),
              _ => _Figures(o: overview.requireValue),
            },
          ),
        ),
        const SliverToBoxAdapter(
          child: SizedBox(height: InkSpace.navClearance),
        ),
      ],
    );
  }
}

class _Figures extends ConsumerWidget {
  const _Figures({required this.o});

  final AdminOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tiles = [
      (o.active, l10n.adminFigureActive, InkTileTone.brand, Standing.active),
      (
        o.expiring,
        l10n.adminFigureExpiring,
        InkTileTone.selected,
        Standing.expiring,
      ),
      (
        o.expired,
        l10n.adminStandingExpired,
        InkTileTone.sunken,
        Standing.expired,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 560 && !largeText(context) ? 3 : 1;
        final w = (box.maxWidth - InkSpace.s3 * (cols - 1)) / cols;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: InkSpace.s3,
              runSpacing: InkSpace.s3,
              children: [
                for (final (n, label, tone, standing) in tiles)
                  SizedBox(
                    width: w,
                    child: _Figure(
                      value: n,
                      label: label,
                      tone: tone,
                      onTap: () => showDietitians(context, ref, standing),
                    ),
                  ),
              ],
            ),
            InkSectionHeader(l10n.adminOtherAccounts),
            InkGroup(
              children: [
                InkRow(
                  title: l10n.adminNoSubscriptionYet,
                  trailing: Text('${o.never}', style: context.type.number),
                  onTap: () => showDietitians(context, ref, Standing.none),
                ),
                InkRow(
                  title: l10n.adminDisabledAccounts,
                  trailing: Text('${o.disabled}', style: context.type.number),
                  onTap: () => showDietitians(context, ref, Standing.disabled),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.value,
    required this.label,
    required this.tone,
    required this.onTap,
  });

  final int value;
  final String label;
  final InkTileTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final onBrand = tone == InkTileTone.brand;
    final fg = switch (tone) {
      InkTileTone.brand => c.onBrand,
      InkTileTone.selected => c.onSelected,
      _ => c.ink,
    };
    return InkTile(
      tone: tone,
      onTap: onTap,
      semanticLabel: AppLocalizations.of(
        context,
      ).adminFigureSemantics(label, value),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value', style: t.hero.copyWith(color: fg)),
            Text(
              label,
              style: t.bodyStrong.copyWith(
                color: onBrand ? c.onBrandMuted : fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
