import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'buttons.dart';
import 'number_input.dart';
import 'ui_strings.dart';

/// Coordinates the fields of one form: dirty tracking for the
/// "discard changes?" guard, and submit-time validation that reveals every
/// error and moves focus to the first one on screen.
class AppFormController extends ChangeNotifier {
  final List<AppFieldHandle> _fields = [];
  bool _dirty = false;

  bool get isDirty => _dirty;

  void register(AppFieldHandle field) => _fields.add(field);
  void unregister(AppFieldHandle field) => _fields.remove(field);

  /// Call when something outside a registered field changes (an image, a
  /// list editor), so leaving the form asks first.
  void markDirty() {
    if (_dirty) return;
    _dirty = true;
    notifyListeners();
  }

  /// After a successful save.
  void markClean() {
    _dirty = false;
    notifyListeners();
  }

  /// Validates every field, shows every message, focuses the first invalid
  /// field in reading order, and announces how many need attention.
  bool validate(BuildContext context) {
    final invalid = [
      for (final f in _fields)
        if (!f.validateNow()) f,
    ];
    if (invalid.isEmpty) return true;
    invalid.sort((a, b) => (a.top ?? 0).compareTo(b.top ?? 0));
    invalid.first.focusAndReveal();
    SemanticsService.sendAnnouncement(
      View.of(context),
      UiStrings.fieldsNeedAttention(invalid.length),
      Directionality.of(context),
    );
    return false;
  }
}

/// What a field exposes to its [AppFormController].
abstract interface class AppFieldHandle {
  /// Runs the field's rules, shows the result, returns true when valid.
  bool validateNow();

  void focusAndReveal();

  /// Vertical position on screen, to find the first invalid field.
  double? get top;
}

/// Makes an [AppFormController] reachable from the fields below it.
class AppFormScope extends InheritedWidget {
  const AppFormScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AppFormController controller;

  static AppFormController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppFormScope>()?.controller;

  @override
  bool updateShouldNotify(AppFormScope oldWidget) =>
      controller != oldWidget.controller;
}

/// The visible label above a field. Required fields carry a marker that is
/// read aloud as "مطلوب"; optional fields say (اختياري).
class FieldLabel extends StatelessWidget {
  const FieldLabel(
    this.text, {
    super.key,
    this.required = false,
    this.optional = false,
  });

  final String text;
  final bool required;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: m.s1),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: text),
            if (required)
              TextSpan(
                text: ' *',
                style: TextStyle(color: p.danger),
                semanticsLabel: ' ${UiStrings.required}',
              ),
            if (optional)
              TextSpan(
                text: ' ${UiStrings.optional}',
                style: context.text.bodyMedium?.copyWith(color: p.inkMuted),
              ),
          ],
        ),
        style: context.text.titleMedium,
      ),
    );
  }
}

