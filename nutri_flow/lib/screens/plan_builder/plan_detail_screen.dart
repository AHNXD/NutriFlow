import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/plan_providers.dart';
import '../../services/pdf_export_service.dart';
import '../../theme/pdf_themes.dart';
import '../../widgets/pdf_layout_picker.dart';
import '../../widgets/pdf_theme_picker.dart';
import '../../models/plan_day.dart';
import 'day_builder_view.dart';
import 'plan_sections.dart';

/// Hosts the plan's sections as tabs, plus the PDF export action.
///
/// The top strip is one tab per *section*; days nest their own strip inside
/// the first one. A flat "one tab per day" strip put a 30-day plan's extras
/// 30 tabs to the left of the screen.
class PlanDetailScreen extends ConsumerStatefulWidget {
  const PlanDetailScreen({super.key, required this.planId});
  final String planId;

  @override
  ConsumerState<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

/// Plan sections, in the order the dietitian works through them.
enum _PlanTab {
  days('الأيام', Icons.calendar_view_week_outlined),
  drinks('المشروبات', Icons.local_drink_outlined),
  supplements('المكملات', Icons.medication_outlined),
  allowed('المسموح', Icons.check_circle_outline),
  forbidden('الممنوع', Icons.block_outlined),
  closing('الختامية', Icons.flag_outlined);

  const _PlanTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Days get their own nested strip, opening on day 1.
class _DaysTab extends StatelessWidget {
  const _DaysTab({required this.planId, required this.days});

  final String planId;
  final List<PlanDay> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const Center(child: Text('لا توجد أيام في هذه الخطة.'));
    }
    return DefaultTabController(
      length: days.length,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              isScrollable: true,
              tabs: [
                for (final day in days) Tab(text: 'اليوم ${day.dayNumber}'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final day in days)
                  DayBuilderView(planId: planId, day: day),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanDetailScreenState extends ConsumerState<PlanDetailScreen> {
  bool _exporting = false;

  /// Design and colour are two independent choices (`pdf_layout` / `theme`),
  /// so they are picked together in one sheet — the layout miniatures are
  /// drawn in the selected palette, which only makes sense side by side.
  Future<void> _pickPdfStyle(
    String currentLayout,
    String currentTheme,
    bool currentWatermark,
  ) async {
    final notifier = ref.read(planDetailProvider(widget.planId).notifier);
    var layout = currentLayout;
    var theme = currentTheme;
    var watermark = currentWatermark;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('شكل ملف PDF'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PdfLayoutPicker(
                    selected: layout,
                    theme: PdfThemes.byId(theme),
                    onChanged: (id) => setDialogState(() => layout = id),
                  ),
                  const SizedBox(height: 20),
                  PdfThemePicker(
                    selected: theme,
                    onChanged: (id) => setDialogState(() => theme = id),
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: watermark,
                    onChanged: (v) => setDialogState(() => watermark = v),
                    title: const Text('ختم الشعار على الصفحات'),
                    subtitle: const Text(
                      'يظهر شعارك بشكل خفيف خلف محتوى الصفحات لتوثيق الملكية. '
                      'أوقفه إذا لم تتناسب ألوانه مع التصميم — يبقى الشعار على '
                      'صفحة الغلاف في الحالتين.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) return;
    if (layout != currentLayout) await notifier.updatePdfLayout(layout);
    if (theme != currentTheme) await notifier.updateTheme(theme);
    if (watermark != currentWatermark) {
      await notifier.updateLogoWatermark(watermark);
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      final bytes = await PdfExportService().generatePlanPdf(widget.planId);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/nutriflow-plan-${widget.planId}.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      // macOS/iPad present the share sheet as a popover, which requires an
      // anchor rect (sharePositionOrigin) — omitting it throws
      // PlatformException("sharePositionOrigin: argument must be set...").
      // iPhone/Android ignore this and always show a full sheet, so it's
      // safe to pass on every platform.
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'خطة غذائية — NutriFlow',
          sharePositionOrigin: origin,
        ),
      );
    } on PdfServiceNotConfiguredException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'خدمة توليد PDF غير مُعدّة بعد (PDF_SERVICE_URL) — راجعي README',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تعذّر تصدير الملف: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(planDetailProvider(widget.planId));

    return detail.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('تعذّر تحميل الخطة: $e')),
      ),
      data: (state) {
        return DefaultTabController(
          length: _PlanTab.values.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(state.plan.patientName),
              actions: [
                IconButton(
                  tooltip: 'شكل ملف PDF',
                  onPressed: () => _pickPdfStyle(
                    state.plan.pdfLayout,
                    state.plan.theme,
                    state.plan.logoWatermark,
                  ),
                  icon: const Icon(Icons.palette_outlined),
                ),
                IconButton(
                  tooltip: 'تصدير PDF',
                  onPressed: _exporting ? null : _exportPdf,
                  icon: _exporting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined),
                ),
              ],
              bottom: TabBar(
                isScrollable: true,
                tabs: [
                  for (final tab in _PlanTab.values)
                    Tab(icon: Icon(tab.icon, size: 18), text: tab.label),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _DaysTab(planId: widget.planId, days: state.days),
                PlanDrinksView(planId: widget.planId),
                PlanSupplementsView(planId: widget.planId),
                PlanFoodListsView(planId: widget.planId, listType: 'allowed'),
                PlanFoodListsView(planId: widget.planId, listType: 'forbidden'),
                PlanClosingView(planId: widget.planId),
              ],
            ),
          ),
        );
      },
    );
  }
}
