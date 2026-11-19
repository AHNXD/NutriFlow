import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  group('describeError', () {
    test('words each typed failure, never its text', () {
      expect(
        describeError(const AuthFailure(AuthFailureCode.network), en),
        en.authNetwork,
      );
      expect(
        describeError(const SocketException('secret host'), en),
        en.authNetwork,
      );
      expect(
        describeError(const PdfExportFailure(PdfExportFailureCode.timeout), en),
        en.corePdfExportTimeout,
      );
      expect(
        describeError(
          const PostgrestException(
            message: 'raw server text',
            code: 'subscription_expired',
          ),
          en,
        ),
        en.widgetsErrorSubscriptionExpired,
      );
      final other = describeError(
        const PostgrestException(message: 'raw server text'),
        en,
      );
      expect(other, en.widgetsErrorServer);
      expect(other, isNot(contains('raw server text')));
    });

    test('a refused image says why, in both languages', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      for (final l10n in [en, ar]) {
        expect(
          describeError(
            const ImageUploadFailure(ImageUploadFailureCode.tooLarge),
            l10n,
          ),
          l10n.widgetsErrorImageTooLarge,
        );
        expect(
          describeError(
            const ImageUploadFailure(ImageUploadFailureCode.notAnImage),
            l10n,
          ),
          l10n.widgetsErrorNotAnImage,
        );
      }
      expect(en.widgetsErrorImageTooLarge, contains('2 MB'));
    });

    test('defaults to Arabic without strings', () {
      expect(
        describeError(const AuthFailure(AuthFailureCode.network)),
        contains('لا اتصال بالإنترنت'),
      );
    });
  });

  testWidgets('shared controls read left to right in English', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildInkTheme(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              const InkBackButton(),
              InkField(
                label: 'Name',
                controller: TextEditingController(),
                required: true,
              ),
              SizedBox(
                width: 320,
                child: InkStepper(
                  label: 'Weight',
                  unit: 'kg',
                  value: 70,
                  onChanged: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(
      Directionality.of(tester.element(find.byType(InkStepper))),
      TextDirection.ltr,
    );
    expect(find.byTooltip(en.actionBack), findsOneWidget);
    expect(find.byTooltip('Increase Weight'), findsOneWidget);
    expect(find.byTooltip('Decrease Weight'), findsOneWidget);
    expect(find.text('Name  required', findRichText: true), findsOneWidget);
    expect(find.textContaining(RegExp('[؀-ۿ]')), findsNothing);
  });
}
