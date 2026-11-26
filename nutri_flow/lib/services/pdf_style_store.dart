import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The PDF design and colour a dietitian last generated with.
///
/// [themeId] is the colour picked for the designs that take one. Fresh Ink
/// always prints in the brand colours, so a choice of Fresh Ink still
/// carries the colour the other designs were last given.
@immutable
class PdfStyleChoice {
  const PdfStyleChoice({required this.layoutId, required this.themeId});

  final String layoutId;
  final String themeId;

  @override
  bool operator ==(Object other) =>
      other is PdfStyleChoice &&
      other.layoutId == layoutId &&
      other.themeId == themeId;

  @override
  int get hashCode => Object.hash(layoutId, themeId);

  @override
  String toString() => 'PdfStyleChoice($layoutId, $themeId)';
}

/// Device-local memory of the last [PdfStyleChoice], one per signed-in
/// user, like the light/dark and language settings. It is not in the
/// dietitian's profile: only an admin may write that.
///
/// Every read and write is guarded: storage that fails only means the
/// export sheet starts from the plan's own style instead.
class PdfStyleStore {
  PdfStyleStore(this._prefs);

  final SharedPreferences _prefs;

  static const _keyPrefix = 'pdf_style.last.v1.';

  static String _key(String userId) => '$_keyPrefix$userId';

  static Future<PdfStyleStore> open() async =>
      PdfStyleStore(await SharedPreferences.getInstance());

  /// Null when nothing was saved for [userId], or what was saved cannot be
  /// read.
  PdfStyleChoice? read(String userId) {
    try {
      final raw = _prefs.get(_key(userId));
      if (raw is! String) return null;
      final map = jsonDecode(raw);
      if (map case {
        'layout': final String layout,
        'theme': final String theme,
      } when layout.isNotEmpty && theme.isNotEmpty) {
        return PdfStyleChoice(layoutId: layout, themeId: theme);
      }
      return null;
    } on Exception catch (e) {
      debugLog('PdfStyleStore.read failed: ${e.runtimeType}');
      return null;
    }
  }

  /// Never throws: a failed write is logged, and the choice still holds
  /// for this session.
  Future<void> write(String userId, PdfStyleChoice choice) async {
    try {
      await _prefs.setString(
        _key(userId),
        jsonEncode({'layout': choice.layoutId, 'theme': choice.themeId}),
      );
    } on Exception catch (e) {
      debugLog('PdfStyleStore.write failed: ${e.runtimeType}');
    }
  }
}

/// The store, when the app has one (opened in `bootstrap`). Tests that do
/// not care about persistence leave it null and the choice lives for the
/// session.
final pdfStyleStoreProvider = Provider<PdfStyleStore?>((ref) => null);

/// The signed-in user's last PDF choice, or null when there is none yet.
/// Each user gets a fresh provider container (AccountScope), so one
/// user's choice never shows for another.
final lastPdfStyleProvider =
    NotifierProvider<LastPdfStyleNotifier, PdfStyleChoice?>(
      LastPdfStyleNotifier.new,
    );

class LastPdfStyleNotifier extends Notifier<PdfStyleChoice?> {
  @override
  PdfStyleChoice? build() {
    final store = ref.read(pdfStyleStoreProvider);
    final user = ref.read(authServiceProvider).currentUserId;
    if (store == null || user == null) return null;
    return store.read(user);
  }

  /// Remembers [choice] for this session at once, and on the device for
  /// the next launch.
  void remember(PdfStyleChoice choice) {
    state = choice;
    final store = ref.read(pdfStyleStoreProvider);
    final user = ref.read(authServiceProvider).currentUserId;
    // write() never throws; the catchError is the belt to its braces.
    if (store != null && user != null) {
      unawaited(
        store.write(user, choice).catchError((Object e) {
          debugLog('PdfStyleStore.write failed: ${e.runtimeType}');
        }),
      );
    }
  }
}
