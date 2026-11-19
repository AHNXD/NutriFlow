import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/haptics.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/profile_form.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Settings / Configuration. The clinic's identity (what every
/// PDF carries), then preferences, then about.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<ProfileFormState>();
  bool _dirty = false;
  bool _busy = false;

  /// Counts edits, so an edit made while a save is in flight (which the
  /// save did not include) keeps the form dirty.
  int _edits = 0;

  Future<void> _save() async {
    final saving = _edits;
    setState(() => _busy = true);
    final ok = await _form.currentState?.save() ?? false;
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok && _edits == saving) _dirty = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                const SliverSafeArea(
                  bottom: false,
                  sliver: SliverToBoxAdapter(child: InkTopBar()),
                ),
                SliverInkWidth(
                  sliver: SliverList.list(
                    children: [
                      Semantics(
                        header: true,
                        child: Text(l10n.settingsTitle, style: t.title),
                      ),
                      InkSectionHeader(
                        l10n.settingsClinicSection,
                        top: InkSpace.s6,
                      ),
                      InkTile(
                        child: ProfileForm(
                          key: _form,
                          onChanged: () => setState(() {
                            _dirty = true;
                            _edits++;
                          }),
                        ),
                      ),
                      InkSectionHeader(l10n.appearanceTitle),
                      const _AppearanceControl(),
                      InkSectionHeader(l10n.languageTitle),
                      const _LanguageControl(),
                      InkSectionHeader(l10n.settingsPreferencesSection),
                      InkGroup(
                        children: [
                          ValueListenableBuilder<bool>(
                            valueListenable: inkHapticsEnabled,
                            builder: (context, on, _) => SwitchListTile(
                              value: on,
                              onChanged: (v) => inkHapticsEnabled.value = v,
                              title: Text(
                                l10n.settingsHaptics,
                                style: t.bodyStrong,
                              ),
                              subtitle: Text(
                                l10n.settingsHapticsHint,
                                style: t.caption.copyWith(color: c.inkMuted),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const _SubscriptionCard(),
                      InkSectionHeader(l10n.accountSection),
                      _AccountGroup(dirty: _dirty, busy: _busy),
                      InkSectionHeader(l10n.settingsAboutSection),
                      InkGroup(
                        children: [
                          InkRow(
                            leading: const InkIcon(InkIcons.info),
                            title: l10n.settingsLicenses,
                            subtitle: l10n.settingsLicensesHint,
                            onTap: () => showLicensePage(
                              context: context,
                              applicationName: 'NutriFlow',
                            ),
                            trailing: InkIcon(
                              InkIcons.chevronRight,
                              color: c.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: InkSpace.s8),
                    ],
                  ),
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.canvas,
              border: Border(top: BorderSide(color: c.hairline)),
            ),
            child: SafeArea(
              top: false,
              child: InkWidth(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: InkSpace.s3,
                  ),
                  child: InkButton(
                    label: _dirty
                        ? l10n.settingsSaveChanges
                        : l10n.settingsNoChanges,
                    expand: true,
                    busy: _busy,
                    onPressed: _dirty ? () => unawaited(_save()) : null,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Arabic / English. The choice is saved on the device; the whole app
/// switches at once, and right-to-left follows the language.
class _LanguageControl extends ConsumerWidget {
  const _LanguageControl();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final language = ref.watch(appearanceProvider.select((a) => a.language));
    return InkTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkSegmented<AppLanguage>(
            semanticLabel: l10n.languageTitle,
            segments: [
              (AppLanguage.arabic, l10n.languageArabic),
              (AppLanguage.english, l10n.languageEnglish),
            ],
            selected: language,
            onChanged: (v) =>
                ref.read(appearanceProvider.notifier).setLanguage(v),
          ),
          const SizedBox(height: InkSpace.s2),
          Text(l10n.languageHint, style: t.caption.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }
}

/// System / Light / Dark, with a small live preview of the result. The
/// choice is saved on the device and applied before the next launch's
/// first frame.
class _AppearanceControl extends ConsumerWidget {
  const _AppearanceControl();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final look = ref.watch(appearanceProvider);
    final effective = switch (look.mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final modeLabel = switch (look.mode) {
      ThemeMode.system => l10n.appearanceSystem,
      ThemeMode.light => l10n.appearanceLight,
      ThemeMode.dark => l10n.appearanceDark,
    };
    return InkTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkSegmented<ThemeMode>(
            semanticLabel: l10n.appearanceTitle,
            segments: [
              (ThemeMode.system, l10n.appearanceSystem),
              (ThemeMode.light, l10n.appearanceLight),
              (ThemeMode.dark, l10n.appearanceDark),
            ],
            selected: look.mode,
            onChanged: (m) => ref.read(appearanceProvider.notifier).setMode(m),
          ),
          const SizedBox(height: InkSpace.s2),
          Text(
            l10n.appearanceHint,
            style: t.caption.copyWith(color: c.inkMuted),
          ),
          const SizedBox(height: InkSpace.s4),
          Semantics(
            label: l10n.settingsAppearancePreview(modeLabel),
            container: true,
            child: ExcludeSemantics(
              child: AnimatedTheme(
                data: buildInkTheme(effective),
                duration: context.motionFor(context.motion.change),
                curve: context.motion.easeInOut,
                child: const _MiniScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A miniature screen in the theme above it: page, hero tile with its key
/// number, a card, and the primary button.
class _MiniScreen extends StatelessWidget {
  const _MiniScreen();

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    Widget line(double w, Color color) => Container(
      width: w,
      height: 6,
      decoration: BoxDecoration(
        color: color,
        borderRadius: InkSpace.pillRadius,
      ),
    );
    return Container(
      padding: const EdgeInsetsDirectional.all(InkSpace.s3),
      decoration: BoxDecoration(
        color: c.canvas,
        borderRadius: InkSpace.cardRadius,
        border: Border.all(color: c.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 84,
            height: 84,
            padding: const EdgeInsetsDirectional.all(InkSpace.s2),
            decoration: BoxDecoration(
              color: c.brand,
              borderRadius: InkSpace.innerRadius,
            ),
            alignment: AlignmentDirectional.bottomStart,
            child: Text(
              '2',
              textDirection: TextDirection.ltr,
              style: t.title.copyWith(color: c.onBrandAccent),
            ),
          ),
          const SizedBox(width: InkSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsetsDirectional.all(InkSpace.s2),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: InkSpace.innerRadius,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      line(70, c.ink),
                      const SizedBox(height: InkSpace.s1 + 2),
                      line(46, c.inkMuted),
                    ],
                  ),
                ),
                const SizedBox(height: InkSpace.s2),
                Container(
                  height: 22,
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: InkSpace.pillRadius,
                  ),
                  alignment: Alignment.center,
                  child: line(30, c.onPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Who is signed in, and signing out (which revokes the session on the
/// server and forgets it on this device).
///
/// Signing out replaces every provider of the account: not while the
/// clinic profile is being saved (the save would stop half way, its
/// contact details lost), and not over unsaved edits without asking.
class _AccountGroup extends ConsumerWidget {
  const _AccountGroup({required this.dirty, required this.busy});

  /// The clinic profile has edits that are not saved.
  final bool dirty;

  /// The clinic profile is being saved.
  final bool busy;

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider.notifier);
    if (dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await confirmInk(
        context,
        title: l10n.settingsUnsavedTitle,
        body: l10n.settingsUnsavedBody,
        confirmLabel: l10n.settingsSignOutWithoutSaving,
      );
      if (!discard) return;
    }
    await session.signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = ref.watch(currentAccountProvider);
    final c = context.ink;
    return InkGroup(
      children: [
        if (account != null)
          InkRow(
            leading: const InkIcon(InkIcons.patients),
            title: account.fullName,
            subtitle: account.email,
          ),
        InkRow(
          leading: InkIcon(InkIcons.signOut, color: c.dangerText),
          title: l10n.signOutAction,
          titleStyle: context.type.bodyStrong.copyWith(
            color: busy ? c.inkMuted : c.dangerText,
          ),
          subtitle: busy ? l10n.settingsSignOutAfterSave : null,
          // Signing out revokes the session on the server and forgets it
          // here; a failure is said, never dropped (the user would stay
          // signed in with no word why).
          onTap: busy
              ? null
              : () => launchInk(
                  context,
                  () => _signOut(context, ref),
                  failure: l10n.settingsSignOutFailed,
                ),
        ),
      ],
    );
  }
}

/// The dietitian's subscription: until when, how many days, and the
/// history of what was activated.
class _SubscriptionCard extends ConsumerWidget {
  const _SubscriptionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(subscriptionStatusProvider);
    if (status == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final history = ref.watch(mySubscriptionHistoryProvider);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkSectionHeader(l10n.subscriptionSection),
        InkTile.card(
          tone: status.endingSoon ? InkTileTone.sunken : InkTileTone.brand,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                status.currentPackage ?? l10n.subscriptionSection,
                style: t.bodyStrong.copyWith(
                  color: status.endingSoon ? c.ink : c.onBrand,
                ),
              ),
              if (status.endsAt != null)
                Text(
                  l10n.subscriptionActiveUntil(
                    l10n.dayMonthYear(status.endsAt!),
                  ),
                  style: t.body.copyWith(
                    color: status.endingSoon ? c.inkMuted : c.onBrandMuted,
                  ),
                ),
              const SizedBox(height: InkSpace.s2),
              Text(
                l10n.subscriptionDaysLeft(status.daysLeft),
                style: t.number.copyWith(
                  color: status.endingSoon ? c.dangerText : c.onBrand,
                ),
              ),
            ],
          ),
        ),
        // A reload after a renewal keeps the old rows until the new ones
        // come; a failure is said, with a retry, not hidden.
        switch (history) {
          AsyncError(:final error) => Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
            child: InkErrorInline(
              title: l10n.settingsHistoryLoadFailed,
              error: error,
              onRetry: () => ref.invalidate(mySubscriptionHistoryProvider),
            ),
          ),
          AsyncValue(valueOrNull: final value?) when value.isNotEmpty =>
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
              child: InkGroup(
                children: [
                  for (final s in value) _HistoryRow(subscription: s, now: now),
                ],
              ),
            ),
          _ => const SizedBox.shrink(),
        },
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.subscription, required this.now});

  final Subscription subscription;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = subscription;
    final running = s.runningAt(now);
    return InkRow(
      leading: InkIcon(
        running ? InkIcons.success : InkIcons.calendar,
        color: running ? context.ink.primary : context.ink.inkMuted,
      ),
      title: s.packageName ?? '—',
      subtitle: l10n.subscriptionPeriod(
        l10n.dayMonthYear(s.startsAt),
        l10n.dayMonthYear(s.endsAt),
      ),
    );
  }
}
