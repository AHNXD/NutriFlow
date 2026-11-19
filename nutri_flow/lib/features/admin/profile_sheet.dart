import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/repositories/admin_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/gallery_picker.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/profile_card.dart';
import 'package:nutri_flow/widgets/sheets.dart';

/// Edits [dietitian]'s clinic profile: every field the PDF prints, the
/// logo and the photo. Returns the saved profile, or null when dismissed.
/// Only the admin can do this; the dietitian sees it read only.
Future<DietitianProfile?> showEditProfileSheet(
  BuildContext context, {
  required DietitianSummary dietitian,
  required DietitianProfile? profile,
}) => showInkSheet<DietitianProfile>(
  context,
  fullHeight: true,
  builder: (_) => _EditProfileSheet(dietitian: dietitian, profile: profile),
);

/// The same shape as the database's check on dietitian_profile.email.
final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.dietitian, required this.profile});

  final DietitianSummary dietitian;
  final DietitianProfile? profile;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile?.name);
  late final _clinic = TextEditingController(text: widget.profile?.clinicName);
  late final _phone = TextEditingController(text: widget.profile?.phone);
  late final _email = TextEditingController(text: widget.profile?.email);
  late final _address = TextEditingController(text: widget.profile?.address);

  /// The saved image URLs (null once removed) and a picked image waiting
  /// to be uploaded on save.
  late String? _logoUrl = widget.profile?.logoUrl;
  late String? _photoUrl = widget.profile?.photoUrl;
  Uint8List? _logoBytes;
  Uint8List? _photoBytes;

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _clinic.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    super.dispose();
  }

  /// For the image buttons: [_pick] says its own failures in the sheet.
  void _onPick(ProfileImageKind kind) => unawaited(_pick(kind));

  /// Picks an image from the gallery. A refused permission, an unreadable
  /// file or bytes that are not an image are said above the form, and
  /// nothing is kept to upload.
  Future<void> _pick(ProfileImageKind kind) async {
    final l10n = AppLocalizations.of(context);
    final pick = ref.read(galleryPickerProvider);
    final Uint8List? bytes;
    try {
      bytes = await pick();
    } on Exception catch (e, s) {
      debugLog('admin: profile image pick failed: $e\n$s');
      if (mounted) setState(() => _error = l10n.widgetsProfilePhotosFailed);
      return;
    }
    if (bytes == null || !mounted) return;
    // Refused at once: it could not even be shown. The size is checked on
    // save, after compression (see AdminService.uploadProfileImage).
    if (imageContentType(bytes) == null) {
      setState(() => _error = l10n.widgetsErrorNotAnImage);
      return;
    }
    setState(() {
      _error = null;
      switch (kind) {
        case ProfileImageKind.logo:
          _logoBytes = bytes;
        case ProfileImageKind.photo:
          _photoBytes = bytes;
      }
    });
  }

  void _remove(ProfileImageKind kind) => setState(() {
    switch (kind) {
      case ProfileImageKind.logo:
        _logoBytes = null;
        _logoUrl = null;
      case ProfileImageKind.photo:
        _photoBytes = null;
        _photoUrl = null;
    }
  });

  String? _v(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  /// For the save button: [_save] says its own failures in the sheet.
  void _submit() => unawaited(_save());

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // The sheet can be swiped away while this runs; what follows must not
    // depend on it.
    final nav = Navigator.of(context);
    final route = ModalRoute.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final service = container.read(adminServiceProvider);
    final id = widget.dietitian.id;
    final DietitianProfile saved;
    try {
      // Each image that went up is kept as uploaded: a later failure
      // (the other image refused, the row not saved) and a second try
      // then do not send it again.
      if (_logoBytes case final logo?) {
        _logoUrl = await service.uploadProfileImage(
          id,
          logo,
          ProfileImageKind.logo,
        );
        _logoBytes = null;
      }
      if (_photoBytes case final photo?) {
        _photoUrl = await service.uploadProfileImage(
          id,
          photo,
          ProfileImageKind.photo,
        );
        _photoBytes = null;
      }
      saved = await service.saveProfile(
        DietitianProfile(
          id: widget.profile?.id ?? '',
          ownerId: id,
          name: _v(_name),
          clinicName: _v(_clinic),
          logoUrl: _logoUrl,
          photoUrl: _photoUrl,
          phone: _v(_phone),
          email: _v(_email),
          address: _v(_address),
        ),
      );
    } on Exception catch (e, s) {
      debugLog('admin: save profile failed: $e\n$s');
      final text = adminFailureText(e, l10n);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = text;
        });
      } else {
        // Swiped away meanwhile: the failure must still be said, or the
        // admin takes the closed sheet for a save.
        showAdminMessage(messenger, text);
      }
      return;
    }
    container.invalidate(dietitianProfileAdminProvider(id));
    if (mounted) setState(() => _busy = false);
    if (!closeIfShowing(nav, route, saved)) {
      // Swiped away meanwhile: nobody awaits the sheet's answer any more.
      showAdminMessage(messenger, l10n.widgetsProfileSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    return PopScope(
      canPop: !_busy,
      child: InkSheetScaffold(
        title: l10n.adminProfileEditTitle,
        subtitle: l10n.adminProfileEditLead(widget.dietitian.fullName),
        primary: InkButton(
          label: l10n.actionSave,
          expand: true,
          busy: _busy,
          onPressed: _submit,
        ),
        children: [
          if (_error case final error?) ...[
            AuthNotice(error),
            const SizedBox(height: InkSpace.s4),
          ],
          ListenableBuilder(
            // The previews' initial follows the name being typed.
            listenable: Listenable.merge([_name, _clinic]),
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ImageField(
                  title: l10n.widgetsProfileLogo,
                  image: ProfileImage(
                    bytes: _logoBytes,
                    url: _logoUrl,
                    label: _logoBytes == null && _logoUrl == null
                        ? l10n.widgetsProfileNoLogo
                        : l10n.widgetsProfileLogo,
                    fallbackName: _clinic.text.isEmpty
                        ? _name.text
                        : _clinic.text,
                  ),
                  has: _logoBytes != null || _logoUrl != null,
                  addLabel: l10n.widgetsProfileAddLogo,
                  changeLabel: l10n.widgetsProfileChangeLogo,
                  removeLabel: l10n.adminProfileRemoveLogo,
                  onPick: _busy ? null : () => _onPick(ProfileImageKind.logo),
                  onRemove: _busy ? null : () => _remove(ProfileImageKind.logo),
                ),
                const SizedBox(height: InkSpace.s4),
                _ImageField(
                  title: l10n.profilePhoto,
                  image: ProfileImage(
                    bytes: _photoBytes,
                    url: _photoUrl,
                    round: true,
                    label: _photoBytes == null && _photoUrl == null
                        ? l10n.profileNoPhoto
                        : l10n.profilePhoto,
                    fallbackName: _name.text,
                  ),
                  has: _photoBytes != null || _photoUrl != null,
                  addLabel: l10n.profileAddPhoto,
                  changeLabel: l10n.profileChangePhoto,
                  removeLabel: l10n.adminProfileRemovePhoto,
                  onPick: _busy ? null : () => _onPick(ProfileImageKind.photo),
                  onRemove: _busy
                      ? null
                      : () => _remove(ProfileImageKind.photo),
                ),
              ],
            ),
          ),
          const SizedBox(height: InkSpace.s5),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkField(
                  label: l10n.labelDietitianName,
                  controller: _name,
                  helper: l10n.adminProfileNameHelper,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) =>
                      v.trim().length > 200 ? l10n.fieldTooLong : null,
                ),
                const SizedBox(height: InkSpace.s4),
                InkField(
                  label: l10n.profileClinicNameLabel,
                  controller: _clinic,
                  helper: l10n.adminProfileClinicHelper,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.organizationName],
                  validator: (v) =>
                      v.trim().length > 200 ? l10n.fieldTooLong : null,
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
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: (v) => v.trim().length > 40
                      ? l10n.widgetsProfilePhoneTooLong
                      : null,
                ),
                const SizedBox(height: InkSpace.s4),
                InkField(
                  label: l10n.emailLabel,
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.none,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.email],
                  validator: (v) =>
                      v.trim().isEmpty ||
                          (v.trim().length <= 254 &&
                              _emailShape.hasMatch(v.trim()))
                      ? null
                      : l10n.widgetsProfileEmailInvalid,
                ),
                const SizedBox(height: InkSpace.s4),
                InkField(
                  label: l10n.widgetsProfileAddress,
                  controller: _address,
                  minLines: 2,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  keyboardType: TextInputType.multiline,
                  autofillHints: const [AutofillHints.fullStreetAddress],
                  validator: (v) => v.trim().length > 300
                      ? l10n.widgetsProfileAddressTooLong
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One image of the profile: its preview, then add or change, and remove.
class _ImageField extends StatelessWidget {
  const _ImageField({
    required this.title,
    required this.image,
    required this.has,
    required this.addLabel,
    required this.changeLabel,
    required this.removeLabel,
    required this.onPick,
    required this.onRemove,
  });

  final String title;
  final Widget image;
  final bool has;
  final String addLabel;
  final String changeLabel;
  final String removeLabel;
  final VoidCallback? onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        Row(
          children: [
            image,
            const SizedBox(width: InkSpace.s4),
            Expanded(
              child: Wrap(
                spacing: InkSpace.s2,
                runSpacing: InkSpace.s2,
                children: [
                  InkButton.secondary(
                    label: has ? changeLabel : addLabel,
                    icon: InkIcons.upload,
                    compact: true,
                    onPressed: onPick,
                  ),
                  if (has)
                    InkButton.ghost(
                      label: removeLabel,
                      compact: true,
                      onPressed: onRemove,
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
