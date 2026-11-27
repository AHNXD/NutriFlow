import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_export_sheet.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/pdf_style_store.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

const _host = Key('host');

/// The sample plan as stored, in [layout] and [theme].
Plan _samplePlan(
  FakePlanRepository repo, {
  String? layout,
  String? theme,
  bool withPatient = true,
}) {
  final p = repo.plans.firstWhere((p) => p.id == samplePlanId);
  return Plan(
    id: p.id,
    patientName: p.patientName,
    dietitianName: p.dietitianName,
    patientId: withPatient ? p.patientId : null,
    createdAt: p.createdAt,
    pdfLayout: layout ?? p.pdfLayout,
    theme: theme ?? p.theme,
  );
}

/// Saving the style fails until told otherwise.
class _SaveFails extends FakePlanRepository {
  _SaveFails() : super(const FakeBehaviour());

  bool failing = true;

  @override
  Future<Plan> updatePdfStyle(
    String planId, {
    required String layout,
    required String theme,
    required bool logoWatermark,
    required bool measurements,
  }) async {
    if (failing) throw Exception('SocketException: Failed host lookup');
    return await super.updatePdfStyle(
      planId,
      layout: layout,
      theme: theme,
      logoWatermark: logoWatermark,
      measurements: measurements,
    );
  }
}

/// Saving the style waits until [gate] completes.
class _SaveWaits extends FakePlanRepository {
  _SaveWaits() : super(const FakeBehaviour());

  final gate = Completer<void>();

  @override
  Future<Plan> updatePdfStyle(
    String planId, {
    required String layout,
    required String theme,
    required bool logoWatermark,
    required bool measurements,
  }) async {
    await gate.future;
    return await super.updatePdfStyle(
      planId,
      layout: layout,
      theme: theme,
      logoWatermark: logoWatermark,
      measurements: measurements,
    );
  }
}

/// Swipes the sheet down by its title, as a dietitian closes it.
Future<void> _swipeAway(WidgetTester tester) async {
  await tester.fling(find.text(_ar.pdfExportTitle), const Offset(0, 900), 3000);
  await settleInk(tester);
}

class _Harness {
  _Harness(this.repo, this.pdf);

  final FakePlanRepository repo;
  final FakePdfExportService pdf;

  late ProviderContainer container;

  PdfStyleChoice? get last => container.read(lastPdfStyleProvider);
}

/// A blank page on fake services; [last] is what this device remembers
/// for the signed-in dietitian.
Future<_Harness> _pump(
  WidgetTester tester, {
  FakePlanRepository? repo,
  PdfStyleChoice? last,
  Widget? home,
}) async {
  setWindow(tester, const Size(430, 1400));
  setLook(tester);
  SharedPreferences.setMockInitialValues({});
  final store = await PdfStyleStore.open();
  if (last != null) await store.write(sampleDietitian.id, last);
  final h = _Harness(
    repo ?? FakePlanRepository(const FakeBehaviour()),
    FakePdfExportService(const FakeBehaviour()),
  );
  await tester.pumpWidget(
    inkApp(
      home: home ?? const Scaffold(body: SizedBox.expand(key: _host)),
      overrides: [
        planRepositoryProvider.overrideWithValue(h.repo),
        pdfExportServiceProvider.overrideWithValue(h.pdf),
        pdfStyleStoreProvider.overrideWithValue(store),
      ],
    ),
  );
  await settleInk(tester);
  h.container = ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
  );
  return h;
}

/// Opens Export as the app does (routing's openPdf).
Future<void> _export(WidgetTester tester) async {
  unawaited(openPdf(tester.element(find.byKey(_host)), samplePlanId));
  await settleInk(tester);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await settleInk(tester);
  await tester.tap(f);
  await settleInk(tester);
}

Finder _template(String id) => find.byKey(ValueKey('pdf-template-$id'));
Finder _colour(String id) => find.byKey(ValueKey('pdf-colour-$id'));

/// The design whose card is marked selected.
String _selectedTemplate(WidgetTester tester) => [
  for (final l in PdfLayouts.all)
    if (tester
        .widgetList<InkTile>(
          find.descendant(of: _template(l.id), matching: find.byType(InkTile)),
        )
        .any((t) => t.tone == InkTileTone.selected))
      l.id,
].single;

