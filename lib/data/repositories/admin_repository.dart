import 'package:supabase_flutter/supabase_flutter.dart';

/// دورة امتحانية.
class AdminSession {
  const AdminSession({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.durationMinutes,
  });

  final String id;
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final int durationMinutes;

  factory AdminSession.fromRow(Map<String, dynamic> r) => AdminSession(
        id: r['id'] as String,
        title: r['title_ar'] as String,
        startsAt: DateTime.parse(r['starts_at'] as String).toUtc(),
        endsAt: DateTime.parse(r['ends_at'] as String).toUtc(),
        durationMinutes: (r['subject_duration_minutes'] as num).toInt(),
      );
}

/// مادة داخل دورة مع جاهزية أسئلتها.
class AdminExamSubject {
  const AdminExamSubject({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.subjectId,
    required this.subjectName,
    required this.isElective,
    required this.examDay,
    required this.opensAt,
    required this.closesAt,
    required this.questionCount,
    required this.marksTotal,
    required this.attemptsCount,
  });

  final String id;
  final String trackId;
  final String trackName;
  final String subjectId;
  final String subjectName;
  final bool isElective;
  final int examDay;
  final DateTime opensAt;
  final DateTime closesAt;
  final int questionCount;
  final double marksTotal;
  final int attemptsCount;

  bool get ready => questionCount > 0 && (marksTotal - 100).abs() < 0.01;
}

class AdminTrackSubject {
  const AdminTrackSubject({
    required this.trackId,
    required this.trackName,
    required this.subjectId,
    required this.subjectName,
    required this.isElective,
    required this.examOrder,
  });

  final String trackId;
  final String trackName;
  final String subjectId;
  final String subjectName;
  final bool isElective;
  final int? examOrder;
}

class AdminQuestion {
  const AdminQuestion({
    required this.id,
    required this.number,
    required this.isTrueFalse,
    required this.text,
    required this.options,
    required this.correct,
    required this.mark,
  });

  final String id;
  final int number;
  final bool isTrueFalse;
  final String text;
  final List<String> options;

  /// رقم الخيار الصحيح (اختيار من متعدد) أو true/false.
  final Object correct;
  final double mark;
}

