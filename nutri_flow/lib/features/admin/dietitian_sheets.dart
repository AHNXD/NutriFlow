import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/core/text/ascii_digits.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// New dietitian: name, email, phone. On success the temporary password
/// is shown once. Returns the new account, or null.
Future<NewAccount?> showNewDietitianSheet(BuildContext context) async {
  // The password is the only copy: it is shown even if [context] is gone
  // by the time the sheet closes.
  final navContext = Navigator.of(context, rootNavigator: true).context;
  final created = await showInkSheet<NewAccount>(
    context,
    builder: (_) => const _NewDietitianForm(),
  );
  if (created != null && navContext.mounted) {
    await showTemporaryPassword(
      navContext,
      name: created.summary.fullName,
      email: created.summary.email,
      password: created.temporaryPassword,
    );
  }
  return created;
}

class _NewDietitianForm extends ConsumerStatefulWidget {
  const _NewDietitianForm();

  @override
  ConsumerState<_NewDietitianForm> createState() => _NewDietitianFormState();
}

class _NewDietitianFormState extends ConsumerState<_NewDietitianForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// For taps and the keyboard's done key: [_create] says its own
  /// failures in the form.
  void _submit() => unawaited(_create());

  Future<void> _create() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // The sheet can be swiped away while the account is created; what
    // follows must not depend on it.
    final nav = Navigator.of(context);
    final route = ModalRoute.of(context);
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final NewAccount created;
    try {
      created = await container
          .read(adminServiceProvider)
          .createDietitian(
            email: _email.text.trim(),
            fullName: _name.text.trim(),
            phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          );
    } on Exception catch (e, s) {
      debugLog('admin: create dietitian failed: $e\n$s');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = adminFailureText(e, l10n);
        });
      }
      return;
    }
    container
      ..invalidate(dietitiansProvider)
      ..invalidate(adminOverviewProvider);
    if (mounted) setState(() => _busy = false);
    if (closeIfShowing(nav, route, created)) return;
    // Swiped away meanwhile: the account exists, and its password must
    // still be shown, once.
    if (nav.mounted) {
      await showTemporaryPassword(
        nav.context,
        name: created.summary.fullName,
        email: created.summary.email,
        password: created.temporaryPassword,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: InkSheetScaffold(
        title: l10n.adminNewDietitianTitle,
        subtitle: l10n.adminNewDietitianLead,
        primary: ListenableBuilder(
          listenable: Listenable.merge([_name, _email]),
          builder: (context, _) => InkButton(
            label: l10n.adminCreateAccount,
            expand: true,
            busy: _busy,
            onPressed:
                _name.text.trim().isNotEmpty && _email.text.trim().isNotEmpty
                ? _submit
                : null,
          ),
        ),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  AuthNotice(_error!),
                  const SizedBox(height: InkSpace.s4),
                ],
                InkField(
                  label: l10n.adminFullName,
                  controller: _name,
                  required: true,
                  autofocus:
                      true, // focus-ok: a sheet the user opened to type this
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) =>
                      v.trim().length > 120 ? l10n.fieldTooLong : null,
                ),
                const SizedBox(height: InkSpace.s4),
                InkField(
                  label: l10n.emailLabel,
                  controller: _email,
                  required: true,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.none,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.email],
                  validator: (v) =>
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
                      ? null
                      : l10n.emailInvalid,
                ),
                const SizedBox(height: InkSpace.s4),
                InkField(
                  label: l10n.labelPhone,
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: (v) => switch (v.trim()) {
                    '' => null,
                    final p when p.length > 40 => l10n.fieldTooLong,
                    final p when !_isPhoneNumber(p) => l10n.adminPhoneInvalid,
                    _ => null,
                  },
                  onSubmitted: (_) => _submit(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether [text] is a phone number as the backend accepts one: digits
/// (Arabic-Indic too), spaces and `+ - ( ) .`, 3 to 40 characters, at
/// least 3 of them digits. One number only: no second number, no
/// extension.
bool _isPhoneNumber(String text) {
  final t = asciiDigits(text.trim());
  return RegExp(r'^[0-9\s+\-().]{3,40}$').hasMatch(t) &&
      RegExp('[0-9]').allMatches(t).length >= 3;
}

/// The temporary password, once. It is not stored anywhere in the app:
/// closing this sheet is the last time it can be read, so only its button
/// closes it. A swipe or a tap outside would lose the only copy: unlike
/// [showInkSheet], this sheet cannot be dragged away or dismissed (a
/// PopScope stops the back button, not a drag).
Future<void> showTemporaryPassword(
  BuildContext context, {
  required String name,
  required String email,
  required String password,
}) {
  final motion = context.motion;
  final reduce = context.reduceMotion;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    sheetAnimationStyle: AnimationStyle(
      duration: reduce ? Duration.zero : motion.sheet,
      reverseDuration: reduce ? Duration.zero : motion.change,
      curve: motion.spring,
      reverseCurve: motion.easeOut,
    ),
    constraints: BoxConstraints(
      maxWidth: InkSpace.maxContent,
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    builder: (_) =>
        _TemporaryPassword(name: name, email: email, password: password),
  );
}

class _TemporaryPassword extends StatefulWidget {
  const _TemporaryPassword({
    required this.name,
    required this.email,
    required this.password,
  });

  final String name;
  final String email;
  final String password;

  @override
  State<_TemporaryPassword> createState() => _TemporaryPasswordState();
}

class _TemporaryPasswordState extends State<_TemporaryPassword> {
  /// null until a copy is tried; false when the clipboard refused.
  bool? _copied;

  /// The copy does not linger: cleared after a minute if still there,
  /// whether or not this sheet is still open.
  static const _clipboardLife = Duration(minutes: 1);
  static Timer? _clear;

  void _scheduleClear() {
    _clear?.cancel();
    final pw = widget.password;
    // Touches no state of this sheet, which may be closed by then.
    _clear = Timer(_clipboardLife, () => unawaited(_clearIfStill(pw)));
  }

  static Future<void> _clearIfStill(String pw) async {
    try {
      final now = await Clipboard.getData(Clipboard.kTextPlain);
      if (now?.text == pw) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } on PlatformException catch (e) {
      // Nobody is left to tell; the copy stays until overwritten.
      debugLog('admin: clearing the copied password failed: $e');
    }
  }

  /// [_copy] says its own failure on the button.
  void _onCopy() => unawaited(_copy());

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.password));
    } on PlatformException catch (e) {
      debugLog('admin: copying the password failed: $e');
      if (mounted) setState(() => _copied = false);
      return;
    }
    _scheduleClear();
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final l10n = AppLocalizations.of(context);
    return PopScope(
      // The back button must not lose the only copy by accident.
      canPop: false,
      child: InkSheetScaffold(
        title: l10n.adminTempPasswordTitle,
        subtitle: l10n.adminTempPasswordLead(widget.name),
        primary: InkButton(
          label: l10n.adminTempPasswordDone,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
        children: [
          InkTile.card(
            tone: InkTileTone.sunken,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Format.ltr(widget.email),
                  style: t.caption.copyWith(color: c.inkMuted),
                ),
                const SizedBox(height: InkSpace.s2),
                SelectableText(
                  widget.password,
                  textDirection: TextDirection.ltr,
                  style: t.number.copyWith(letterSpacing: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: InkSpace.s3),
          Semantics(
            liveRegion: true,
            child: InkButton.secondary(
              label: switch (_copied) {
                true => l10n.adminCopied,
                false => l10n.adminCopyFailed,
                null => l10n.adminCopy,
              },
              icon: _copied ?? false ? InkIcons.check : InkIcons.copy,
              onPressed: _onCopy,
            ),
          ),
        ],
      ),
    );
  }
}