/// The colour whose swatch is marked selected, and the ones that can be
/// tapped.
({String selected, Set<String> enabled}) _colours(WidgetTester tester) {
  String? selected;
  final enabled = <String>{};
  for (final t in PdfThemes.offered) {
    final s = tester.widget<Semantics>(
      find
          .descendant(of: _colour(t.id), matching: find.byType(Semantics))
          .first,
    );
    if (s.properties.selected ?? false) selected = t.id;
    if (s.properties.enabled ?? false) enabled.add(t.id);
  }
  return (selected: selected!, enabled: enabled);
}

/// The picture the card of [layout] shows.
String _thumbnail(WidgetTester tester, String layout) {
  final image = tester.widget<Image>(
    find.descendant(
      of: _template(layout),
      matching: find.byType(Image),
      skipOffstage: false,
    ),
  );
  final provider = image.image;
  final asset = provider is ResizeImage ? provider.imageProvider : provider;
  return (asset as AssetImage).assetName;
}

void main() {
  setUpAll(loadInkFonts);

  group('initialPdfStyle', () {
    const plan = Plan(
      id: 'p',
      patientName: 'x',
      dietitianName: 'y',
      pdfLayout: 'noir',
      theme: 'amber',
    );

    test('the last choice wins while it is still offered', () {
      expect(
        initialPdfStyle(
          plan: plan,
          last: const PdfStyleChoice(layoutId: 'bloom', themeId: 'berry'),
        ),
        const PdfStyleChoice(layoutId: 'bloom', themeId: 'berry'),
      );
    });

    test('without one, the plan’s own design and colour', () {
      expect(
        initialPdfStyle(plan: plan),
        const PdfStyleChoice(layoutId: 'noir', themeId: 'amber'),
      );
    });

    test('a retired colour or unknown design falls back, one at a time', () {
      expect(
        initialPdfStyle(
          plan: plan,
          last: const PdfStyleChoice(layoutId: 'gone', themeId: 'ocean'),
        ),
        const PdfStyleChoice(layoutId: 'noir', themeId: 'amber'),
      );
      expect(
        initialPdfStyle(
          plan: const Plan(
            id: 'p',
            patientName: 'x',
            dietitianName: 'y',
            pdfLayout: 'aurora',
            theme: 'emerald',
          ),
        ),
        const PdfStyleChoice(layoutId: 'aurora', themeId: 'nutriflow'),
      );
    });

    test('with nothing known, Fresh Ink in the brand colour', () {
      expect(
        initialPdfStyle(
          plan: const Plan(
            id: 'p',
            patientName: 'x',
            dietitianName: 'y',
            pdfLayout: 'gone',
            theme: 'ocean',
          ),
        ),
        const PdfStyleChoice(layoutId: 'fresh_ink', themeId: 'nutriflow'),
      );
    });
  });

  testWidgets('the sheet starts on this device’s last choice', (tester) async {
    await _pump(
      tester,
      last: const PdfStyleChoice(layoutId: 'bloom', themeId: 'berry'),
    );
    await _export(tester);

    expect(_selectedTemplate(tester), 'bloom');
    expect(_colours(tester).selected, 'berry');
  });

  testWidgets('a design card reads as one button: its name, its line, and '
      'whether it is the one chosen', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    await _export(tester);

    expect(
      tester.getSemantics(_template('fresh_ink')),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(_template('aurora')),
      isSemantics(
        isButton: true,
        isSelected: false,
        label: '${_ar.pdfLayoutAurora}. ${_ar.pdfLayoutAuroraDescription}',
      ),
    );
    expect(
      tester.getSemantics(_colour('amber')),
      isSemantics(isButton: true, isEnabled: false),
    );
    semantics.dispose();
  });

  testWidgets('without a last choice, the sheet starts on the plan’s own '
      'design and colour', (tester) async {
    final repo = FakePlanRepository(const FakeBehaviour());
    repo.putPlan(_samplePlan(repo, layout: 'noir', theme: 'amber'));
    await _pump(tester, repo: repo);
    await _export(tester);

    expect(_selectedTemplate(tester), 'noir');
    expect(_colours(tester).selected, 'amber');
  });

  testWidgets('a plan in a retired colour starts on the brand colour', (
    tester,
  ) async {
    final repo = FakePlanRepository(const FakeBehaviour());
    repo.putPlan(_samplePlan(repo, layout: 'aurora', theme: 'ocean'));
    await _pump(tester, repo: repo);
    await _export(tester);

    expect(_selectedTemplate(tester), 'aurora');
    expect(_colours(tester).selected, 'nutriflow');
  });

  testWidgets('a new plan starts on Fresh Ink in the brand colour', (
    tester,
  ) async {
    await _pump(tester);
    await _export(tester);

    expect(_selectedTemplate(tester), 'fresh_ink');
    expect(_colours(tester).selected, 'nutriflow');
  });

  testWidgets('Export builds nothing until Generate; Generate saves the '
      'design and colour in one write, then opens the preview', (tester) async {
    final h = await _pump(tester);
    await _export(tester);
    expect(find.text(_ar.pdfExportTitle), findsOneWidget);
    expect(h.pdf.calls, 0);

    await _tap(tester, _template('aurora'));
    await _tap(tester, _colour('terracotta'));
    expect(h.pdf.calls, 0);
    expect(h.repo.pdfStyleWrites, isEmpty);

    await _tap(tester, find.text(_ar.pdfGenerate));

    expect(h.repo.pdfStyleWrites, [
      (
        planId: samplePlanId,
        layout: 'aurora',
        theme: 'terracotta',
        watermark: true,
        measurements: false,
      ),
    ]);
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(find.text(_ar.pdfExportTitle), findsNothing);
    expect(h.pdf.calls, 1);
    expect(
      h.last,
      const PdfStyleChoice(layoutId: 'aurora', themeId: 'terracotta'),
    );
    // Saved on the device too, for the next launch.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(
      (await PdfStyleStore.open()).read(sampleDietitian.id),
      const PdfStyleChoice(layoutId: 'aurora', themeId: 'terracotta'),
    );
  });

  testWidgets('the watermark switch is saved with the same write', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _export(tester);
    await _tap(tester, find.text(_ar.pdfWatermark));
    await _tap(tester, find.text(_ar.pdfGenerate));

    expect(h.repo.pdfStyleWrites.single.watermark, isFalse);
  });

  testWidgets('the measurements summary is off by default, and turned on '
      'it is saved in the same single write as the design', (tester) async {
    final h = await _pump(tester);
    await _export(tester);
    final toggle = find.byKey(const ValueKey('pdf-measurements'));
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await _tap(tester, _template('minimal'));
    await _tap(tester, find.text(_ar.pdfMeasurements));
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await _tap(tester, find.text(_ar.pdfGenerate));

    expect(h.repo.pdfStyleWrites, hasLength(1));
    final write = h.repo.pdfStyleWrites.single;
    expect(write.layout, 'minimal');
    expect(write.measurements, isTrue);
    expect(write.watermark, isTrue);
    final plan = h.repo.plans.firstWhere((p) => p.id == samplePlanId);
    expect(plan.pdfMeasurements, isTrue);
  });

  testWidgets('a plan without a patient record cannot print measurements, '
      'and says why', (tester) async {
    final repo = FakePlanRepository(const FakeBehaviour());
    repo.putPlan(_samplePlan(repo, withPatient: false));
    final h = await _pump(tester, repo: repo);
    await _export(tester);
    final toggle = find.byKey(const ValueKey('pdf-measurements'));
    expect(tester.widget<SwitchListTile>(toggle).onChanged, isNull);
    expect(find.text(_ar.pdfMeasurementsNoPatient), findsOneWidget);
    await _tap(tester, find.text(_ar.pdfGenerate));
    expect(h.repo.pdfStyleWrites.single.measurements, isFalse);
  });

  testWidgets("the measurements choice is the plan's own: a plan saved "
      'with it on opens with it on', (tester) async {
    final repo = FakePlanRepository(const FakeBehaviour());
    await repo.updatePdfStyle(
      samplePlanId,
      layout: 'noir',
      theme: 'nutriflow',
      logoWatermark: true,
      measurements: true,
    );
    await _pump(tester, repo: repo);
    await _export(tester);
    final toggle = find.byKey(const ValueKey('pdf-measurements'));
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
  });

  testWidgets('closing the sheet saves nothing and builds nothing', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _export(tester);
    await _tap(tester, _template('noir'));
    await _tap(tester, _colour('berry'));

    // Dismissed: the barrier above the sheet.
    await tester.tapAt(const Offset(20, 20));
    await settleInk(tester);

    expect(find.text(_ar.pdfExportTitle), findsNothing);
    expect(find.byType(PdfPreviewScreen), findsNothing);
    expect(h.repo.pdfStyleWrites, isEmpty);
    expect(h.pdf.calls, 0);
    expect(h.last, isNull);
    final plan = h.repo.plans.firstWhere((p) => p.id == samplePlanId);
    expect(plan.pdfLayout, 'fresh_ink');
  });

  testWidgets('Fresh Ink offers the brand colour only; the colour chosen '
      'for the other designs is kept', (tester) async {
    final h = await _pump(
      tester,
      last: const PdfStyleChoice(layoutId: 'aurora', themeId: 'berry'),
    );
    await _export(tester);
    expect(_colours(tester).enabled, PdfThemes.offered.map((t) => t.id));
    expect(find.text(_ar.pdfFreshInkFixedColours), findsNothing);

    await _tap(tester, _template('fresh_ink'));
    expect(_colours(tester).selected, 'nutriflow');
    expect(_colours(tester).enabled, {'nutriflow'});
    expect(find.text(_ar.pdfFreshInkFixedColours), findsOneWidget);
    // A disabled colour does nothing.
    await _tap(tester, _colour('amber'));
    expect(_colours(tester).selected, 'nutriflow');

    await _tap(tester, _template('editorial'));
    expect(_colours(tester).selected, 'berry');

    await _tap(tester, _template('fresh_ink'));
    await _tap(tester, find.text(_ar.pdfGenerate));
    // The plan prints in the brand colour; the device keeps berry for the
    // other designs.
    expect(h.repo.pdfStyleWrites.single.layout, 'fresh_ink');
    expect(h.repo.pdfStyleWrites.single.theme, 'nutriflow');
    expect(
      h.last,
      const PdfStyleChoice(layoutId: 'fresh_ink', themeId: 'berry'),
    );
  });

  testWidgets('each card shows its real thumbnail in the chosen colour', (
    tester,
  ) async {
    await _pump(tester);
    await _export(tester);
    expect(
      _thumbnail(tester, 'aurora'),
      'assets/pdf_thumbnails/aurora-nutriflow.webp',
    );
    expect(
      _thumbnail(tester, 'fresh_ink'),
      'assets/pdf_thumbnails/fresh_ink-nutriflow.webp',
    );

    await _tap(tester, _template('aurora'));
    await _tap(tester, _colour('berry'));

    expect(
      _thumbnail(tester, 'aurora'),
      'assets/pdf_thumbnails/aurora-berry.webp',
    );
    expect(_thumbnail(tester, 'noir'), 'assets/pdf_thumbnails/noir-berry.webp');
    // Fresh Ink stays in its own colours.
    expect(
      _thumbnail(tester, 'fresh_ink'),
      'assets/pdf_thumbnails/fresh_ink-nutriflow.webp',
    );
  });

  testWidgets('a save that fails says so in the sheet, builds nothing, and '
      'Generate again goes on', (tester) async {
    final repo = _SaveFails();
    final h = await _pump(tester, repo: repo);
    await _export(tester);
    await _tap(tester, _template('minimal'));
    await _tap(tester, find.text(_ar.pdfGenerate));

    expect(find.text(_ar.pdfDesignSaveFailed), findsOneWidget);
    expect(find.text(_ar.pdfExportTitle), findsOneWidget);
    expect(find.byType(PdfPreviewScreen), findsNothing);
    expect(h.pdf.calls, 0);
    expect(h.last, isNull);

    repo.failing = false;
    await _tap(
      tester,
      find.descendant(
        of: find.byType(InkErrorInline),
        matching: find.text(_ar.actionRetry),
      ),
    );
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(repo.pdfStyleWrites.single.layout, 'minimal');
    expect(h.pdf.calls, 1);
  });

  testWidgets('a plan that fails to load says so, with a retry, and '
      'Generate waits for it', (tester) async {
    final h = await _pump(
      tester,
      repo: FakePlanRepository(const FakeBehaviour(fail: true)),
    );
    await _export(tester);

    expect(find.text(_ar.pdfPlanLoadFailed), findsOneWidget);
    await tester.tap(find.text(_ar.pdfGenerate));
    await settleInk(tester);
    expect(find.text(_ar.pdfExportTitle), findsOneWidget);
    expect(h.pdf.calls, 0);
  });

  testWidgets('in the preview, Design reopens the sheet: closing it keeps '
      'the file, Generate builds it again', (tester) async {
    final h = await _pump(
      tester,
      home: const PdfPreviewScreen(planId: samplePlanId),
    );
    expect(h.pdf.calls, 1);

    await _tap(tester, find.text(_ar.pdfDesign));
    expect(find.text(_ar.pdfExportTitle), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await settleInk(tester);
    expect(h.pdf.calls, 1);
    expect(h.repo.pdfStyleWrites, isEmpty);

    await _tap(tester, find.text(_ar.pdfDesign));
    await _tap(tester, _template('editorial'));
    await _tap(tester, find.text(_ar.pdfGenerate));

    expect(find.text(_ar.pdfExportTitle), findsNothing);
    expect(h.repo.pdfStyleWrites.single.layout, 'editorial');
    expect(h.pdf.calls, 2);
    expect(find.textContaining(_ar.pdfLayoutEditorial), findsOneWidget);
  });

  testWidgets('while Generate saves, the choice is fixed and back or the '
      'barrier wait; the sheet then closes into what was saved', (
    tester,
  ) async {
    final repo = _SaveWaits();
    final h = await _pump(tester, repo: repo);
    await _export(tester);
    final generate = find.text(_ar.pdfGenerate);
    await tester.ensureVisible(generate);
    await settleInk(tester);
    await tester.tap(generate);
    await tester.pump();

    // A design or colour tapped now would not be the one saved.
    await tester.ensureVisible(_template('aurora'));
    await tester.pump();
    await tester.tap(_template('aurora'), warnIfMissed: false);
    await tester.pump();
    expect(_selectedTemplate(tester), 'fresh_ink');
    // The barrier is held while the save runs.
    await tester.tapAt(const Offset(20, 20));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_ar.pdfExportTitle), findsOneWidget);

    repo.gate.complete();
    await settleInk(tester);
    expect(h.repo.pdfStyleWrites.single.layout, 'fresh_ink');
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(h.pdf.calls, 1);
    expect(h.last?.layoutId, 'fresh_ink');
  });

  testWidgets('a sheet swiped away while Generate saves still builds what '
      'was saved', (tester) async {
    final repo = _SaveWaits();
    final h = await _pump(tester, repo: repo);
    await _export(tester);
    await _tap(tester, _template('aurora'));
    await _tap(tester, _colour('berry'));
    final generate = find.text(_ar.pdfGenerate);
    await tester.tap(generate);
    await tester.pump();
    await _swipeAway(tester);
    expect(find.text(_ar.pdfExportTitle), findsNothing);
    expect(h.pdf.calls, 0);

    repo.gate.complete();
    await settleInk(tester);
    expect(h.repo.pdfStyleWrites.single.layout, 'aurora');
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(h.pdf.calls, 1);
    expect(h.last, const PdfStyleChoice(layoutId: 'aurora', themeId: 'berry'));
  });

  testWidgets('in the preview, a sheet swiped away while Generate saves '
      'still rebuilds the file in the new design', (tester) async {
    final repo = _SaveWaits();
    final h = await _pump(
      tester,
      repo: repo,
      home: const PdfPreviewScreen(planId: samplePlanId),
    );
    expect(h.pdf.calls, 1);
    await _tap(tester, find.text(_ar.pdfDesign));
    await _tap(tester, _template('editorial'));
    await tester.tap(find.text(_ar.pdfGenerate));
    await tester.pump();
    await _swipeAway(tester);

    repo.gate.complete();
    await settleInk(tester);
    expect(h.repo.pdfStyleWrites.single.layout, 'editorial');
    expect(h.pdf.calls, 2);
    expect(find.textContaining(_ar.pdfLayoutEditorial), findsOneWidget);
  });

  testWidgets('a sheet swiped away before Generate saves nothing', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _export(tester);
    await _tap(tester, _template('noir'));
    await _swipeAway(tester);
    expect(find.text(_ar.pdfExportTitle), findsNothing);
    expect(h.repo.pdfStyleWrites, isEmpty);
    expect(h.pdf.calls, 0);
  });
}
