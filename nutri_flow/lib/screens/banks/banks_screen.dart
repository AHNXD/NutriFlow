import 'package:flutter/material.dart';

import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../drinks_bank/drinks_bank_screen.dart';
import '../exchange_bank/exchange_bank_screen.dart';
import '../food_lists/food_lists_screen.dart';
import '../recipe_bank/recipe_bank_screen.dart';
import '../supplements_bank/supplements_bank_screen.dart';
import '../tips_bank/messages_screen.dart';
import '../tips_bank/tips_screen.dart';
import '../../ui/layout.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';

/// One reusable-content bank: what it is called, what it holds, and the
/// screen that manages it.
class _Bank {
  const _Bank(this.title, this.description, this.builder);

  final String title;
  final String description;
  final WidgetBuilder builder;
}

final _banks = <_Bank>[
  _Bank(
    'الوصفات',
    'وجبات تُختار منها أيام الخطة',
    (_) => const RecipeBankScreen(),
  ),
  _Bank(
    'بنك الحصص',
    'أصناف مُقوَّمة بالحصص الغذائية',
    (_) => const ExchangeBankScreen(),
  ),
  _Bank(
    'المشروبات المساعدة',
    'مشروبات الخطة وتوقيتها',
    (_) => const DrinksBankScreen(),
  ),
  _Bank(
    'المكملات الغذائية',
    'الجرعات والتوقيت الافتراضي',
    (_) => const SupplementsBankScreen(),
  ),
  _Bank(
    'المسموح والممنوع',
    'قوائم الأصناف لكل خطة',
    (_) => const FoodListsScreen(),
  ),
  _Bank('النصائح', 'رسالة الختام في آخر الخطة', (_) => const TipsScreen()),
  _Bank(
    'الرسائل التحفيزية',
    'عنوان كل يوم في الخطة',
    (_) => const MessagesScreen(),
  ),
];

/// The banks destination. On a phone, a list of the banks that opens each
/// one; on a tablet, the same list as a section column beside the bank.
class BanksScreen extends StatefulWidget {
  const BanksScreen({super.key});

  @override
  State<BanksScreen> createState() => _BanksScreenState();
}

class _BanksScreenState extends State<BanksScreen> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    if (!context.windowSize.hasRail) return const _BanksIndex();
    return Scaffold(
      body: TwoPane(
        startWidth: context.metrics.sectionNavWidth,
        start: SafeArea(
          child: SectionNav(
            labels: [for (final b in _banks) b.title],
            selectedIndex: _selected,
            onSelected: (i) => setState(() => _selected = i),
          ),
        ),
        end: KeyedSubtree(
          key: ValueKey(_selected),
          child: _banks[_selected].builder(context),
        ),
      ),
    );
  }
}

class _BanksIndex extends StatelessWidget {
  const _BanksIndex();

  @override
  Widget build(BuildContext context) {
    return AppPage(
      header: const PageHeader(
        title: 'البنوك',
        subtitle: 'المحتوى الذي تُبنى منه الخطط',
      ),
      slivers: [
        SliverPanel(
          itemCount: _banks.length,
          itemBuilder: (context, i) => AppListRow(
            title: _banks[i].title,
            subtitle: _banks[i].description,
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: _banks[i].builder)),
          ),
        ),
      ],
    );
  }
}
