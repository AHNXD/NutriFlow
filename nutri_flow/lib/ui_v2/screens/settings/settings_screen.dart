import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../appearance.dart';
import '../../theme/ink_palettes.dart';

import '../../components/buttons.dart';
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
                      // TEMPORARY: palette picker, until one identity is
                      // chosen. Remove this section and _PalettePicker then.
                      const InkSectionHeader('لوحة الألوان (مؤقت)'),
                      const _PalettePicker(),
                      const InkSectionHeader('التفضيلات'),
                      InkGroup(
                        children: [
                          ValueListenableBuilder<bool>(
                            valueListenable: inkHapticsEnabled,
                            builder: (context, on, _) => SwitchListTile(
                              value: on,
                              onChanged: (v) => inkHapticsEnabled.value = v,
                              title: Text('اهتزاز خفيف عند الحفظ', style: t.bodyStrong),
                              subtitle: Text(
                                'عند الحفظ والإضافة والحذف والمشاركة فقط. يعود مفعّلًا عند إعادة فتح التطبيق.',
                                style: t.caption.copyWith(color: c.inkMuted),
                              ),
                            ),
                          ),
                          InkRow(
                            leading: const InkIcon(InkIcons.moon),
                            title: 'المظهر',
                            subtitle: 'فاتح أو داكن حسب إعداد الجهاز',
                          ),
                        ],
                      ),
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
                            trailing: InkIcon(InkIcons.chevronRight, color: c.inkMuted),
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
                  padding: const EdgeInsetsDirectional.symmetric(vertical: InkSpace.s3),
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
                onTap: () => ref.read(appearanceProvider.notifier).setPalette(p),
                semanticLabel: '${p.labelAr}${on ? '، مختارة' : ''}',
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final col in [swatch.brand, swatch.accent, swatch.canvas])
                        Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsetsDirectional.only(end: InkSpace.s1),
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
          'للمقارنة فقط؛ تُحذف بعد اختيار هوية واحدة.',
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ],
    );
  }
}
