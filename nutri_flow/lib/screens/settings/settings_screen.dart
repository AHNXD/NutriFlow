import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/dietitian_profile.dart';
import '../../providers/dietitian_profile_providers.dart';
import '../../providers/session_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';

/// The dietitian's profile: the clinic logo and the name that appear on the
/// cover page of every exported PDF.
///
/// Page pattern: Settings (a root destination: header, one section edited in
/// place, its save action under it).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(dietitianProfileProvider);
    return AppPage(
      size: ContentSize.form,
      header: const PageHeader(
        // Matches the destination's label in the rail and the bottom bar.
        title: 'الإعدادات',
        subtitle: 'الاسم والشعار اللذان يظهران على غلاف كل خطة PDF.',
      ),
      slivers: [
        const SliverToBoxAdapter(
          child: SectionHeader(title: 'الملف الشخصي', top: 0),
        ),
        SliverToBoxAdapter(
          child: profile.when(
            skipLoadingOnRefresh: true,
            loading: () => const DelayedReveal(child: _ProfileSkeleton()),
            error: (error, _) => Panel(
              children: [
                ErrorMessage(
                  error: error,
                  onRetry: () => ref.invalidate(dietitianProfileProvider),
                ),
              ],
            ),
            data: (p) => _ProfileForm(initial: p),
          ),
        ),
        const SliverToBoxAdapter(child: SectionHeader(title: 'الحساب')),
        const SliverToBoxAdapter(child: _AccountPanel()),
      ],
    );
  }
}

/// Who is signed in, and signing out (revokes the session on the server
/// and forgets it on this device; the gate then shows sign-in).
class _AccountPanel extends ConsumerWidget {
  const _AccountPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(currentAccountProvider);
    final theme = Theme.of(context);
    return Panel(
      children: [
        if (account != null) ...[
          Text(account.fullName, style: theme.textTheme.titleMedium),
          Text(account.email, style: theme.textTheme.bodyMedium),
          SizedBox(height: context.metrics.s3),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(
            label: 'تسجيل الخروج',
            icon: Icons.logout,
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ),
      ],
    );
  }
}

/// The profile section once loaded. Seeded once from the stored profile;
/// later reloads of the provider (after a save) do not overwrite edits.
class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.initial});

  final DietitianProfile? initial;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late String? _logoUrl = widget.initial?.logoUrl;
  Uint8List? _pickedLogo;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() => _pickedLogo = bytes);
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final notifier = ref.read(dietitianProfileProvider.notifier);
    await runWithFeedback(context, success: 'حُفظ الملف الشخصي.', () async {
      var logoUrl = _logoUrl;
      if (_pickedLogo != null) {
        logoUrl = await notifier.uploadLogo(_pickedLogo!);
      }
      final name = _name.text.trim();
      await notifier.save(name: name.isEmpty ? null : name, logoUrl: logoUrl);
    });
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.all(m.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: m.s6,
                children: [
                  _LogoPicker(
                    bytes: _pickedLogo,
                    url: _logoUrl,
                    onPick: _pickLogo,
                    onClear: () => setState(() {
                      _pickedLogo = null;
                      _logoUrl = null;
                    }),
                  ),
                  AppTextField(
                    label: 'اسم الأخصائي/ة أو العيادة',
                    controller: _name,
                    hint: 'مثال: د. لينا مراد — عيادة التغذية',
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: m.s4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            label: UiStrings.saveChanges,
            busy: _saving,
            onPressed: _save,
          ),
        ),
      ],
    );
  }
}

/// The clinic logo: the tile opens the picker; change and remove sit beside
/// it, as for a meal's photo.
class _LogoPicker extends StatelessWidget {
  const _LogoPicker({
    required this.bytes,
    required this.url,
    required this.onPick,
    required this.onClear,
  });

  final Uint8List? bytes;
  final String? url;
  final VoidCallback onPick;
  final VoidCallback onClear;

  bool get _has => bytes != null || (url != null && url!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final pickLabel = _has ? 'تغيير الشعار' : 'اختيار شعار';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('شعار العيادة', optional: true),
        Row(
          children: [
            // The button beside it carries the same action for screen
            // readers, so the tile is not announced twice.
            _LogoTile(bytes: bytes, url: url, onTap: onPick),
            SizedBox(width: m.s4),
            Expanded(
              child: Wrap(
                spacing: m.s2,
                runSpacing: m.s2,
                children: [
                  AppButton.secondary(label: pickLabel, onPressed: onPick),
                  if (_has)
                    AppButton.ghost(label: 'إزالة الشعار', onPressed: onClear),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A square showing the logo whole (never cropped), or a placeholder.
class _LogoTile extends StatelessWidget {
  const _LogoTile({
    required this.bytes,
    required this.url,
    required this.onTap,
  });

  final Uint8List? bytes;
  final String? url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final placeholder = Center(
      child: Icon(
        Icons.add_photo_alternate_outlined,
        size: m.iconMedium + m.s1,
        color: p.inkMuted,
      ),
    );
    final Widget image = bytes != null
        ? Image.memory(bytes!, fit: BoxFit.contain)
        : url != null && url!.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url!,
            fit: BoxFit.contain,
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          )
        : placeholder;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: m.thumb * 2,
        child: Material(
          color: p.sunken,
          shape: RoundedRectangleBorder(
            borderRadius: m.controlRadius,
            side: BorderSide(color: p.hairline, width: m.hairlineWidth),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsetsDirectional.all(m.s2),
              child: image,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shaped like the loaded section: a logo square, a label and a field.
class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Semantics(
      label: UiStrings.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Panel(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.all(m.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: m.s3,
                children: [
                  SkeletonBar(widthFactor: 0.3, height: m.s3),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox.square(
                      dimension: m.thumb * 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.sunken,
                          borderRadius: m.controlRadius,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: m.s3),
                  SkeletonBar(widthFactor: 0.45, height: m.s3),
                  SkeletonBar(height: m.controlHeight),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