/// A labelled text field with blur-first validation:
///
/// * nothing is marked invalid while typing in a field for the first time;
/// * rules run when the field loses focus, and on submit;
/// * once shown, an error clears on the first corrective keystroke;
/// * an error replaces the helper text instead of stacking under it.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.required = false,
    this.helper,
    this.hint,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.maxLines = 1,
    this.minLines,
    this.inputFormatters,
    this.suffixText,
    this.suffix,
    this.prefix,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofillHints,
    this.focusNode,
    this.enabled = true,
    this.selectAllOnFocus = false,
    this.textDirection,
    this.showOptional = true,
    this.semanticLabel,
    this.hideLabel = false,
  });

  final String label;
  final TextEditingController controller;
  final bool required;
  final String? helper;

  /// A format example only ("مثال: 72.5"), never the field's name.
  final String? hint;

  /// Extra rules after the required check. Return the fix to show, or null.
  final String? Function(String value)? validator;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final int? maxLines;
  final int? minLines;
  final List<TextInputFormatter>? inputFormatters;

  /// A unit shown inside the field's end ("كغ").
  final String? suffixText;
  final Widget? suffix;
  final Widget? prefix;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;
  final bool enabled;
  final bool selectAllOnFocus;
  final TextDirection? textDirection;

  /// Mark non-required fields "(اختياري)".
  final bool showOptional;

  /// Accessible name when [hideLabel] is set (a compact search bar).
  final String? semanticLabel;

  /// Only for controls whose name is visible elsewhere (a search field with
  /// a visible "بحث" prefix).
  final bool hideLabel;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> implements AppFieldHandle {
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  String? _error;
  bool _wasFocused = false;
  AppFormController? _form;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = AppFormScope.maybeOf(context);
    if (form != _form) {
      _form?.unregister(this);
      _form = form?..register(this);
    }
  }

  @override
  void didUpdateWidget(AppTextField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownFocus)?.removeListener(_onFocusChange);
      _focus.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _form?.unregister(this);
    _focus.removeListener(_onFocusChange);
    _ownFocus?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focus.hasFocus) {
      _wasFocused = true;
      if (widget.selectAllOnFocus) {
        widget.controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.controller.text.length,
        );
      }
    } else if (_wasFocused) {
      validateNow();
    }
  }

  String? _rules(String value) {
    if (widget.required && value.trim().isEmpty) return UiStrings.fieldRequired;
    if (value.trim().isEmpty) return null;
    return widget.validator?.call(value);
  }

  @override
  bool validateNow() {
    final error = _rules(widget.controller.text);
    if (mounted && error != _error) setState(() => _error = error);
    return error == null;
  }

  @override
  void focusAndReveal() {
    _focus.requestFocus();
    Scrollable.ensureVisible(
      context,
      alignment: 0.2,
      duration: resolveMotion(context, context.motion.medium),
    );
  }

  @override
  double? get top {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  void _onChanged(String value) {
    if (_error != null) setState(() => _error = null);
    _form?.markDirty();
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final error = _error;

    final field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      enabled: widget.enabled,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      inputFormatters: widget.inputFormatters,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      textDirection: widget.textDirection,
      onChanged: _onChanged,
      onSubmitted: widget.onSubmitted,
      style: context.text.bodyLarge,
      decoration: InputDecoration(
        hintText: widget.hint,
        helperText: error == null ? widget.helper : null,
        suffixText: widget.suffixText,
        suffixIcon: widget.suffix,
        prefixIcon: widget.prefix,
        error: error == null
            ? null
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsetsDirectional.only(top: m.s1 / 2),
                    child: Icon(
                      Icons.error_outline,
                      size: m.iconSmall,
                      color: p.danger,
                    ),
                  ),
                  SizedBox(width: m.s1),
                  Expanded(
                    child: Text(
                      error,
                      style: context.text.bodyMedium?.copyWith(color: p.danger),
                    ),
                  ),
                ],
              ),
      ),
    );

    return Semantics(
      label: widget.hideLabel ? widget.semanticLabel ?? widget.label : null,
      textField: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.hideLabel)
            FieldLabel(
              widget.label,
              required: widget.required,
              optional: !widget.required && widget.showOptional,
            ),
          field,
        ],
      ),
    );
  }
}

