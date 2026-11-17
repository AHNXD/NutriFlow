import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The languages the app is written in. Arabic is the default: the app and
/// the PDF it exports are Arabic first.
enum AppLanguage {
  arabic('ar'),
  english('en');

  const AppLanguage(this.code);

  /// The language code, as stored and as passed to [Locale].
  final String code;

  Locale get locale => Locale(code);
}

/// How the app looks and reads: light/dark mode and language. The root
/// MaterialApp watches this, so a change re-themes every screen at once.
@immutable
class Appearance {
  const Appearance({
    this.mode = ThemeMode.system,
    this.language = AppLanguage.arabic,
  });

  final ThemeMode mode;
  final AppLanguage language;

  Appearance copyWith({ThemeMode? mode, AppLanguage? language}) =>
      Appearance(mode: mode ?? this.mode, language: language ?? this.language);

  @override
  bool operator ==(Object other) =>
      other is Appearance && other.mode == mode && other.language == language;

  @override
  int get hashCode => Object.hash(mode, language);
}

/// Device-local storage for [Appearance]. Read once in `main()` before
/// `runApp`, so the first frame already has the saved look — no flash of
/// the wrong theme on launch.
class AppearanceStore {
  AppearanceStore(this._prefs);

  final SharedPreferences _prefs;

  static const _modeKey = 'appearance.mode.v1';
  static const _languageKey = 'appearance.language.v1';

  /// Written by builds that offered a palette choice; removed on next write.
  static const _legacyPaletteKey = 'appearance.palette.v1';

  static Future<AppearanceStore> open() async =>
      AppearanceStore(await SharedPreferences.getInstance());

  /// Unknown or corrupt values fall back explicitly to the defaults.
  Appearance read() => Appearance(
    mode: switch (_prefs.getString(_modeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    },
    language: switch (_prefs.getString(_languageKey)) {
      'en' => AppLanguage.english,
      _ => AppLanguage.arabic,
    },
  );

  Future<void> write(Appearance a) async {
    await _prefs.setString(_modeKey, a.mode.name);
    await _prefs.setString(_languageKey, a.language.code);
    await _prefs.remove(_legacyPaletteKey);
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

  void setLanguage(AppLanguage language) =>
      _set(state.copyWith(language: language));

  void _set(Appearance next) {
    if (next == state) return;
    state = next;
    final store = ref.read(appearanceStoreProvider);
    if (store != null) unawaited(_persist(store, next));
  }

  /// The new look already applies for this session; a failed write only
  /// means the next launch starts from the previous choice. It is logged,
  /// never thrown into the zone as an unhandled error.
  Future<void> _persist(AppearanceStore store, Appearance next) async {
    try {
      await store.write(next);
    } on Exception catch (e) {
      debugLog('AppearanceStore.write failed: $e');
    }
  }
}
