import 'package:nutri_flow/core/models/plan_style.dart';

/// The PDF design new plans start in: the app's own brand layout (see
/// `NutriFlow-backend/app/layouts.py`).
const freshInkLayoutId = 'fresh_ink';

/// The PDF colour new plans start in: the brand's (see
/// `NutriFlow-backend/app/themes.py`). The column defaults match
/// (migration 20261120130000_pdf_style_defaults).
const brandPdfThemeId = 'nutriflow';

class Plan {
  const Plan({
    required this.id,
    required this.patientName,
    required this.dietitianName,
    this.durationDays = 7,
    this.fastingHours,
    this.fastingNotes,
    this.generalNotes,
    this.theme = brandPdfThemeId,
    this.pdfLayout = freshInkLayoutId,
    this.logoWatermark = true,
    this.pdfMeasurements = false,
    this.closingMessage,
    this.createdAt,
    this.patientId,
    this.targetKcal,
    this.targetProteinG,
    this.targetCarbG,
    this.targetFatG,
    this.style = PlanStyle.recipes,
  });

  factory Plan.fromMap(Map<String, dynamic> map) => Plan(
    id: map['id'] as String,
    patientName: map['patient_name'] as String? ?? '',
    dietitianName: map['dietitian_name'] as String? ?? '',
    durationDays: (map['duration_days'] as num?)?.toInt() ?? 7,
    fastingHours: (map['fasting_hours'] as num?)?.toInt(),
    fastingNotes: map['fasting_notes'] as String?,
    generalNotes: map['general_notes'] as String?,
    theme: map['theme'] as String? ?? brandPdfThemeId,
    pdfLayout: map['pdf_layout'] as String? ?? freshInkLayoutId,
    logoWatermark: map['logo_watermark'] as bool? ?? true,
    pdfMeasurements: map['pdf_measurements'] as bool? ?? false,
    closingMessage: map['closing_message'] as String?,
    createdAt: map['created_at'] != null
        ? DateTime.tryParse(map['created_at'] as String)
        : null,
    patientId: map['patient_id'] as String?,
    targetKcal: (map['target_kcal'] as num?)?.toInt(),
    targetProteinG: (map['target_protein_g'] as num?)?.toInt(),
    targetCarbG: (map['target_carb_g'] as num?)?.toInt(),
    targetFatG: (map['target_fat_g'] as num?)?.toInt(),
    style: PlanStyle.fromValue(map['plan_style'] as String?),
  );
  final String id;
  final String patientName;
  final String dietitianName;
  final int durationDays;
  final int? fastingHours;
  final String? fastingNotes;
  final String? generalNotes;

  /// PDF colour palette id — see `lib/theme/pdf_theme.dart`.
  final String theme;

  /// PDF design template id — see `lib/features/pdf_preview/pdf_layout.dart`. Independent
  /// of [theme]: any design renders in any palette.
  final String pdfLayout;

  /// Stamps the dietitian's logo faintly across the PDF's content pages as
  /// a record of who produced it. Opt-out per plan, because a logo's colours
  /// don't sit well against every design.
  final bool logoWatermark;

  /// Prints the patient's measurements summary after the cover (item 7's
  /// migration). Off by default; chosen per plan in the export sheet.
  final bool pdfMeasurements;

  /// Message printed on the PDF's last page. Picked from the tips bank and
  /// copied here, so editing or deleting that tip later cannot rewrite a
  /// plan that has already gone out. Null means the built-in default.
  final String? closingMessage;
  final DateTime? createdAt;

  /// The patient record this plan belongs to (migration
  /// 20261114110000_patients). Null on plans made before it, or by the
  /// legacy UI; `patientName` stays the printed name either way.
  final String? patientId;

  /// Daily targets from the calculator (migration
  /// 20261114120000_plan_targets). All optional.
  final int? targetKcal;
  final int? targetProteinG;
  final int? targetCarbG;
  final int? targetFatG;

  /// What the builder adds by default and how the PDF lays out a day
  /// (migration 20261120110000_plan_style). Never limits what the plan
  /// may hold.
  final PlanStyle style;

  bool get hasTargets => targetKcal != null;

  Map<String, dynamic> toInsertMap() => {
    'patient_name': patientName,
    'dietitian_name': dietitianName,
    'duration_days': durationDays,
    'fasting_hours': fastingHours,
    'fasting_notes': fastingNotes,
    'general_notes': generalNotes,
    'theme': theme,
    'pdf_layout': pdfLayout,
    'closing_message': closingMessage,
    'logo_watermark': logoWatermark,
    // Sent only when on, like the columns below: off is the default.
    if (pdfMeasurements) 'pdf_measurements': true,
    // Sent only when set, so a database without the newer columns (and the
    // legacy UI, which never sets them) keeps working.
    if (patientId != null) 'patient_id': patientId,
    if (targetKcal != null) 'target_kcal': targetKcal,
    if (targetProteinG != null) 'target_protein_g': targetProteinG,
    if (targetCarbG != null) 'target_carb_g': targetCarbG,
    if (targetFatG != null) 'target_fat_g': targetFatG,
    // The default is the column's own default: left out, a database
    // before the plan_style migration still takes the plan.
    if (style != PlanStyle.recipes) 'plan_style': style.value,
  };
}