/// عمليات الإدارة. تُستدعى من شاشات المشرف فقط، والخادم يتحقق من الصلاحية.
/// لا نغلّف الأخطاء هنا حتى تصل رسالة الخادم لـ arabicError.
class AdminRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<T> _t<T>(Future<T> f) => f.timeout(const Duration(seconds: 20));

  Future<bool> isAdmin() async {
    final res = await _t(_db.rpc('is_admin'));
    return res == true;
  }

  Future<Map<String, int>> overview() async {
    final res = await _t(_db.rpc('admin_overview'));
    final m = res as Map<String, dynamic>;
    return {for (final e in m.entries) e.key: (e.value as num).toInt()};
  }

  // ===== الدورات =====

  Future<List<AdminSession>> sessions() async {
    final rows = await _t(_db
        .from('exam_sessions')
        .select('id, title_ar, starts_at, ends_at, subject_duration_minutes')
        .order('starts_at', ascending: false));
    return (rows as List)
        .map((r) => AdminSession.fromRow(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> createSession({
    required String title,
    required DateTime startsAt,
    required DateTime endsAt,
    required int durationMinutes,
  }) async {
    await _t(_db.from('exam_sessions').insert({
      'title_ar': title,
      'status': 'scheduled',
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'subject_duration_minutes': durationMinutes,
    }));
  }

  Future<void> updateSession(
    String id, {
    required String title,
    required DateTime startsAt,
    required DateTime endsAt,
    required int durationMinutes,
  }) async {
    await _t(_db.from('exam_sessions').update({
      'title_ar': title,
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'subject_duration_minutes': durationMinutes,
    }).eq('id', id));
  }

  Future<void> deleteSession(String id) async {
    await _t(_db.rpc('admin_delete_exam_session', params: {'p_session': id}));
  }

  // ===== مواد الدورة =====

  Future<List<AdminExamSubject>> sessionSubjects(String sessionId) async {
    final rows = await _t(
        _db.rpc('admin_exam_subjects', params: {'p_session': sessionId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminExamSubject(
        id: r['id'] as String,
        trackId: r['track_id'] as String,
        trackName: r['track_name'] as String,
        subjectId: r['subject_id'] as String,
        subjectName: r['subject_name'] as String,
        isElective: (r['is_elective'] as bool?) ?? false,
        examDay: (r['exam_day'] as num).toInt(),
        opensAt: DateTime.parse(r['opens_at'] as String).toUtc(),
        closesAt: DateTime.parse(r['closes_at'] as String).toUtc(),
        questionCount: (r['question_count'] as num).toInt(),
        marksTotal: (r['marks_total'] as num).toDouble(),
        attemptsCount: (r['attempts_count'] as num).toInt(),
      );
    }).toList();
  }

  Future<List<AdminTrackSubject>> trackSubjects() async {
    final rows = await _t(_db
        .from('track_subjects')
        .select('track_id, subject_id, subject_type, exam_order, '
            'tracks(name_ar), subjects(name_ar)')
        .eq('is_active', true));
    final list = (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminTrackSubject(
        trackId: r['track_id'] as String,
        trackName: (r['tracks'] as Map)['name_ar'] as String,
        subjectId: r['subject_id'] as String,
        subjectName: (r['subjects'] as Map)['name_ar'] as String,
        isElective: r['subject_type'] == 'elective',
        examOrder: (r['exam_order'] as num?)?.toInt(),
      );
    }).toList();
    list.sort((a, b) {
      final t = a.trackName.compareTo(b.trackName);
      if (t != 0) return t;
      if (a.isElective != b.isElective) return a.isElective ? 1 : -1;
      return (a.examOrder ?? 99).compareTo(b.examOrder ?? 99);
    });
    return list;
  }

  Future<void> addSessionSubject({
    required String sessionId,
    required String trackId,
    required String subjectId,
    required int day,
    required DateTime opensAt,
    required DateTime closesAt,
  }) async {
    await _t(_db.from('exam_session_subjects').insert({
      'exam_session_id': sessionId,
      'track_id': trackId,
      'subject_id': subjectId,
      'exam_day': day,
      'opens_at': opensAt.toUtc().toIso8601String(),
      'closes_at': closesAt.toUtc().toIso8601String(),
    }));
  }

  Future<void> updateSessionSubject(
    String id, {
    required int day,
    required DateTime opensAt,
    required DateTime closesAt,
  }) async {
    await _t(_db.from('exam_session_subjects').update({
      'exam_day': day,
      'opens_at': opensAt.toUtc().toIso8601String(),
      'closes_at': closesAt.toUtc().toIso8601String(),
    }).eq('id', id));
  }

  Future<void> deleteSessionSubject(String id) async {
    await _t(_db.from('exam_session_subjects').delete().eq('id', id));
  }

  // ===== الأسئلة =====

  Future<List<AdminQuestion>> questions(String essId) async {
    final rows =
        await _t(_db.rpc('admin_exam_questions', params: {'p_ess': essId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      final tf = r['question_type'] == 'true_false';
      return AdminQuestion(
        id: r['id'] as String,
        number: (r['question_number'] as num).toInt(),
        isTrueFalse: tf,
        text: r['question_text'] as String,
        options: tf
            ? const []
            : (r['options'] as List).map((o) => o.toString()).toList(),
        correct: tf ? (r['correct_answer'] as bool) : (r['correct_answer'] as num).toInt(),
        mark: (r['mark'] as num).toDouble(),
      );
    }).toList();
  }

  Future<void> saveQuestion({
    required String essId,
    String? id,
    required bool isTrueFalse,
    required String text,
    required List<String> options,
    required Object correct,
    required double mark,
  }) async {
    await _t(_db.rpc('admin_save_exam_question', params: {
      'p_ess': essId,
      'p_id': id,
      'p_type': isTrueFalse ? 'true_false' : 'multiple_choice',
      'p_text': text,
      'p_options': isTrueFalse ? null : options,
      'p_correct': correct,
      'p_mark': mark,
    }));
  }

  Future<void> deleteQuestion(String id) async {
    await _t(_db.rpc('admin_delete_exam_question', params: {'p_id': id}));
  }

  Future<int> importQuestions(
    String essId,
    List<dynamic> questions, {
    required bool replace,
  }) async {
    final res = await _t(_db.rpc('admin_import_exam_questions', params: {
      'p_ess': essId,
      'p_questions': questions,
      'p_replace': replace,
    }));
    return (res as num).toInt();
  }
}
