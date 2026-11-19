import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';
import 'package:nutri_flow/widgets/states.dart';

/// The size of the logo and photo in a profile card.
const double profileImageSize = 72;

/// The clinic profile as every PDF prints it: logo, photo, name, clinic
/// name and contact. Read only: the dietitian sees it in Settings (with
/// [note] saying who manages it), the admin above their Edit button. A
/// value not set yet reads as a muted dash.
class ProfileCard extends StatelessWidget {
  const ProfileCard({required this.profile, super.key, this.note});

  /// Null when none was set up yet: every value reads as not set.
  final DietitianProfile? profile;

  /// A short line under the details, e.g. who manages them.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    final p = profile;
    final initialOf = p?.clinicName ?? p?.name ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: InkSpace.s4,
          runSpacing: InkSpace.s3,
          children: [
            ProfileImage(
              url: p?.logoUrl,
              label: p?.logoUrl == null
                  ? l10n.widgetsProfileNoLogo
                  : l10n.widgetsProfileLogo,
              fallbackName: initialOf,
            ),
            ProfileImage(
              url: p?.photoUrl,
              round: true,
              label: p?.photoUrl == null
                  ? l10n.profileNoPhoto
                  : l10n.profilePhoto,
              fallbackName: p?.name ?? '',
            ),
          ],
        ),
        const SizedBox(height: InkSpace.s4),
        _Detail(label: l10n.labelDietitianName, value: p?.name),
        _Detail(label: l10n.profileClinicNameLabel, value: p?.clinicName),
        _Detail(label: l10n.labelPhone, value: p?.phone, latin: true),
        _Detail(label: l10n.emailLabel, value: p?.email, latin: true),
        _Detail(label: l10n.widgetsProfileAddress, value: p?.address),
        if (note case final note?) ...[
          const SizedBox(height: InkSpace.s2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkIcon(InkIcons.lock, color: c.inkMuted, size: 16),
              const SizedBox(width: InkSpace.s2),
              Expanded(
                child: Text(note, style: t.caption.copyWith(color: c.inkMuted)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One labelled value; a muted dash (read as "not set") when empty.
class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value, this.latin = false});

  final String label;
  final String? value;

  /// Phone numbers and emails read left to right.
  final bool latin;

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    final v = value?.trim() ?? '';
    final shown = v.isEmpty ? null : (latin ? Format.ltr(v) : v);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s3),
      child: MergeSemantics(
        child: Semantics(
          label: shown == null ? '$label, ${l10n.profileNotSet}' : null,
          child: ExcludeSemantics(
            excluding: shown == null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.caption.copyWith(color: c.inkMuted)),
                Text(
                  shown ?? '—',
                  style: shown == null
                      ? t.body.copyWith(color: c.inkMuted)
                      : t.body,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A logo (square) or photo ([round]): the picked [bytes], else the saved
/// [url], else the initial of [fallbackName]. An image that does not load
/// shows the initial too.
class ProfileImage extends StatelessWidget {
  const ProfileImage({
    required this.label,
    required this.fallbackName,
    super.key,
    this.url,
    this.bytes,
    this.round = false,
  });

  final String? url;
  final Uint8List? bytes;
  final bool round;

  /// What a screen reader says for it.
  final String label;
  final String fallbackName;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final fallback = ColoredBox(
      color: round ? c.sunken : c.brand,
      child: Center(
        child: Text(
          Format.initial(fallbackName),
          style: t.title.copyWith(color: round ? c.ink : c.onBrandAccent),
        ),
      ),
    );
    final image = switch ((bytes, url)) {
      (final b?, _) => Image.memory(
        b,
        fit: round ? BoxFit.cover : BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      ),
      (null, final u?) => Image.network(
        u,
        fit: round ? BoxFit.cover : BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      ),
      _ => fallback,
    };
    return Semantics(
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: profileImageSize,
          height: profileImageSize,
          clipBehavior: Clip.antiAlias,
          decoration: round
              ? BoxDecoration(color: c.surface, shape: BoxShape.circle)
              : BoxDecoration(
                  color: c.surface,
                  borderRadius: InkSpace.cardRadius,
                  border: Border.all(color: c.hairline),
                ),
          child: image,
        ),
      ),
    );
  }
}

/// The card's shape while the profile loads.
class ProfileCardSkeleton extends StatelessWidget {
  const ProfileCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Skeleton(
              width: profileImageSize,
              height: profileImageSize,
              radius: InkSpace.cardRadius,
            ),
            SizedBox(width: InkSpace.s4),
            Skeleton(
              width: profileImageSize,
              height: profileImageSize,
              radius: InkSpace.pillRadius,
            ),
          ],
        ),
        SizedBox(height: InkSpace.s4),
        Skeleton(width: 120, height: 12),
        SizedBox(height: InkSpace.s2),
        Skeleton(height: 18),
        SizedBox(height: InkSpace.s4),
        Skeleton(width: 120, height: 12),
        SizedBox(height: InkSpace.s2),
        Skeleton(height: 18),
        SizedBox(height: InkSpace.s4),
        Skeleton(width: 120, height: 12),
        SizedBox(height: InkSpace.s2),
        Skeleton(height: 18),
      ],
    );
  }
}