/// Fast number entry: numeric keyboard, a unit inside the field, digits in
/// any numeral system accepted, the whole value selected on focus so typing
/// replaces it, a range check on blur, and optional −/+ steppers for small
/// whole numbers (days, hours).
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.controller,
    this.unit,
    this.min,
    this.max,
    this.decimals = 1,
    this.required = false,
    this.step,
    this.helper,
    this.hint,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.focusNode,
    this.enabled = true,
    this.showOptional = true,
  });

  final String label;
  final TextEditingController controller;
  final String? unit;
  final num? min;
  final num? max;

  /// Decimal places allowed; 0 for whole numbers.
  final int decimals;
  final bool required;

  /// Shows −/+ buttons that move the value by this much.
  final num? step;
  final String? helper;
  final String? hint;

  /// Fires with the parsed value (null while empty or malformed).
  final ValueChanged<double?>? onChanged;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool enabled;

  /// Mark a non-required field "(اختياري)". Off for fields that always
  /// hold a value (a default the user edits), where the marker misleads.
  final bool showOptional;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late NumberTextInputFormatter _formatter = NumberTextInputFormatter(
    decimals: widget.decimals,
  );

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    if (old.decimals != widget.decimals) {
      _formatter = NumberTextInputFormatter(decimals: widget.decimals);
    }
  }

  String? _range(String raw) =>
      NumberRule(min: widget.min, max: widget.max).validate(
        raw,
        requiredMessage: () => UiStrings.fieldRequired,
        notANumber: () => UiStrings.enterNumber,
        between: UiStrings.numberBetween,
        atLeast: UiStrings.numberAtLeast,
        atMost: UiStrings.numberAtMost,
      );

  void _nudge(num direction) {
    final current =
        NumberInput.parse(widget.controller.text) ??
        (widget.min ?? 0).toDouble();
    var next = current + direction * widget.step!;
    if (widget.min != null && next < widget.min!) next = widget.min!.toDouble();
    if (widget.max != null && next > widget.max!) next = widget.max!.toDouble();
    final text = NumberInput.format(next, decimals: widget.decimals);
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    AppFormScope.maybeOf(context)?.markDirty();
    widget.onChanged?.call(next.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    return AppTextField(
      label: widget.label,
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      required: widget.required,
      showOptional: widget.showOptional,
      helper: widget.helper,
      hint: widget.hint,
      suffixText: step == null ? widget.unit : null,
      suffix: step == null
          ? null
          : _Steppers(
              unit: widget.unit,
              onDecrease: widget.enabled ? () => _nudge(-1) : null,
              onIncrease: widget.enabled ? () => _nudge(1) : null,
            ),
      keyboardType: TextInputType.numberWithOptions(
        decimal: widget.decimals > 0,
      ),
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      inputFormatters: [_formatter],
      selectAllOnFocus: true,
      textCapitalization: TextCapitalization.none,
      validator: _range,
      onChanged: (raw) => widget.onChanged?.call(NumberInput.parse(raw)),
    );
  }
}

class _Steppers extends StatelessWidget {
  const _Steppers({
    required this.unit,
    required this.onDecrease,
    required this.onIncrease,
  });

  final String? unit;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (unit != null)
          Padding(
            padding: EdgeInsetsDirectional.only(end: context.metrics.s1),
            child: Text(
              unit!,
              style: context.text.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ),
        AppIconButton(
          icon: Icons.remove,
          tooltip: UiStrings.decrease,
          onPressed: onDecrease,
        ),
        AppIconButton(
          icon: Icons.add,
          tooltip: UiStrings.increase,
          onPressed: onIncrease,
        ),
      ],
    );
  }
}

/// The search box at the top of every list: a magnifier and a hint that
/// names what is searched ("ابحث في الوصفات"); the full accessible name is
/// [semanticLabel].
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.semanticLabel,
    this.hint,
    this.onChanged,
  });

  final TextEditingController controller;

  /// "بحث في الوصفات" — the field's full accessible name.
  final String semanticLabel;
  final String? hint;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => AppTextField(
        label: UiStrings.search,
        hideLabel: true,
        semanticLabel: semanticLabel,
        controller: controller,
        hint: hint,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        textCapitalization: TextCapitalization.none,
        onChanged: onChanged,
        prefix: ExcludeSemantics(
          child: Icon(Icons.search, size: m.iconMedium, color: p.inkMuted),
        ),
        suffix: value.text.isEmpty
            ? null
            : AppIconButton(
                icon: Icons.close,
                tooltip: UiStrings.clearSearch,
                onPressed: () {
                  controller.clear();
                  onChanged?.call('');
                },
              ),
      ),
    );
  }
}

