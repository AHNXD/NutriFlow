import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nutri_flow/core/text/ascii_digits.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';

/// Label above a filled field. Required fields say so in words.
class InkField extends StatelessWidget {
  const InkField({
    required this.label,
    required this.controller,
    super.key,
    this.hint,
    this.helper,
    this.required = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
    this.autofocus = false,
    this.validator,
    this.onChanged,
    this.suffix,
    this.inputFormatters,
    this.focusNode,
    this.textCapitalization = TextCapitalization.sentences,
    this.obscureText = false,
    this.autofillHints,
    this.textDirection,
    this.trailing,
    this.onSubmitted,
    this.errorText,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final bool required;
  final int minLines;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final String? Function(String)? validator;
  final ValueChanged<String>? onChanged;
  final String? suffix;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;
  final TextCapitalization textCapitalization;

  /// Passwords: hidden, no suggestions, no autocorrect.
  final bool obscureText;
  final Iterable<String>? autofillHints;

  /// Emails and other Latin-only values read left to right.
  final TextDirection? textDirection;

  /// An icon button inside the field's end (e.g. show password).
  final Widget? trailing;
  final ValueChanged<String>? onSubmitted;

  /// An error from outside the validator (e.g. the server).
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            bottom: InkSpace.s2,
            start: InkSpace.s1,
          ),
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (required)
                  TextSpan(
                    text: '  ${inkL10n(context).widgetsFieldRequired}',
                    style: t.caption.copyWith(color: c.inkMuted),
                  ),
              ],
            ),
            style: t.captionStrong,
          ),
        ),
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          minLines: minLines,
          maxLines: maxLines,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          obscureText: obscureText,
          enableSuggestions: !obscureText,
          autocorrect: !obscureText,
          autofillHints: autofillHints,
          textDirection: textDirection,
          style: t.body,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) {
            final value = v ?? '';
            if (required && value.trim().isEmpty) {
              return inkL10n(context).fieldRequiredNamed(label);
            }
            return validator?.call(value);
          },
          decoration: InputDecoration(
            hintText: hint,
            helperText: helper,
            helperMaxLines: 3,
            errorMaxLines: 3,
            suffixText: suffix,
            suffixStyle: t.caption.copyWith(color: c.inkMuted),
            suffixIcon: trailing,
            errorText: errorText,
          ),
        ),
      ],
    );
  }
}

/// The large search field at the top of list screens.
class InkSearchField extends StatelessWidget {
  const InkSearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    super.key,
    this.inSheet = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// On a sheet's white surface the field sinks one step so it shows.
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: t.body,
      decoration: InputDecoration(
        hintText: hint,
        fillColor: inSheet ? c.sunken : c.surface,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          vertical: InkSpace.s5,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: InkSpace.s5,
            end: InkSpace.s3,
          ),
          child: InkIcon(InkIcons.search, color: c.inkMuted),
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => controller.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: inkL10n(context).actionClearSearch,
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: InkIcon(InkIcons.close, color: c.inkMuted),
                ),
        ),
      ),
    );
  }
}

