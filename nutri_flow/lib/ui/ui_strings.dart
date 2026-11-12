/// Copy owned by the shared components (buttons they render themselves,
/// validation messages, state messages).
///
/// One place, so wording stays consistent and moves to ARB files in one
/// step when localisation is set up. Labels are verb-first verbal nouns
/// (حفظ، إلغاء، حذف) — they read as actions and address no gender.
abstract final class UiStrings {
  // Actions.
  static const cancel = 'إلغاء';
  static const close = 'إغلاق';
  static const back = 'رجوع';
  static const save = 'حفظ';
  static const saveChanges = 'حفظ التغييرات';
  static const retry = 'إعادة المحاولة';
  static const moreActions = 'خيارات إضافية';
  static const clearSearch = 'مسح البحث';
  static const search = 'بحث';
  static const keepEditing = 'متابعة التعديل';
  static const discardChanges = 'تجاهل التغييرات';
  static const increase = 'زيادة';
  static const decrease = 'إنقاص';
  static const undo = 'تراجع';
  static const copyErrorDetails = 'نسخ تفاصيل الخطأ';
  static const errorDetailsCopied = 'نُسخت تفاصيل الخطأ.';

  // Field markers.
  static const required = 'مطلوب';
  static const optional = '(اختياري)';

  // Validation.
  static const fieldRequired = 'هذا الحقل مطلوب.';
  static const enterNumber = 'أدخل رقمًا، مثل 72.5';
  static String numberAtLeast(String min) => 'أدخل رقمًا لا يقل عن $min.';
  static String numberAtMost(String max) => 'أدخل رقمًا لا يزيد على $max.';
  // "من … إلى …": a waw joined to a digit ("و120") reads like "120g".
  static String numberBetween(String min, String max) =>
      'أدخل رقمًا من $min إلى $max.';
  static String fieldsNeedAttention(int n) => n == 1
      ? 'حقل واحد يحتاج إلى تصحيح.'
      : n == 2
      ? 'حقلان يحتاجان إلى تصحيح.'
      : '$n حقول تحتاج إلى تصحيح.';

  // Discard dialog.
  static const discardTitle = 'تجاهل التغييرات؟';
  static const discardBody = 'لم تُحفظ التعديلات على هذا النموذج بعد.';

  // States.
  static const loading = 'جارٍ التحميل…';
  static const loadFailedTitle = 'تعذّر تحميل البيانات';
  static const offlineBody =
      'تعذّر الاتصال بالخادم. تحقّق من اتصال الإنترنت ثم أعد المحاولة.';
  static const genericErrorBody =
      'حدث خطأ غير متوقع. أعد المحاولة، وإذا تكرر الخطأ أعد تشغيل التطبيق.';
  static const saveFailed = 'تعذّر الحفظ.';
  static const deleteFailed = 'تعذّر الحذف.';
  static String noResultsFor(String query) => 'لا نتائج لـ «$query»';
  static const noResultsBody = 'جرّب كلمة أقصر أو تهجئة أخرى.';
  static const destructiveWarning = 'لا يمكن التراجع عن هذا الإجراء.';
}
