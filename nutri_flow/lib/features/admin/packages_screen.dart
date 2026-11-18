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
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: List / Index. The packages admins sell. A package that was
/// ever used is deactivated, never deleted.
class PackagesScreen extends ConsumerWidget {
  const PackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final packages = ref.watch(packagesProvider);
    final all = packages.valueOrNull ?? const <Package>[];
    return InkRootPage(
      title: 'الباقات',
      onRefresh: () => ref.refresh(packagesProvider.future),
      actions: [
        InkButton(
          label: 'باقة جديدة',
          icon: InkIcons.plus,
          compact: true,
          onPressed: () => showPackageSheet(context),
        ),
      ],
      slivers: [
        SliverInkWidth(
          sliver: switch (packages) {
            AsyncError(:final error) when !packages.hasValue =>
              SliverToBoxAdapter(
                child: InkErrorInline(
                  title: 'تعذّر تحميل الباقات',
                  error: error,
                  onRetry: () => ref.invalidate(packagesProvider),
                ),
              ),
            _ when !packages.hasValue => const SliverToBoxAdapter(
              child: DelayedReveal(child: Skeleton(height: 200)),
            ),
            _ when all.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'لا باقات بعد.',
                actionLabel: 'أنشئ أول باقة',
                onAction: () => showPackageSheet(context),
              ),
            ),
            _ => SliverList.list(
              children: [
                InkGroup(
                  children: [
                    for (final p in all)
                      InkRow(
                        title: p.name,
                        subtitle: [
                          l10n.days(p.durationDays),
                          Format.ltr(
                            '${Format.num(p.price, places: 2)} ${p.currency}',
                          ),
                          if (p.unlocksEverything) 'كل المزايا',
                          if (!p.active) 'موقوفة',
                        ].join(' · '),
                        titleStyle: p.active
                            ? null
                            : context.type.bodyStrong.copyWith(
                                color: context.ink.inkMuted,
                              ),
                        onTap: () => showPackageSheet(context, package: p),
                      ),
                  ],
                ),
                const SizedBox(height: InkSpace.navClearance),
              ],
            ),
          },
        ),
      ],
    );
  }
}

/// Create or edit a package. Editing offers deactivate / reactivate and
/// delete (refused by the server if the package was ever used).
Future<void> showPackageSheet(BuildContext context, {Package? package}) =>
    showInkSheet<void>(context, builder: (_) => _PackageForm(package: package));

class _PackageForm extends ConsumerStatefulWidget {
  const _PackageForm({this.package});

  final Package? package;

  @override
  ConsumerState<_PackageForm> createState() => _PackageFormState();
}

class _PackageFormState extends ConsumerState<_PackageForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.package?.name);
  late final _days = TextEditingController(
    text: widget.package == null ? '30' : '${widget.package!.durationDays}',
  );
  late final _price = TextEditingController(
    text: widget.package == null
        ? ''
        : Format.num(widget.package!.price, places: 2),
  );
  late final _currency = TextEditingController(
    text: widget.package?.currency ?? 'USD',
  );
  late bool _active = widget.package?.active ?? true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _days.dispose();
    _price.dispose();
    _currency.dispose();
    super.dispose();
  }

  Future<void> _do(Future<void> Function(PackagesNotifier n) action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      await action(ref.read(packagesProvider.notifier));
      nav.pop();
    } on Exception catch (e, s) {
      debugLog('admin: package save failed: $e\n$s');
      if (mounted) setState(() => _error = adminFailureText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final p = widget.package;
    // _do reports every failure itself.
    unawaited(
      _do(
        (n) => n
            .save(
              Package(
                id: p?.id,
                name: _name.text.trim(),
                durationDays: int.parse(asciiDigits(_days.text.trim())),
                price: double.tryParse(asciiDigits(_price.text.trim())) ?? 0,
                currency: _currency.text.trim().toUpperCase(),
                features: p?.features ?? const ['all'],
                active: _active,
              ),
            )
            .then((_) {}),
      ),
    );
  }

  Future<void> _delete() async {
    final p = widget.package!;
    final ok = await confirmInk(
      context,
      title: 'حذف «${p.name}»؟',
      body:
          'تُحذف الباقة نهائيًا. إن كانت استُخدمت في اشتراك فلن تُحذف؛ '
          'أوقفها بدلًا من ذلك.',
      confirmLabel: 'حذف الباقة',
    );
    if (ok && mounted) await _do((n) => n.delete(p.id!));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final editing = widget.package != null;
    return InkSheetScaffold(
      title: editing ? 'تعديل الباقة' : 'باقة جديدة',
      subtitle: 'كل باقة تفتح كل مزايا التطبيق.',
      primary: InkButton(
        label: editing ? 'حفظ' : 'إنشاء الباقة',
        expand: true,
        busy: _busy,
        onPressed: _save,
      ),
      secondary: editing
          ? InkButton.ghost(
              label: 'حذف',
              icon: InkIcons.trash,
              onPressed: _busy ? null : _delete,
            )
          : null,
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
                label: 'الاسم',
                controller: _name,
                required: true,
                autofocus: !editing,
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    v.trim().length > 80 ? l10n.fieldTooLong : null,
              ),
              const SizedBox(height: InkSpace.s4),
              InkField(
                label: 'المدة',
                controller: _days,
                required: true,
                suffix: 'يومًا',
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                // Arabic-Indic and Persian digits too: asciiDigits reads
                // them when the value is parsed.
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]')),
                ],
                validator: (v) {
                  final n = int.tryParse(asciiDigits(v.trim()));
                  return n == null || n < 1 || n > 3660
                      ? l10n.durationInvalid
                      : null;
                },
              ),
              const SizedBox(height: InkSpace.s4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: InkField(
                      label: 'السعر',
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      validator: (v) {
                        if (v.trim().isEmpty) return null;
                        final n = double.tryParse(asciiDigits(v.trim()));
                        if (n == null || !n.isFinite || n < 0) {
                          return l10n.priceInvalid;
                        }
                        // packages.price is numeric(10, 2).
                        return n >= 100000000
                            ? 'السعر أكبر من المسموح (أقل من 100000000).'
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: InkSpace.s3),
                  Expanded(
                    child: InkField(
                      label: 'العملة',
                      controller: _currency,
                      textCapitalization: TextCapitalization.characters,
                      textDirection: TextDirection.ltr,
                      validator: (v) =>
                          RegExp(r'^[A-Za-z]{3}$').hasMatch(v.trim())
                          ? null
                          : l10n.currencyInvalid,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: InkSpace.s2),
              SwitchListTile(
                contentPadding: EdgeInsetsDirectional.zero,
                value: _active,
                onChanged: (v) => setState(() => _active = v),
                title: Text('فعّالة', style: context.type.bodyStrong),
                subtitle: Text(
                  'الموقوفة لا تظهر عند تفعيل اشتراك، وتبقى في سجل من اشتراها.',
                  style: context.type.caption.copyWith(
                    color: context.ink.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
