import 'package:nutri_flow/theme/ink_icons.dart';

/// The libraries a plan draws on, as the app names and opens them.
enum LibraryKind {
  recipes('الوصفات', 'وصفة', InkIcons.recipes, 'وجبات تُختار منها أيام الخطة'),
  drinks('المشروبات', 'مشروب', InkIcons.drink, 'مشروبات مساعدة بتوقيتها'),
  supplements(
    'المكملات',
    'مكمّل',
    InkIcons.pill,
    'بجرعاتها وتوقيتها الافتراضي',
  ),
  tips('النصائح', 'نصيحة', InkIcons.tip, 'رسالة الختام في آخر الخطة'),
  messages('الرسائل', 'رسالة', InkIcons.quote, 'عنوان كل يوم في الخطة'),
  foodLists(
    'المسموح والممنوع',
    'صنف',
    InkIcons.listChecks,
    'قوائم الأصناف لكل خطة',
  );

  const LibraryKind(this.title, this.noun, this.icon, this.line);
  final String title;
  final String noun;
  final InkIcons icon;
  final String line;
}
