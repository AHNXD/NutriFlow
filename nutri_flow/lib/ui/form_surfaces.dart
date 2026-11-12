import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'content_width.dart';
import 'dialogs.dart';
import 'fields.dart';
import 'page.dart';
import 'ui_strings.dart';

/// Saves a form. Return a non-null value when the save worked — the surface
/// closes and hands that value back to whoever opened it. Return null to
/// stay open (the save failed and the caller has already said why).
typedef FormSubmit = Future<Object?> Function();

/// Shared by [FormPage] and [EditorSheet]: validate → save → close, with
/// a busy state and the unsaved-changes guard.
mixin _FormSurface<W extends StatefulWidget> on State<W> {
  AppFormController? _ownController;
  bool busy = false;

  AppFormController? get externalController;
  FormSubmit get onSubmit;

  AppFormController get form =>
      externalController ?? (_ownController ??= AppFormController());

  @override
  void initState() {
    super.initState();
    form.addListener(_rebuild);
  }

  @override
  void dispose() {
    form.removeListener(_rebuild);
    _ownController?.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  Future<void> submit() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    if (!form.validate(context)) return;
    setState(() => busy = true);
    final result = await onSubmit();
    if (!mounted) return;
    setState(() => busy = false);
    if (result == null) return;
    form.markClean();
    Navigator.of(context).pop(result);
  }

  Future<void> onBlockedPop() async {
    if (busy) return;
    final discard = await confirmDiscard(context);
    if (!discard || !mounted) return;
    form.markClean();
    Navigator.of(context).pop();
  }

  Widget guard(Widget child) => PopScope<Object?>(
    canPop: !form.isDirty && !busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onBlockedPop();
    },
    child: AppFormScope(controller: form, child: child),
  );
}

/// A full page for a long edit (new plan, recipe, drink, meal): the header,
/// one narrow column of fields, and a pinned footer with the save action
/// and Cancel. Leaving with unsaved changes asks first.
class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.subtitle,
    this.controller,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// Verb + object: "إنشاء الخطة", "حفظ الوصفة".
  final String submitLabel;
  final FormSubmit onSubmit;
  final AppFormController? controller;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> with _FormSurface<FormPage> {
  @override
  AppFormController? get externalController => widget.controller;
  @override
  FormSubmit get onSubmit => widget.onSubmit;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return guard(
      Scaffold(
        backgroundColor: context.palette.canvas,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: ContentWidth(
                    size: ContentSize.form,
                    bottom: m.s8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: m.s6,
                      children: [
                        PageHeader(
                          title: widget.title,
                          subtitle: widget.subtitle,
                        ),
                        ...widget.children,
                      ],
                    ),
                  ),
                ),
              ),
              StickyFooter(
                primary: AppButton(
                  label: widget.submitLabel,
                  busy: busy,
                  onPressed: submit,
                ),
                secondary: AppButton.ghost(
                  label: UiStrings.cancel,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a short editor (two to five fields) without leaving the screen:
/// a full-height sheet from the bottom on a phone, a side sheet from the
/// trailing edge on wider windows, with the page still visible behind.
Future<T?> showEditorSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final compact = context.isCompact;
  if (compact) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      // Sized to its content, never taller than nine tenths of the screen.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      // Drag-to-dismiss would bypass the unsaved-changes guard.
      enableDrag: false,
      showDragHandle: false,
      builder: builder,
    );
  }
  final m = context.metrics;
  final motion = context.motion;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: UiStrings.close,
    barrierColor: context.palette.scrim,
    transitionDuration: resolveMotion(context, motion.long),
    pageBuilder: (context, _, _) => Align(
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(
        width: m.sheetWidth,
        height: double.infinity,
        child: _SideSheetFrame(child: Builder(builder: builder)),
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final curved = CurvedAnimation(
        parent: animation,
        curve: motion.enter,
        reverseCurve: motion.exit,
      );
      return SlideTransition(
        // Enter from the trailing edge: the left in RTL, the right in LTR.
        position: Tween(
          begin: Offset(rtl ? -1 : 1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

class _SideSheetFrame extends StatelessWidget {
  const _SideSheetFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final radius = m.sideSheetRadius.resolve(Directionality.of(context));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: radius,
        boxShadow: p.shadowOverlay,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(child: child),
        ),
      ),
    );
  }
}

/// The content of an editor opened with [showEditorSheet]: title and close
/// button, the fields, and a pinned save button. Closing (×, back, a tap
/// outside) asks first when there are unsaved changes.
class EditorSheet extends StatefulWidget {
  const EditorSheet({
    super.key,
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.controller,
  });

  final String title;
  final List<Widget> children;
  final String submitLabel;
  final FormSubmit onSubmit;
  final AppFormController? controller;

  @override
  State<EditorSheet> createState() => _EditorSheetState();
}

class _EditorSheetState extends State<EditorSheet>
    with _FormSurface<EditorSheet> {
  @override
  AppFormController? get externalController => widget.controller;
  @override
  FormSubmit get onSubmit => widget.onSubmit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final compact = context.isCompact;
    return guard(
      Padding(
        padding: EdgeInsetsDirectional.only(bottom: keyboard),
        child: Column(
          // A bottom sheet hugs its content; a side sheet runs full height
          // with its footer at the bottom.
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: widget.title),
            Flexible(
              fit: compact ? FlexFit.loose : FlexFit.tight,
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(m.s6, m.s2, m.s6, m.s6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: m.s6,
                  children: widget.children,
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: p.hairline, width: m.hairlineWidth),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsetsDirectional.symmetric(
                    horizontal: m.s6,
                    vertical: m.s3,
                  ),
                  child: AppButton(
                    label: widget.submitLabel,
                    busy: busy,
                    expand: true,
                    onPressed: submit,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The top of every sheet: its title and the one close control.
class SheetHeader extends StatelessWidget {
  const SheetHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(m.s6, m.s3, m.s2, m.s2),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.text.titleLarge),
            ),
          ),
          AppIconButton(
            icon: Icons.close,
            tooltip: UiStrings.close,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
