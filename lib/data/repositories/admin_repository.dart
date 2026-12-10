import 'dart:io';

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


class AdminSubject {
  const AdminSubject({required this.id, required this.code, required this.name});
  final String id;
  final String code;
  final String name;
}

class AdminBook {
  const AdminBook({
    required this.id,
    required this.title,
    required this.storagePath,
    required this.isActive,
    required this.fileSize,
  });
  final String id;
  final String title;
  final String storagePath;
  final bool isActive;
  final int? fileSize;
}

class AdminUnit {
  const AdminUnit({
    required this.id,
    required this.title,
    required this.order,
    required this.isActive,
    required this.lessonCount,
    required this.questionCount,
  });
  final String id;
  final String title;
  final int order;
  final bool isActive;
  final int lessonCount;
  final int questionCount;
}

class AdminLesson {
  const AdminLesson({
    required this.id,
    required this.title,
    required this.order,
    required this.page,
    required this.isActive,
    required this.questionCount,
  });
  final String id;
  final String title;
  final int order;
  final int? page;
  final bool isActive;
  final int questionCount;
}

class AdminReviewQuestion {
  const AdminReviewQuestion({
    required this.id,
    required this.isTrueFalse,
    required this.text,
    required this.options,
    required this.correct,
    required this.explanation,
  });
  final String id;
  final bool isTrueFalse;
  final String text;
  final List<String> options;
  final Object correct;
  final String? explanation;
}


class AdminStudent {
  const AdminStudent({
    required this.id,
    required this.realName,
    required this.alias,
    required this.email,
    required this.status,
    required this.createdAt,
    required this.trackName,
    required this.electiveName,
    required this.completedSubjects,
    required this.average,
  });

  final String id;
  final String? realName;
  final String? alias;
  final String? email;
  final String status; // active | suspended | deleted
  final DateTime createdAt;
  final String? trackName;
  final String? electiveName;
  final int? completedSubjects;
  final double? average;

  String get displayName =>
      (realName != null && realName!.isNotEmpty) ? realName! : (email ?? 'طالب');
}

class AdminStudentExam {
  const AdminStudentExam({
    required this.sessionTitle,
    required this.subjectName,
    required this.examDay,
    required this.attemptStatus,
    required this.score,
    required this.correctCount,
  });

  final String sessionTitle;
  final String subjectName;
  final int examDay;
  final String? attemptStatus;
  final double? score;
  final int? correctCount;
}

class AdminSessionStat {
  const AdminSessionStat({
    required this.trackName,
    required this.subjectName,
    required this.examDay,
    required this.eligible,
    required this.started,
    required this.finished,
    required this.average,
    required this.zeros,
  });

  final String trackName;
  final String subjectName;
  final int examDay;
  final int eligible;
  final int started;
  final int finished;
  final double? average;
  final int zeros;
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

  // ===== الكتب =====

