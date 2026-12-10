import 'package:supabase_flutter/supabase_flutter.dart';

/// رسائل الدوال في الخادم، مفتاحها نص الاستثناء الذي يرميه SQL.
const _rpcMessages = {
  'not_authenticated': 'انتهت جلسة الدخول، سجّل الدخول مجدداً',
  'real_name_invalid': 'الاسم الحقيقي يجب أن يكون بين حرفين و100 حرف',
  'real_name_already_set': 'الاسم الحقيقي محفوظ ولا يمكن تغييره',
  'alias_length_invalid': 'الاسم المستعار يجب أن يكون بين 2 و30 حرفاً',
  'alias_chars_invalid': 'الاسم المستعار يحتوي على رموز غير مسموحة',
  'alias_forbidden': 'الاسم المستعار يحتوي على كلمة غير مسموحة',
  'alias_change_too_soon': 'يمكن تغيير الاسم المستعار مرة كل 30 يوماً',
  'alias_not_set': 'الاسم المستعار غير محدد بعد',
  'avatar_path_invalid': 'تعذر حفظ الصورة، حاول مجدداً',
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
  'book_not_found': 'تعذر العثور على الكتاب',
  'unit_order_invalid': 'رقم الوحدة يجب أن يكون 1 أو أكثر',
  'unit_title_required': 'عنوان الوحدة مفقود في الملف',
  'unit_no_lessons': 'لا توجد دروس في الملف',
  'account_suspended': 'حسابك موقوف حالياً، تواصل مع الإدارة',
  'status_invalid': 'حالة الحساب غير صحيحة',
  'cannot_modify_admin': 'لا يمكن تعديل حساب مشرف',
  'student_not_found': 'تعذر العثور على الطالب',
  'account_deleted': 'هذا الحساب محذوف',
  'account_not_deleted': 'الحذف النهائي لحسابات الحذف المطلوب فقط',
  'exam_not_ready': 'هذا الامتحان غير جاهز بعد، حاول لاحقاً',
  'admin_only': 'هذه العملية للمشرفين فقط',
  'exam_has_attempts': 'لا يمكن التعديل: بدأ طلاب هذا الامتحان بالفعل',
  'session_has_attempts': 'لا يمكن حذف دورة بدأ فيها طلاب أو لها نتائج',
  'question_text_required': 'نص السؤال مطلوب',
  'mark_invalid': 'درجة السؤال يجب أن تكون أكبر من صفر',
  'options_invalid': 'عدد الخيارات يجب أن يكون بين 2 و6',
  'correct_answer_invalid': 'حدد الإجابة الصحيحة',
  'no_book_for_subject': 'لا يوجد كتاب مسجل لهذه المادة، سجّل كتابها أولاً',
  'question_not_found': 'تعذر العثور على السؤال',
  'import_empty': 'لا توجد أسئلة في الملف',
  'import_too_many': 'الحد الأقصى 200 سؤال في المرة الواحدة',
  'subject_not_in_track': 'هذه المادة ليست ضمن مواد المساق',
  'elective_must_be_day_7': 'المادة الاختيارية تكون في اليوم السابع فقط',
  'exam_day_taken': 'هذا اليوم مشغول بمادة أساسية أخرى في المساق نفسه',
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
    if (m.contains('otp') || m.contains('token') || m.contains('expired')) {
      return 'الرمز غير صحيح أو انتهت صلاحيته';
    }
    if (m.contains('different from the old')) {
      return 'كلمة المرور الجديدة مطابقة للقديمة، اختر كلمة أخرى';
    }
    if (m.contains('rate limit') || m.contains('seconds')) {
      return 'محاولات كثيرة، انتظر قليلاً ثم حاول مجدداً';
    }
    if (m.contains('password')) {
      return 'كلمة المرور ضعيفة، استخدم 8 أحرف على الأقل';
    }
    return 'تعذر إكمال الطلب، حاول مرة أخرى';
  }
  // الخطأ قد يصل مغلّفاً بـ Exception من _step، فنفحص نصه كله.
  final text =
      error is PostgrestException ? error.message : error.toString();
  final lessonErr = RegExp(r'lesson_(\d+)_(title|no_questions|import_row_\d+_\w+)')
      .firstMatch(text);
  if (lessonErr != null) {
    final n = lessonErr.group(1);
    final what = lessonErr.group(2)!;
    if (what == 'title') return 'الدرس $n: العنوان مفقود';
    if (what == 'no_questions') return 'الدرس $n: لا توجد أسئلة';
    final inner = _importRowMessage(what);
    if (inner != null) return 'الدرس $n، $inner';
  }
  final rowMsg = _importRowMessage(text);
  if (rowMsg != null) return rowMsg;
  if (error is PostgrestException && error.code == '23505') {
    return 'القيمة مكررة: الرقم أو الاسم مستخدم مسبقاً';
  }
  for (final entry in _rpcMessages.entries) {
    if (text.contains(entry.key)) return entry.value;
  }
  return 'حدث خطأ، تحقق من الاتصال وحاول مرة أخرى';
}

String? _importRowMessage(String text) {
  final row = RegExp(r'import_row_(\d+)_(text|mark|type|options|correct)')
      .firstMatch(text);
  if (row == null) return null;
  const what = {
    'text': 'نص السؤال مفقود',
    'mark': 'الدرجة غير صحيحة',
    'type': 'نوع السؤال غير مدعوم',
    'options': 'الخيارات غير صحيحة (2–6 خيارات، غير فارغة ولا مكررة)',
    'correct': 'الإجابة الصحيحة غير موجودة بين الخيارات',
  };
  return 'السؤال رقم ${row.group(1)}: ${what[row.group(2)]}';
}
