import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../../providers/session_providers.dart';
import '../../appearance.dart';
import '../../theme/ink_palettes.dart';
import '../../theme/ink_theme.dart';

import '../../components/buttons.dart';
import '../../components/controls.dart';
import '../../components/haptics.dart';
import '../../components/ink_icon.dart';
import '../../components/page.dart';
import '../../components/surfaces.dart';
import '../../icons/ink_icons.dart';
import '../../theme/ink_tokens.dart';
import 'profile_form.dart';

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

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await _form.currentState?.save() ?? false;
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _dirty = false;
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
                        child: Text('الإعدادات', style: t.title),
                      ),
                      const InkSectionHeader('العيادة', top: InkSpace.s6),
                      InkTile(
                        child: ProfileForm(
                          key: _form,
                          onChanged: () => setState(() => _dirty = true),
                        ),
                      ),
                      InkSectionHeader(l10n.appearanceTitle),
                      const _AppearanceControl(),
                      // TEMPORARY: palette picker, until one identity is
                      // chosen. Remove this section and _PalettePicker then.
                      InkSectionHeader(l10n.paletteTitle),
                      const _PalettePicker(),
                      const InkSectionHeader('التفضيلات'),
                      InkGroup(
                        children: [
                          ValueListenableBuilder<bool>(
                            valueListenable: inkHapticsEnabled,
                            builder: (context, on, _) => SwitchListTile(
                              value: on,
                              onChanged: (v) => inkHapticsEnabled.value = v,
                              title: Text(
                                'اهتزاز خفيف عند الحفظ',
                                style: t.bodyStrong,
                              ),
                              subtitle: Text(
                                'عند الحفظ والإضافة والحذف والمشاركة فقط. يعود مفعّلًا عند إعادة فتح التطبيق.',
                                style: t.caption.copyWith(color: c.inkMuted),
                              ),
                            ),
                          ),
                        ],
                      ),
                      InkSectionHeader(l10n.accountSection),
                      const _AccountGroup(),
                      const InkSectionHeader('حول'),
                      InkGroup(
                        children: [
                          InkRow(
                            leading: const InkIcon(InkIcons.info),
                            title: 'التراخيص',
                            subtitle: 'الخطوط والأيقونات والمكتبات',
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
                    label: _dirty ? 'حفظ التغييرات' : 'لا تغييرات',
                    expand: true,
                    busy: _busy,
                    onPressed: _dirty ? _save : null,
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

/// TEMPORARY — lets the team compare the three colour identities live.
/// Delete this widget (and its section above) once one is chosen.
class _PalettePicker extends ConsumerWidget {
  const _PalettePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appearanceProvider.select((a) => a.palette));
    final t = context.type;
    final c = context.ink;
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in InkPalette.values) ...[
          Builder(
            builder: (context) {
              final swatch = inkColorsFor(p, brightness);
              final on = p == current;
              return InkTile.card(
                tone: on ? InkTileTone.selected : InkTileTone.surface,
                onTap: () =>
                    ref.read(appearanceProvider.notifier).setPalette(p),
                semanticLabel: '${p.labelAr}${on ? '، مختارة' : ''}',
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final col in [
                        swatch.brand,
                        swatch.accent,
                        swatch.canvas,
                      ])
                        Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsetsDirectional.only(
                            end: InkSpace.s1,
                          ),
                          decoration: BoxDecoration(
                            color: col,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.hairline),
                          ),
                        ),
                      const SizedBox(width: InkSpace.s3),
                      Expanded(
                        child: Text(
                          '${p.labelAr} · ${p.labelEn}',
                          style: t.bodyStrong.copyWith(
                            color: on ? c.onSelected : c.ink,
                          ),
                        ),
                      ),
                      if (on) InkIcon(InkIcons.check, color: c.onSelected),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: InkSpace.s2),
        ],
        Text(
          AppLocalizations.of(context).paletteHint,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ],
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
            label: '${l10n.appearancePreview}: $modeLabel',
            container: true,
            child: ExcludeSemantics(
              child: AnimatedTheme(
                data: buildInkTheme(effective, palette: look.palette),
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
class _AccountGroup extends ConsumerWidget {
  const _AccountGroup();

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
          titleStyle: context.type.bodyStrong.copyWith(color: c.dangerText),
          onTap: () => ref.read(sessionProvider.notifier).signOut(),
        ),
      ],
    );
  }
}
