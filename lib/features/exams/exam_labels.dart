import '../../core/format.dart';
import '../../data/repositories/student_repository.dart';

/// نص حالة الامتحان كما يراه الطالب.
String examStatusLabel(ExamItem e, DateTime serverNow) {
  switch (e.phase(serverNow)) {
    case ExamPhase.upcoming:
      return 'يبدأ ${formatUntilAr(e.opensAt.difference(serverNow))}';
    case ExamPhase.open:
      return 'متاح الآن حتى ${formatDateTimeAr(e.closesAt)}';
    case ExamPhase.inProgress:
      return 'قيد الإجراء، تابع امتحانك';
    case ExamPhase.awaitingResult:
      return 'بانتظار النتيجة';
    case ExamPhase.finished:
      return 'النتيجة: ${e.score!.round()} من 100';
    case ExamPhase.missed:
      return 'فات موعد الامتحان';
  }
}
