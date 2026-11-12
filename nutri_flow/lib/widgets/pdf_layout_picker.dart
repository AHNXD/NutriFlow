import 'package:flutter/material.dart';

import '../theme/pdf_layouts.dart';
import '../theme/pdf_miniatures.dart';
import '../theme/pdf_themes.dart';
import '../theme/tokens.dart';
import '../ui/fields.dart';

/// Picker for a plan's PDF design.
///
/// Each option shows a miniature of that design's cover page in the
/// currently selected palette — layout and palette are independent choices,
/// and seeing them combined is the only way to tell the designs apart.
class PdfLayoutPicker extends StatelessWidget {
  const PdfLayoutPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.theme = PdfThemes.emerald,
  });

  /// Currently selected layout id (see [PdfLayouts]).
  final String selected;
  final ValueChanged<String> onChanged;

  /// Palette the miniatures are drawn in.
  final PdfTheme theme;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('التصميم'),
        SizedBox(
          height: m.s12 * 3 + m.s6,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: PdfLayouts.all.length,
            separatorBuilder: (_, _) => SizedBox(width: m.s3),
            itemBuilder: (context, i) {
              final layout = PdfLayouts.all[i];
              return _LayoutOption(
                layout: layout,
                theme: theme,
                isSelected: layout.id == selected,
                onTap: () => onChanged(layout.id),
              );
            },
          ),
        ),
        SizedBox(height: m.s2),
        Text(
          PdfLayouts.byId(selected).descriptionAr,
          style: context.text.bodyMedium?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _LayoutOption extends StatelessWidget {
  const _LayoutOption({
    required this.layout,
    required this.theme,
    required this.isSelected,
    required this.onTap,
  });

  final PdfLayout layout;
  final PdfTheme theme;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'تصميم ${layout.labelAr}',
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
            width: m.thumb * 2 + m.s2,
            child: Padding(
              padding: EdgeInsetsDirectional.all(m.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        // A4 portrait, so the miniature reads as a sheet.
                        aspectRatio: 210 / 297,
                        child: PdfCoverMiniature(
                          layoutId: layout.id,
                          theme: theme,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: m.s2),
                  Text(
                    layout.labelAr,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(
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
