import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../providers/dietitian_profile_providers.dart';
import '../../components/buttons.dart';
import '../../components/controls.dart';
import '../../components/states.dart';
import '../../icons/ink_icons.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';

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
  Uint8List? _picked;
  String? _logoUrl;
  bool _loaded = false;
  bool _cleared = false;

  bool get hasName => _name.text.trim().isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 95,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _picked = bytes;
      _cleared = false;
    });
    widget.onChanged?.call();
  }

  /// Uploads a new logo (if any), then saves. Returns success.
  Future<bool> save() async {
    final n = ref.read(dietitianProfileProvider.notifier);
    return runInk(context, () async {
      var url = _cleared ? null : _logoUrl;
      if (_picked != null) url = await n.uploadLogo(_picked!);
      final name = _name.text.trim();
      await n.save(name: name.isEmpty ? null : name, logoUrl: url);
      _picked = null;
      _logoUrl = url;
    }, success: 'حُفظ ملف العيادة.', failure: 'تعذّر الحفظ.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final profile = ref.watch(dietitianProfileProvider);
    if (!_loaded && profile.hasValue) {
      _loaded = true;
      _name.text = profile.value?.name ?? '';
      _logoUrl = profile.value?.logoUrl;
    }
    if (profile.hasError && !profile.hasValue) {
      return InkErrorInline(
        title: 'تعذّر تحميل ملف العيادة',
        error: profile.error!,
        onRetry: () => ref.invalidate(dietitianProfileProvider),
      );
    }
    final hasLogo = !_cleared && (_picked != null || _logoUrl != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(
              image: true,
              label: hasLogo ? 'شعار العيادة' : 'لا شعار',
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
                            ? Image.memory(_picked!, fit: BoxFit.contain, width: 88, height: 88)
                            : Image.network(
                                _logoUrl!,
                                fit: BoxFit.contain,
                                width: 88,
                                height: 88,
                                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                              ),
                      )
                    : Text(
                        Fmt.initial(_name.text.isEmpty ? 'N' : _name.text),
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
                    label: hasLogo ? 'تغيير الشعار' : 'إضافة شعار',
                    icon: InkIcons.upload,
                    compact: true,
                    onPressed: _pick,
                  ),
                  if (hasLogo)
                    InkButton.ghost(
                      label: 'إزالة',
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
          label: 'اسم الأخصائي أو العيادة',
          controller: _name,
          autofocus: widget.autofocus,
          hint: 'مثال: د. لينا مراد — عيادة التغذية',
          helper: 'يظهر على غلاف كل خطة وفي تذييل صفحاتها.',
          textCapitalization: TextCapitalization.words,
          onChanged: (_) {
            setState(() {});
            widget.onChanged?.call();
          },
        ),
      ],
    );
  }
}
