import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';
import 'package:nutri_flow/widgets/states.dart';

/// The clinic's name and logo, as printed on every PDF. Shared by Settings
/// and onboarding. Holds the edits; the caller places [ProfileFormState.save]
/// on its primary button.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, this.autofocus = false, this.onChanged});

  final bool autofocus;
  final VoidCallback? onChanged;

  @override
  ConsumerState<ProfileForm> createState() => ProfileFormState();
}

class ProfileFormState extends ConsumerState<ProfileForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  Uint8List? _picked;
  String? _logoUrl;
  bool _loaded = false;
  bool _cleared = false;

  bool get hasName => _name.text.trim().isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    super.dispose();
  }

  /// Picks a logo from the gallery. A refused permission or an unreadable
  /// file is said in a snackbar; it never fails silently.
  Future<void> _pick() async {
    final l10n = inkL10n(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final Uint8List bytes;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 95,
      );
      if (picked == null) return;
      bytes = await picked.readAsBytes();
    } on Exception catch (e) {
      debugLog('ProfileForm._pick: $e');
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.widgetsProfilePhotosFailed)),
        );
      return;
    }
    if (!mounted) return;
    setState(() {
      _picked = bytes;
      _cleared = false;
    });
    widget.onChanged?.call();
  }

  String? _v(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// The same rule as the database's check on dietitian_profile.email.
  String? validateEmail() {
    final e = _email.text.trim();
    return e.isEmpty || _emailShape.hasMatch(e)
        ? null
        : inkL10n(context).widgetsProfileEmailInvalid;
  }

  /// Uploads a new logo (if any), then saves name, logo and contact.
  /// Returns success.
  Future<bool> save() async {
    if (validateEmail() != null) {
      setState(() {});
      return false;
    }
    final l10n = inkL10n(context);
    final n = ref.read(dietitianProfileProvider.notifier);
    return await runInk(
      context,
      () async {
        var url = _cleared ? null : _logoUrl;
        if (_picked != null) url = await n.uploadLogo(_picked!);
        final name = _name.text.trim();
        await n.saveWithContact(
          name: name.isEmpty ? null : name,
          logoUrl: url,
          phone: _v(_phone),
          email: _v(_email),
          address: _v(_address),
        );
        _picked = null;
        _logoUrl = url;
      },
      success: l10n.widgetsProfileSaved,
      failure: l10n.failedSave,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    final profile = ref.watch(dietitianProfileProvider);
    if (!_loaded && profile.hasValue) {
      _loaded = true;
      _name.text = profile.value?.name ?? '';
      _phone.text = profile.value?.phone ?? '';
      _email.text = profile.value?.email ?? '';
      _address.text = profile.value?.address ?? '';
      _logoUrl = profile.value?.logoUrl;
    }
    if (profile.hasError && !profile.hasValue) {
      return InkErrorInline(
        title: l10n.widgetsProfileLoadFailed,
        error: profile.error!,
        onRetry: () => ref.invalidate(dietitianProfileProvider),
      );
    }
    // Until the saved profile arrives the fields stay closed: anything
    // typed now would be overwritten when it lands.
    if (!profile.hasValue) return const DelayedReveal(child: _FormSkeleton());
    final hasLogo = !_cleared && (_picked != null || _logoUrl != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(
              image: true,
              label: hasLogo
                  ? l10n.widgetsProfileLogo
                  : l10n.widgetsProfileNoLogo,
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: c.brand,
                  borderRadius: InkSpace.cardRadius,
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: hasLogo
                    ? ColoredBox(
                        color: c.surface,
                        child: _picked != null
                            ? Image.memory(
                                _picked!,
                                fit: BoxFit.contain,
                                width: 88,
                                height: 88,
                              )
                            : Image.network(
                                _logoUrl!,
                                fit: BoxFit.contain,
                                width: 88,
                                height: 88,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                      )
                    : Text(
                        Format.initial(_name.text),
                        style: t.title.copyWith(color: c.onBrandAccent),
                      ),
              ),
            ),
            const SizedBox(width: InkSpace.s4),
            Expanded(
              child: Wrap(
                spacing: InkSpace.s2,
                runSpacing: InkSpace.s2,
                children: [
                  InkButton.secondary(
                    label: hasLogo
                        ? l10n.widgetsProfileChangeLogo
                        : l10n.widgetsProfileAddLogo,
                    icon: InkIcons.upload,
                    compact: true,
                    onPressed: () => unawaited(_pick()),
                  ),
                  if (hasLogo)
                    InkButton.ghost(
                      label: l10n.actionRemove,
                      compact: true,
                      onPressed: () {
                        setState(() {
                          _picked = null;
                          _cleared = true;
                        });
                        widget.onChanged?.call();
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: InkSpace.s5),
        InkField(
          label: l10n.widgetsProfileNameLabel,
          controller: _name,
          autofocus: widget.autofocus,
          hint: l10n.widgetsProfileNameHint,
          helper: l10n.widgetsProfileNameHelper,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) {
            setState(() {});
            widget.onChanged?.call();
          },
        ),
        const SizedBox(height: InkSpace.s5),
        Text(
          l10n.widgetsProfileContactSection,
          style: t.captionStrong.copyWith(color: c.inkMuted),
        ),
        const SizedBox(height: InkSpace.s3),
        InkField(
          label: l10n.labelPhone,
          controller: _phone,
          keyboardType: TextInputType.phone,
          onChanged: (_) => widget.onChanged?.call(),
          validator: (v) =>
              v.trim().length > 40 ? l10n.widgetsProfilePhoneTooLong : null,
        ),
        const SizedBox(height: InkSpace.s4),
        InkField(
          label: l10n.emailLabel,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          onChanged: (_) {
            setState(() {});
            widget.onChanged?.call();
          },
          validator: (_) => validateEmail(),
        ),
        const SizedBox(height: InkSpace.s4),
        InkField(
          label: l10n.widgetsProfileAddress,
          controller: _address,
          onChanged: (_) => widget.onChanged?.call(),
          validator: (v) =>
              v.trim().length > 300 ? l10n.widgetsProfileAddressTooLong : null,
        ),
      ],
    );
  }
}

/// The form's shape while the saved profile loads: logo, name, contact.
class _FormSkeleton extends StatelessWidget {
  const _FormSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Skeleton(width: 88, height: 88, radius: InkSpace.cardRadius),
            SizedBox(width: InkSpace.s4),
            Expanded(child: Skeleton(height: 36, radius: InkSpace.pillRadius)),
          ],
        ),
        SizedBox(height: InkSpace.s5),
        Skeleton(width: 120, height: 12),
        SizedBox(height: InkSpace.s2),
        Skeleton(height: 52),
        SizedBox(height: InkSpace.s5),
        Skeleton(height: 52),
        SizedBox(height: InkSpace.s4),
        Skeleton(height: 52),
      ],
    );
  }
}