/// A selectable pill. Selected: dark fill, bold label, and a check mark —
/// three signals, so it reads in greyscale.
class InkChip extends StatelessWidget {
  const InkChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
    this.count,
    this.leadingDot,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  /// A small colour dot before the label (macro or category colour).
  final Color? leadingDot;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final fg = selected ? c.onSelected : c.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: context.motionFor(context.motion.quick),
        curve: context.motion.easeOut,
        decoration: ShapeDecoration(
          color: selected ? c.selected : c.surface,
          shape: StadiumBorder(
            side: BorderSide(color: selected ? c.selected : c.hairline),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: InkSpace.pill,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: InkSpace.s4,
                  vertical: InkSpace.s2,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected) ...[
                      InkIcon(InkIcons.check, size: 16, color: c.selectedMark),
                      const SizedBox(width: InkSpace.s1 + 2),
                    ] else if (leadingDot != null) ...[
                      _Dot(color: leadingDot!),
                      const SizedBox(width: InkSpace.s2),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: (selected ? t.captionStrong : t.caption)
                            .copyWith(
                              color: fg,
                              fontSize: t.body.fontSize! - 1,
                            ),
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: InkSpace.s2),
                      Text(
                        '$count',
                        style: t.numberSmall.copyWith(
                          color: selected ? c.onSelected : c.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 8,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

/// Horizontally scrolling chip row with the screen gutter as padding.
class InkChipRow extends StatelessWidget {
  const InkChipRow({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.gutter,
      ),
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: InkSpace.s2),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// A segmented control: a sunken pill track, the selected segment a dark
/// pill with bold text. Labels wrap rather than truncate at large text.
class InkSegmented<T> extends StatelessWidget {
  const InkSegmented({
    required this.segments,
    required this.selected,
    required this.onChanged,
    super.key,
    this.semanticLabel,
  });

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    return Semantics(
      label: semanticLabel,
      container: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: c.sunken, shape: InkSpace.pill),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s1),
          child: Row(
            children: [
              for (final (value, label) in segments)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: value == selected,
                    child: AnimatedContainer(
                      duration: context.motionFor(context.motion.quick),
                      curve: context.motion.easeOut,
                      decoration: ShapeDecoration(
                        color: value == selected
                            ? c.selected
                            : Colors.transparent,
                        shape: InkSpace.pill,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        shape: InkSpace.pill,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onChanged(value),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: InkSpace.s2,
                                  vertical: InkSpace.s1,
                                ),
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style:
                                      (value == selected
                                              ? t.captionStrong
                                              : t.caption)
                                          .copyWith(
                                            fontSize: t.body.fontSize! - 1,
                                            color: value == selected
                                                ? c.onSelected
                                                : c.ink,
                                          ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A large number stepper: − value +. The centre is an editable field, so
/// the value can be typed or nudged. Holds its own controller in sync with
/// [value].
class InkStepper extends StatefulWidget {
  const InkStepper({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.unit,
    super.key,
    this.step = 1,
    this.min = 0,
    this.max = 999,
    this.decimals = 0,
    this.compact = false,
  });

  final String label;
  final double? value;
  final ValueChanged<double?> onChanged;
  final String unit;
  final double step;
  final double min;
  final double max;
  final int decimals;

  /// Smaller figure, for steppers that sit three abreast.
  final bool compact;

  @override
  State<InkStepper> createState() => _InkStepperState();
}

class _InkStepperState extends State<InkStepper> {
  late final _controller = TextEditingController(text: _fmt(widget.value));
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  /// While typing, the field may hold text the value does not match: a
  /// number above [InkStepper.max] (reported clamped) or an unparseable
  /// "1.2.3" (reported as no value). On leaving the field it shows the
  /// value that was actually kept, so what is on screen is what is saved.
  void _onFocusChange() {
    if (_focus.hasFocus) return;
    final shown = _fmt(widget.value);
    if (_controller.text != shown) _controller.text = shown;
  }

  String _fmt(double? v) {
    if (v == null) return '';
    return widget.decimals == 0
        ? v.round().toString()
        : (v == v.roundToDouble()
              ? v.round().toString()
              : v.toStringAsFixed(widget.decimals));
  }

  @override
  void didUpdateWidget(InkStepper old) {
    super.didUpdateWidget(old);
    final parsed = double.tryParse(_controller.text);
    if (!_focus.hasFocus && parsed != widget.value) {
      _controller.text = _fmt(widget.value);
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _nudge(int dir) {
    final current = widget.value ?? (dir > 0 ? widget.min - widget.step : 0);
    final next = (current + dir * widget.step).clamp(widget.min, widget.max);
    _controller.text = _fmt(next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final figure = widget.compact ? t.number : t.title;
    final l10n = inkL10n(context);
    final decrease = l10n.widgetsStepperDecrease(widget.label);
    final increase = l10n.widgetsStepperIncrease(widget.label);
    return Semantics(
      container: true,
      label: l10n.widgetsStepperValue(
        widget.label,
        _fmt(widget.value),
        widget.unit,
      ),
      child: InkTileLike(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.label,
              style: t.captionStrong.copyWith(color: c.inkMuted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: InkSpace.s1),
            if (widget.compact) ...[
              const SizedBox(height: InkSpace.s1),
              TextField(
                controller: _controller,
                focusNode: _focus,
                textAlign: TextAlign.center,
                style: figure,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: widget.decimals > 0,
                ),
                inputFormatters: [
                  const AsciiDigitsFormatter(),
                  FilteringTextInputFormatter.allow(
                    RegExp(widget.decimals > 0 ? '[0-9.]' : '[0-9]'),
                  ),
                ],
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: c.sunken,
                  hintText: l10n.widgetsStepperHint,
                  hintStyle: figure.copyWith(color: c.inkMuted),
                  contentPadding: const EdgeInsetsDirectional.symmetric(
                    vertical: InkSpace.s2,
                  ),
                ),
                onChanged: (s) {
                  final v = double.tryParse(s);
                  widget.onChanged(v?.clamp(0, widget.max).toDouble());
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _StepButton(
                    icon: InkIcons.minus,
                    tooltip: decrease,
                    onTap: (widget.value ?? widget.min) > widget.min
                        ? () => _nudge(-1)
                        : null,
                  ),
                  _StepButton(
                    icon: InkIcons.plus,
                    tooltip: increase,
                    onTap: (widget.value ?? widget.min) < widget.max
                        ? () => _nudge(1)
                        : null,
                  ),
                ],
              ),
            ] else
              Row(
                children: [
                  _StepButton(
                    icon: InkIcons.minus,
                    tooltip: decrease,
                    onTap: (widget.value ?? widget.min) > widget.min
                        ? () => _nudge(-1)
                        : null,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      textAlign: TextAlign.center,
                      style: figure,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: widget.decimals > 0,
                      ),
                      inputFormatters: [
                        const AsciiDigitsFormatter(),
                        FilteringTextInputFormatter.allow(
                          RegExp(widget.decimals > 0 ? '[0-9.]' : '[0-9]'),
                        ),
                      ],
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        hintText: '—',
                        hintStyle: figure.copyWith(color: c.inkMuted),
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      onChanged: (s) {
                        final v = double.tryParse(s);
                        widget.onChanged(v?.clamp(0, widget.max).toDouble());
                      },
                    ),
                  ),
                  _StepButton(
                    icon: InkIcons.plus,
                    tooltip: increase,
                    onTap: (widget.value ?? widget.min) < widget.max
                        ? () => _nudge(1)
                        : null,
                  ),
                ],
              ),
            Text(
              widget.unit,
              style: t.caption.copyWith(color: c.inkMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Sunken card shell used by steppers.
class InkTileLike extends StatelessWidget {
  const InkTileLike({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.ink.surface,
      borderRadius: InkSpace.cardRadius,
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.s1,
        vertical: InkSpace.s3,
      ),
      child: child,
    ),
  );
}

class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final InkIcons icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

/// Hold to repeat, so 72 → 95 does not take 23 taps.
class _StepButtonState extends State<_StepButton> {
  Timer? _repeat;

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  void _startRepeat() {
    _stop();
    _repeat = Timer.periodic(const InkMotion().quick, (_) {
      final onTap = widget.onTap;
      // At the limit the parent disables the button; stop rather than keep
      // a timer that would resume the moment the limit moves away.
      if (!mounted || onTap == null) {
        _stop();
        return;
      }
      onTap();
    });
  }

  @override
  void didUpdateWidget(_StepButton old) {
    super.didUpdateWidget(old);
    // Disabled mid-hold: the release is no longer delivered to the
    // InkWell, so the repeat must end here.
    if (widget.onTap == null) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = widget.icon;
    final tooltip = widget.tooltip;
    final onTap = widget.onTap;
    final c = context.ink;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: tooltip,
        onTap: onTap,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: InkSpace.hit,
          child: Center(
            child: Material(
              color: c.sunken,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                // When the long press wins, the tap is cancelled *before*
                // the repeat starts, so only the long-press release can
                // end it.
                onLongPress: onTap == null ? null : _startRepeat,
                onLongPressUp: onTap == null ? null : _stop,
                onTapCancel: _stop,
                onHighlightChanged: (down) {
                  if (!down) _stop();
                },
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: InkIcon(
                      icon,
                      size: InkSpace.iconSmall,
                      color: c.ink.withValues(alpha: onTap == null ? 0.35 : 1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An ordered choice (activity level, calorie goal): equal steps in a row,
/// each with a short figure, the steps growing like a gauge, and the
/// selected step's full name underneath. Reads as a scale, not a bag of
/// options.
class InkScale<T> extends StatelessWidget {
  const InkScale({
    required this.steps,
    required this.selected,
    required this.onChanged,
    required this.semanticLabel,
    super.key,
    this.caption,
  });

  /// (value, short label on the step, full name).
  final List<(T, String, String)> steps;
  final T? selected;
  final ValueChanged<T> onChanged;
  final String semanticLabel;

  /// Extra line under the selected name.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final index = steps.indexWhere((s) => s.$1 == selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: semanticLabel,
          container: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, (value, short, full)) in steps.indexed) ...[
                if (i > 0) const SizedBox(width: InkSpace.s1 + 2),
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: full,
                    onTap: () => onChanged(value),
                    excludeSemantics: true,
                    child: Material(
                      color: i == index
                          ? c.selected
                          : i < index
                          ? c.sunken
                          : c.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: InkSpace.innerRadius,
                        side: BorderSide(
                          color: i == index ? c.selected : c.hairline,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onChanged(value),
                        child: SizedBox(
                          height: 44 + i * 6.0,
                          child: Center(
                            child: Text(
                              short,
                              maxLines: 1,
                              textDirection: TextDirection.ltr,
                              style: t.numberSmall.copyWith(
                                color: i == index ? c.onSelected : c.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: InkSpace.s2),
        if (index >= 0) Text(steps[index].$3, style: t.bodyStrong),
        if (caption != null)
          Text(caption!, style: t.caption.copyWith(color: c.inkMuted)),
      ],
    );
  }
}

/// Rewrites Arabic-Indic and Persian digits (and the Arabic decimal
/// separator) to ASCII as they are typed, so a numeric field accepts any
/// keyboard and always holds a parseable value.
class AsciiDigitsFormatter extends TextInputFormatter {
  const AsciiDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue value,
  ) {
    final text = asciiDigits(value.text);
    if (text == value.text) return value;
    final offset = asciiDigits(
      value.text.substring(0, value.selection.end.clamp(0, value.text.length)),
    ).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