/// Activate or renew: pick an active package. Renewing a running
/// subscription extends it from its current end.
Future<Subscription?> showActivateSheet(
  BuildContext context,
  DietitianSummary d,
) => showInkSheet<Subscription>(
  context,
  builder: (_) => _ActivateSheet(dietitian: d),
);

class _ActivateSheet extends ConsumerStatefulWidget {
  const _ActivateSheet({required this.dietitian});

  final DietitianSummary dietitian;

  @override
  ConsumerState<_ActivateSheet> createState() => _ActivateSheetState();
}

class _ActivateSheetState extends ConsumerState<_ActivateSheet> {
  String? _packageId;
  bool _busy = false;
  String? _error;

  /// [_activate] says its own failures in the sheet.
  void _submit() => unawaited(_activate());

  Future<void> _activate() async {
    final l10n = AppLocalizations.of(context);
    final id = _packageId;
    if (id == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    final route = ModalRoute.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // The sheet may be swiped away while this runs; the reloads must
    // happen anyway.
    final container = ProviderScope.containerOf(context, listen: false);
    final Subscription s;
    try {
      s = await container
          .read(adminServiceProvider)
          .activate(widget.dietitian.id, id);
    } on Exception catch (e, st) {
      debugLog('admin: activate failed: $e\n$st');
      // Deactivated since the sheet opened: offer what is active now.
      if (e case AdminFailure(code: AdminFailureCode.packageInactive)) {
        container.invalidate(packagesProvider);
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _error = adminFailureText(e, l10n);
        });
      }
      return;
    }
    // Activated. A list that then fails to reload must not read as a
    // failed activation: trying again would sell a second period.
    container.invalidate(dietitianHistoryProvider(widget.dietitian.id));
    try {
      await container.read(dietitiansProvider.notifier).refresh();
    } on Exception catch (e, st) {
      debugLog('admin: list reload after activate failed: $e\n$st');
    }
    if (mounted) setState(() => _busy = false);
    if (!closeIfShowing(nav, route, s)) {
      // Swiped away meanwhile: nobody awaits the sheet's answer any more.
      showAdminMessage(
        messenger,
        l10n.adminSubscriptionActivated(
          widget.dietitian.fullName,
          l10n.dayMonthYear(s.endsAt),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = widget.dietitian;
    final now = DateTime.now();
    // Extends from the current end only when there is one to extend: the
    // row may be older than an end that has passed since, and the server
    // then starts today.
    final end =
        (d.standing == Standing.active || d.standing == Standing.expiring)
        ? d.endsAt
        : null;
    final currentEnd = end != null && end.isAfter(now) ? end : null;
    final packages = ref.watch(packagesProvider);
    final active = [
      for (final p in packages.valueOrNull ?? const <Package>[])
        if (p.active) p,
    ];
    final chosen = active.where((p) => p.id == _packageId).firstOrNull;
    final from = currentEnd ?? now;
    final until = chosen == null
        ? null
        : l10n.dayMonthYear(from.add(Duration(days: chosen.durationDays)));
    return PopScope(
      canPop: !_busy,
      child: InkSheetScaffold(
        title: currentEnd != null ? l10n.adminRenewTitle : l10n.adminActivate,
        subtitle: currentEnd != null
            ? l10n.adminRenewLead(l10n.dayMonthYear(currentEnd))
            : l10n.adminActivateLead,
        primary: InkButton(
          label: until == null
              ? l10n.adminChoosePackage
              : l10n.adminActivateUntil(until),
          expand: true,
          busy: _busy,
          onPressed: chosen == null ? null : _submit,
        ),
        children: [
          if (_error != null) ...[
            AuthNotice(_error!),
            const SizedBox(height: InkSpace.s4),
          ],
          switch (packages) {
            AsyncError(:final error) when !packages.hasValue => InkErrorInline(
              title: l10n.adminPackagesLoadFailed,
              error: error,
              onRetry: () => ref.invalidate(packagesProvider),
            ),
            _ when !packages.hasValue => const Skeleton(height: 120),
            _ when active.isEmpty => InkEmpty(line: l10n.adminNoActivePackages),
            _ => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in active)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: InkSpace.s2,
                    ),
                    child: InkTile.card(
                      tone: p.id == _packageId
                          ? InkTileTone.selected
                          : InkTileTone.sunken,
                      onTap: () => setState(() => _packageId = p.id),
                      semanticLabel: l10n.joinList([
                        p.name,
                        l10n.days(p.durationDays),
                        if (p.id == _packageId) l10n.adminSelected,
                      ]),
                      child: ExcludeSemantics(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: context.type.bodyStrong),
                                  Text(
                                    '${l10n.days(p.durationDays)} · '
                                    '${Format.ltr(_price(p))}',
                                    style: context.type.caption,
                                  ),
                                ],
                              ),
                            ),
                            if (p.id == _packageId)
                              InkIcon(
                                InkIcons.check,
                                color: context.ink.onSelected,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          },
        ],
      ),
    );
  }

  static String _price(Package p) =>
      '${Format.num(p.price, places: 2)} ${p.currency}';
}
