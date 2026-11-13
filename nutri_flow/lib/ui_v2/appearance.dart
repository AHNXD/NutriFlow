import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme/ink_palettes.dart';

/// How the app looks: the colour identity. The root MaterialApp watches
/// this, so a change re-themes every screen at once.
@immutable
class Appearance {
  const Appearance({this.palette = InkPalette.ocean});

  /// TEMPORARY: three candidate identities while one is chosen.
  final InkPalette palette;

  Appearance copyWith({InkPalette? palette}) =>
      Appearance(palette: palette ?? this.palette);

  @override
  bool operator ==(Object other) =>
      other is Appearance && other.palette == palette;

  @override
  int get hashCode => palette.hashCode;
}

final appearanceProvider = NotifierProvider<AppearanceNotifier, Appearance>(
  AppearanceNotifier.new,
);

class AppearanceNotifier extends Notifier<Appearance> {
  @override
  Appearance build() => const Appearance();

  // TEMPORARY: palette switching exists only until one palette is chosen.
  void setPalette(InkPalette palette) =>
      state = state.copyWith(palette: palette);
}