/// A two-to-four-way switch between views or values ("مسموح | ممنوع").
class AppSegmented<T> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.expand = false,
  });

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final control = SegmentedButton<T>(
      segments: [
        for (final (value, label) in segments)
          ButtonSegment<T>(value: value, label: Text(label)),
      ],
      selected: {selected},
      onSelectionChanged: (s) => onChanged(s.first),
      showSelectedIcon: false,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Equal segments that cannot hold their widest label (large text,
        // narrow phone) would break words mid-letter; offer the same
        // choice as wrapping pills instead.
        if (!_fits(context, constraints.maxWidth)) {
          return ChoiceChipRow<T>(
            options: segments,
            selected: selected,
            onChanged: onChanged,
          );
        }
        return expand
            ? SizedBox(width: double.infinity, child: control)
            : control;
      },
    );
  }

  bool _fits(BuildContext context, double width) {
    if (!width.isFinite) return true;
    final m = context.metrics;
    var widest = 0.0;
    for (final (_, label) in segments) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: context.text.labelLarge),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    // Each segment pads its label on both sides and draws a border.
    return (widest + m.s8) * segments.length <= width;
  }
}

/// A single choice as a row of pills ("الكل · فطور · غداء") that wraps
/// onto more lines rather than hiding options off the edge.
class ChoiceChipRow<T> extends StatelessWidget {
  const ChoiceChipRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Wrap(
      spacing: m.s2,
      runSpacing: m.s2,
      children: [
        for (final (value, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: value == selected,
            onSelected: (_) => onChanged(value),
          ),
      ],
    );
  }
}

/// A labelled single choice from a short list (a supplement from the bank).
/// Required choices follow the same blur-first rules as text fields: the
/// error shows after a submit, and clears when a value is picked.
class AppDropdown<T> extends StatefulWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
    this.required = false,
    this.hint,
  });

  final String label;
  final List<(T, String)> items;
  final T? value;
  final ValueChanged<T?> onChanged;
  final bool required;
  final String? hint;

  @override
  State<AppDropdown<T>> createState() => _AppDropdownState<T>();
}

class _AppDropdownState<T> extends State<AppDropdown<T>>
    implements AppFieldHandle {
  final _focus = FocusNode();
  String? _error;
  AppFormController? _form;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = AppFormScope.maybeOf(context);
    if (form != _form) {
      _form?.unregister(this);
      _form = form?..register(this);
    }
  }

  @override
  void dispose() {
    _form?.unregister(this);
    _focus.dispose();
    super.dispose();
  }

  @override
  bool validateNow() {
    final error = widget.required && widget.value == null
        ? UiStrings.fieldRequired
        : null;
    if (mounted && error != _error) setState(() => _error = error);
    return error == null;
  }

  @override
  void focusAndReveal() {
    _focus.requestFocus();
    Scrollable.ensureVisible(context, alignment: 0.2);
  }

  @override
  double? get top {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(widget.label, required: widget.required),
        DropdownButtonFormField<T>(
          focusNode: _focus,
          initialValue: widget.value,
          isExpanded: true,
          icon: Icon(Icons.expand_more, size: m.iconMedium, color: p.inkMuted),
          hint: widget.hint == null ? null : Text(widget.hint!),
          borderRadius: m.controlRadius,
          dropdownColor: p.surface,
          style: context.text.bodyLarge,
          items: [
            for (final (value, label) in widget.items)
              DropdownMenuItem<T>(value: value, child: Text(label)),
          ],
          onChanged: (v) {
            if (_error != null) setState(() => _error = null);
            _form?.markDirty();
            widget.onChanged(v);
          },
          decoration: InputDecoration(
            error: error == null
                ? null
                : Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: m.iconSmall,
                        color: p.danger,
                      ),
                      SizedBox(width: m.s1),
                      Expanded(
                        child: Text(
                          error,
                          style: context.text.bodyMedium?.copyWith(
                            color: p.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
