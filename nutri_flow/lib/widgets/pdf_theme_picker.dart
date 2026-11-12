import 'package:flutter/material.dart';

import '../theme/pdf_themes.dart';
import '../theme/tokens.dart';
import '../ui/fields.dart';

/// The PDF's colour palettes. Each swatch shows the palette's own two
/// colours (document colours, from the PDF theme catalog); the selection is
/// marked in the app's accent with a check and a heavier edge.
class PdfThemePicker extends StatelessWidget {
  const PdfThemePicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('اللون'),
        Wrap(
          spacing: m.s2,
          runSpacing: m.s2,
          children: [
            for (final theme in PdfThemes.all)
              _Swatch(
                theme: theme,
                isSelected: theme.id == selected,
                onTap: () => onChanged(theme.id),
              ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.theme,
    required this.isSelected,
    required this.onTap,
  });

  final PdfTheme theme;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final dot = m.avatar - m.s1;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'لون ${theme.labelAr}',
      excludeSemantics: true,
      child: Material(
        color: isSelected ? p.accentWeak : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: m.controlRadius,
          side: BorderSide(
            color: isSelected ? p.accent : p.hairline,
            width: isSelected ? m.focusWidth : m.hairlineWidth,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(borderRadius: m.controlRadius),
          child: SizedBox(
            width: m.thumb + m.s6,
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(vertical: m.s2),
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: dot,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: theme.gradient,
                        shape: BoxShape.circle,
                      ),
                      child: isSelected
                          ? Icon(
                              Icons.check,
                              size: m.iconMedium,
                              color: p.onAccent,
                            )
                          : null,
                    ),
                  ),
                  SizedBox(height: m.s1),
                  Text(
                    theme.labelAr,
                    style: context.text.labelSmall?.copyWith(
                      color: isSelected ? p.accent : p.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