  Future<List<AdminSubject>> subjects() async {
    final rows = await _t(
        _db.from('subjects').select('id, code, name_ar').order('name_ar'));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminSubject(
        id: r['id'] as String,
        code: r['code'] as String,
        name: r['name_ar'] as String,
      );
    }).toList();
  }

  Future<List<AdminBook>> books(String subjectId) async {
    final rows = await _t(_db
        .from('books')
        .select('id, title_ar, storage_path, is_active, file_size')
        .eq('subject_id', subjectId)
        .order('created_at'));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminBook(
        id: r['id'] as String,
        title: r['title_ar'] as String,
        storagePath: r['storage_path'] as String,
        isActive: r['is_active'] as bool,
        fileSize: (r['file_size'] as num?)?.toInt(),
      );
    }).toList();
  }

  /// يرفع ملف PDF إلى التخزين ثم يسجّل الكتاب. المسار ASCII دائماً.
  Future<void> addBook({
    required AdminSubject subject,
    required String title,
    required String localPath,
  }) async {
    final file = File(localPath);
    final size = await file.length();
    final path =
        '${subject.code}/${subject.code}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await _db.storage.from('books').upload(
          path,
          file,
          fileOptions: const FileOptions(
              contentType: 'application/pdf', upsert: false),
        );
    try {
      await _t(_db.from('books').insert({
        'subject_id': subject.id,
        'title_ar': title,
        'storage_path': path,
        'file_size': size,
      }));
    } catch (e) {
      try {
        await _db.storage.from('books').remove([path]);
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> updateBook(String id,
      {required String title, required bool isActive}) async {
    await _t(_db
        .from('books')
        .update({'title_ar': title, 'is_active': isActive}).eq('id', id));
  }

  Future<void> deleteBook(AdminBook b) async {
    await _t(_db.from('books').delete().eq('id', b.id));
    try {
      await _db.storage.from('books').remove([b.storagePath]);
    } catch (_) {}
  }

  // ===== الوحدات والدروس =====

  Future<List<AdminUnit>> units(String bookId) async {
    final rows = await _t(_db.rpc('admin_units', params: {'p_book': bookId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminUnit(
        id: r['id'] as String,
        title: r['title_ar'] as String,
        order: (r['unit_order'] as num).toInt(),
        isActive: r['is_active'] as bool,
        lessonCount: (r['lesson_count'] as num).toInt(),
        questionCount: (r['question_count'] as num).toInt(),
      );
    }).toList();
  }

  Future<void> saveUnit({
    String? id,
    required String bookId,
    required String title,
    required int order,
    required bool isActive,
  }) async {
    final data = {'title_ar': title, 'unit_order': order, 'is_active': isActive};
    if (id == null) {
      await _t(_db.from('units').insert({...data, 'book_id': bookId}));
    } else {
      await _t(_db.from('units').update(data).eq('id', id));
    }
  }

  Future<void> deleteUnit(String id) async {
    await _t(_db.from('units').delete().eq('id', id));
  }

  /// يستورد الكائن unit من ملف JSON الوحدة.
  Future<Map<String, dynamic>> importUnit(
      String bookId, int order, Map<String, dynamic> unit) async {
    final res = await _t(_db.rpc('admin_import_unit',
        params: {'p_book': bookId, 'p_order': order, 'p_unit': unit}));
    return res as Map<String, dynamic>;
  }

  Future<List<AdminLesson>> lessons(String unitId) async {
    final rows =
        await _t(_db.rpc('admin_lessons', params: {'p_unit': unitId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminLesson(
        id: r['id'] as String,
        title: r['title_ar'] as String,
        order: (r['lesson_order'] as num).toInt(),
        page: (r['book_page'] as num?)?.toInt(),
        isActive: r['is_active'] as bool,
        questionCount: (r['question_count'] as num).toInt(),
      );
    }).toList();
  }

  Future<void> saveLesson({
    String? id,
    required String unitId,
    required String title,
    required int order,
    required int? page,
    required bool isActive,
  }) async {
    final data = {
      'title_ar': title,
      'lesson_order': order,
      'book_page': page,
      'is_active': isActive,
    };
    if (id == null) {
      await _t(_db.from('lessons').insert({...data, 'unit_id': unitId}));
    } else {
      await _t(_db.from('lessons').update(data).eq('id', id));
    }
  }

  Future<void> deleteLesson(String id) async {
    await _t(_db.from('lessons').delete().eq('id', id));
  }

  // ===== أسئلة المراجعة =====

  Future<List<AdminReviewQuestion>> reviewQuestions(String lessonId) async {
    final rows = await _t(
        _db.rpc('admin_review_questions', params: {'p_lesson': lessonId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      final tf = r['question_type'] == 'true_false';
      return AdminReviewQuestion(
        id: r['id'] as String,
        isTrueFalse: tf,
        text: r['question_text'] as String,
        options: tf
            ? const []
            : (r['options'] as List).map((o) => o.toString()).toList(),
        correct: tf
            ? (r['correct_answer'] as bool)
            : (r['correct_answer'] as num).toInt(),
        explanation: r['explanation'] as String?,
      );
    }).toList();
  }

  Future<void> saveReviewQuestion({
    required String lessonId,
    String? id,
    required bool isTrueFalse,
    required String text,
    required List<String> options,
    required Object correct,
    required String explanation,
  }) async {
    await _t(_db.rpc('admin_save_review_question', params: {
      'p_lesson': lessonId,
      'p_id': id,
      'p_type': isTrueFalse ? 'true_false' : 'multiple_choice',
      'p_text': text,
      'p_options': isTrueFalse ? null : options,
      'p_correct': correct,
      'p_explanation': explanation,
    }));
  }

  Future<void> deleteReviewQuestion(String id) async {
    await _t(_db.rpc('admin_delete_review_question', params: {'p_id': id}));
  }

  Future<int> importReviewQuestions(
    String lessonId,
    List<dynamic> questions, {
    required bool replace,
  }) async {
    final res = await _t(_db.rpc('admin_import_review_questions', params: {
      'p_lesson': lessonId,
      'p_questions': questions,
      'p_replace': replace,
    }));
    return (res as num).toInt();
  }

  // ===== الطلاب والمتابعة =====

  Future<List<AdminStudent>> students({
    String? search,
    String? status,
    int offset = 0,
  }) async {
    final rows = await _t(_db.rpc('admin_students', params: {
      'p_search': search,
      'p_status': status,
      'p_limit': 50,
      'p_offset': offset,
    }));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminStudent(
        id: r['id'] as String,
        realName: r['real_name'] as String?,
        alias: r['alias_name'] as String?,
        email: r['email'] as String?,
        status: r['account_status'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
        trackName: r['track_name'] as String?,
        electiveName: r['elective_name'] as String?,
        completedSubjects: (r['completed_subjects'] as num?)?.toInt(),
        average: (r['final_average'] as num?)?.toDouble(),
      );
    }).toList();
  }

  Future<List<AdminStudentExam>> studentExams(String studentId) async {
    final rows = await _t(
        _db.rpc('admin_student_exams', params: {'p_student': studentId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminStudentExam(
        sessionTitle: r['session_title'] as String,
        subjectName: r['subject_name'] as String,
        examDay: (r['exam_day'] as num).toInt(),
        attemptStatus: r['attempt_status'] as String?,
        score: (r['score'] as num?)?.toDouble(),
        correctCount: (r['correct_count'] as num?)?.toInt(),
      );
    }).toList();
  }

  Future<void> setAccountStatus(String studentId, String status) async {
    await _t(_db.rpc('admin_set_account_status',
        params: {'p_student': studentId, 'p_status': status}));
  }

  Future<void> purgeAccount(String studentId) async {
    await _t(_db.rpc('admin_purge_account', params: {'p_student': studentId}));
  }

  Future<List<AdminSessionStat>> sessionStats(String sessionId) async {
    final rows = await _t(
        _db.rpc('admin_session_stats', params: {'p_session': sessionId}));
    return (rows as List).map((e) {
      final r = e as Map<String, dynamic>;
      return AdminSessionStat(
        trackName: r['track_name'] as String,
        subjectName: r['subject_name'] as String,
        examDay: (r['exam_day'] as num).toInt(),
        eligible: (r['eligible'] as num).toInt(),
        started: (r['started'] as num).toInt(),
        finished: (r['finished'] as num).toInt(),
        average: (r['average_score'] as num?)?.toDouble(),
        zeros: (r['zero_count'] as num).toInt(),
      );
    }).toList();
  }
}
