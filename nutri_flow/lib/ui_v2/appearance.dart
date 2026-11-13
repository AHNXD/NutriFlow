import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/ink_palettes.dart';

/// How the app looks: light/dark mode and the colour identity. The root
/// MaterialApp watches this, so a change re-themes every screen at once.
@immutable
class Appearance {
  const Appearance({
    this.mode = ThemeMode.system,
    this.palette = InkPalette.ocean,
  });

  final ThemeMode mode;

  /// TEMPORARY: three candidate identities while one is chosen.
  final InkPalette palette;

  Appearance copyWith({ThemeMode? mode, InkPalette? palette}) => Appearance(
    mode: mode ?? this.mode,
    palette: palette ?? this.palette,
  );

  @override
  bool operator ==(Object other) =>
      other is Appearance && other.mode == mode && other.palette == palette;

  @override
  int get hashCode => Object.hash(mode, palette);
}

/// Device-local storage for [Appearance]. Read once in `main()` before
/// `runApp`, so the first frame already has the saved look — no flash of
/// the wrong theme on launch.
class AppearanceStore {
  AppearanceStore(this._prefs);

  final SharedPreferences _prefs;

  static const _modeKey = 'appearance.mode.v1';
  static const _paletteKey = 'appearance.palette.v1';

  static Future<AppearanceStore> open() async =>
      AppearanceStore(await SharedPreferences.getInstance());

  /// Unknown or corrupt values fall back explicitly to the defaults.
  Appearance read() => Appearance(
    mode: switch (_prefs.getString(_modeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    },
    palette: InkPalette.parse(_prefs.getString(_paletteKey)),
  );

  Future<void> write(Appearance a) async {
    await _prefs.setString(_modeKey, a.mode.name);
    await _prefs.setString(_paletteKey, a.palette.name);
  }
}

/// The store, when the app has one. Tests that do not care about
/// persistence leave it null and the choice lives for the session.
final appearanceStoreProvider = Provider<AppearanceStore?>((ref) => null);

/// The look the app starts with: what the store read before `runApp`.
final initialAppearanceProvider = Provider<Appearance>(
  (ref) => ref.watch(appearanceStoreProvider)?.read() ?? const Appearance(),
);

final appearanceProvider = NotifierProvider<AppearanceNotifier, Appearance>(
  AppearanceNotifier.new,
);

class AppearanceNotifier extends Notifier<Appearance> {
  @override
  Appearance build() => ref.read(initialAppearanceProvider);

  void setMode(ThemeMode mode) => _set(state.copyWith(mode: mode));

  // TEMPORARY: palette switching exists only until one palette is chosen.
  void setPalette(InkPalette palette) => _set(state.copyWith(palette: palette));

  void _set(Appearance next) {
    if (next == state) return;
    state = next;
    ref.read(appearanceStoreProvider)?.write(next);
  }
}
