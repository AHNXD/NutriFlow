import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

// The device preferences every signed-in person can change: the
// dietitian's settings and the admin's settings both show them.

/// Arabic / English. The choice is saved on the device; the whole app
/// switches at once, and right-to-left follows the language.
class LanguageControl extends ConsumerWidget {
  const LanguageControl({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = inkL10n(context);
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
class AppearanceControl extends ConsumerWidget {
  const AppearanceControl({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = inkL10n(context);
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
