import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/profile_form.dart';

class _NoProfile extends DietitianProfileNotifier {
  @override
  Future<DietitianProfile?> build() async => null;
}

const _picker = MethodChannel('plugins.flutter.io/image_picker');

void main() {
  testWidgets('a refused photo library is said, not swallowed', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _picker,
      (call) async => throw PlatformException(code: 'photo_access_denied'),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _picker,
        null,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [dietitianProfileProvider.overrideWith(_NoProfile.new)],
        child: MaterialApp(
          theme: buildInkTheme(Brightness.light),
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(child: ProfileForm()),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('إضافة شعار'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('تعذّر فتح الصور.'), findsOneWidget);
    // No logo appeared, so the button still offers to add one.
    expect(find.text('إضافة شعار'), findsOneWidget);
  });
}
