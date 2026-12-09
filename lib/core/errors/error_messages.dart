import 'package:supabase_flutter/supabase_flutter.dart';

/// رسائل الدوال في الخادم، مفتاحها نص الاستثناء الذي يرميه SQL.
const _rpcMessages = {
  'not_authenticated': 'انتهت جلسة الدخول، سجّل الدخول مجدداً',
  'real_name_invalid': 'الاسم الحقيقي يجب أن يكون بين حرفين و100 حرف',
  'real_name_already_set': 'الاسم الحقيقي محفوظ ولا يمكن تغييره',
  'alias_length_invalid': 'الاسم المستعار يجب أن يكون بين 2 و30 حرفاً',
  'alias_chars_invalid': 'الاسم المستعار يحتوي على رموز غير مسموحة',
  'alias_forbidden': 'الاسم المستعار يحتوي على كلمة غير مسموحة',
  'track_invalid': 'المساق غير متاح حالياً',
  'track_locked': 'المساق مقفل ولا يمكن تغييره',
  'track_locked_by_elective': 'لا يمكن تغيير المساق بعد اختيار المادة الاختيارية',
  'track_not_confirmed': 'اختر المساق أولاً',
  'elective_already_locked': 'المادة الاختيارية مثبتة مسبقاً',
  'elective_not_in_track': 'هذه المادة لا تتبع مساقك',
  'not_an_elective': 'هذه ليست مادة اختيارية',
  'core_count_invalid': 'بيانات المساق غير مكتملة، تواصل مع الدعم',
  'lesson_not_found': 'هذا الدرس غير متاح',
  'subject_not_assigned': 'هذه المادة ليست ضمن موادك',
  'review_attempt_not_found': 'تعذر العثور على محاولة المراجعة، ابدأ الدرس من جديد',
  'review_not_active': 'انتهت محاولة المراجعة، ابدأ الدرس من جديد',
  'question_not_in_unit': 'هذا السؤال لا يتبع الدرس',
  'exam_not_found': 'تعذر العثور على هذا الامتحان',
  'exam_not_open_yet': 'لم يحن موعد هذا الامتحان بعد',
  'exam_window_closed': 'انتهى موعد هذا الامتحان',
  'attempt_not_found': 'تعذر العثور على محاولة الامتحان',
  'attempt_not_active': 'انتهى وقت الامتحان',
  'question_not_in_exam': 'هذا السؤال لا يتبع الامتحان',
};

/// يحوّل أي خطأ إلى رسالة عربية مفهومة للطالب.
String arabicError(Object error) {
  if (error is AuthException) {
    final m = error.message.toLowerCase();
    if (m.contains('already registered')) return 'هذا البريد مسجل مسبقاً';
    if (m.contains('invalid login')) return 'البريد أو كلمة المرور غير صحيحة';
    if (m.contains('not confirmed')) {
      return 'يجب تأكيد البريد أولاً، راجع رسالة التحقق';
    }
    return 'تعذر إكمال الطلب، حاول مرة أخرى';
  }
  if (error is PostgrestException) {
    for (final entry in _rpcMessages.entries) {
      if (error.message.contains(entry.key)) return entry.value;
    }
  }
  return 'حدث خطأ، تحقق من الاتصال وحاول مرة أخرى';
}
