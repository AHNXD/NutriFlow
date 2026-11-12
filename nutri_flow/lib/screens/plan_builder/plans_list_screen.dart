import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/plan.dart';
import '../../providers/plan_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arabic_text.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'create_plan_screen.dart';
import 'plan_detail_screen.dart';

/// Every patient's plan, newest first. Page pattern: List / Index.
class PlansListScreen extends ConsumerStatefulWidget {
  const PlansListScreen({super.key});

  @override
  ConsumerState<PlansListScreen> createState() => _PlansListScreenState();
}

class _PlansListScreenState extends ConsumerState<PlansListScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final created = await Navigator.of(
      context,
    ).push<Plan>(MaterialPageRoute(builder: (_) => const CreatePlanScreen()));
    if (created == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanDetailScreen(planId: created.id),
      ),
    );
  }

  void _open(Plan plan) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => PlanDetailScreen(planId: plan.id)),
  );

  Future<void> _delete(Plan plan) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف خطة «${plan.patientName}»؟',
      body:
          'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف الخطة',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(planListProvider.notifier).delete(plan.id),
      success: 'حُذفت خطة ${plan.patientName}.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(planListProvider);
    final m = context.metrics;
    return AppPage(
      onRefresh: () => ref.read(planListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'الخطط',
        subtitle: 'خطط المرضى، الأحدث أولًا',
        actions: [
          AppButton(label: 'خطة جديدة', icon: Icons.add, onPressed: _create),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: SearchField(
              controller: _search,
              semanticLabel: 'بحث في الخطط باسم المريض',
              hint: 'ابحث باسم المريض',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        AsyncSliverPanel<Plan>(
          value: plans,
          query: _search.text,
          filter: (all) => [
            for (final p in all)
              if (ArabicText.matches(p.patientName, _search.text)) p,
          ],
          onClearQuery: () => setState(_search.clear),
          onRetry: () => ref.invalidate(planListProvider),
          empty: StateMessage(
            icon: Icons.event_note_outlined,
            title: 'لا خطط بعد',
            body:
                'أنشئ خطة لمريض، ثم ابنِ أيامها من بنك الوصفات وشاركها ملف PDF.',
            action: AppButton.secondary(
              label: 'إنشاء أول خطة',
              icon: Icons.add,
              onPressed: _create,
            ),
          ),
          itemBuilder: (context, plan) => AppListRow(
            key: ValueKey(plan.id),
            leading: InitialAvatar(plan.patientName),
            title: plan.patientName,
            subtitle: _meta(plan),
            showChevron: false,
            onTap: () => _open(plan),
            menu: RowMenu(
              tooltip: 'خيارات خطة ${plan.patientName}',
              items: [
                RowMenuItem(
                  label: 'فتح الخطة',
                  icon: Icons.open_in_new,
                  onSelected: () => _open(plan),
                ),
                RowMenuItem(
                  label: 'حذف الخطة',
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () => _delete(plan),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _meta(Plan p) => [
    ArabicText.days(p.durationDays),
    if (p.fastingHours != null) 'صيام ${p.fastingHours} ساعة',
    if (p.createdAt != null) ArabicText.dayMonth(p.createdAt!),
  ].join(' · ');
}
