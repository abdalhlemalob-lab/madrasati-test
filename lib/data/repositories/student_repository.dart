import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';

/// يزداد رقمه كلما تغيّرت بيانات الملف الشخصي (الصورة أو الاسم)،
/// فتعيد الشاشة الرئيسية تحميل نفسها.
final ValueNotifier<int> profileChanged = ValueNotifier<int>(0);

/// الشاشة الأولى التي يجب أن يراها الطالب حسب حالته.
enum StartStep { login, completeProfile, track, elective, home, admin, suspended, deleted }

class TrackOption {
  const TrackOption({
    required this.id,
    required this.code,
    required this.nameAr,
  });

  final String id;
  final String code;
  final String nameAr;
}

class ElectiveOption {
  const ElectiveOption({
    required this.trackSubjectId,
    required this.nameAr,
  });

  final String trackSubjectId;
  final String nameAr;
}

class HomeSubject {
  const HomeSubject({
    required this.subjectId,
    required this.nameAr,
    required this.isElective,
    required this.examDay,
  });

  final String subjectId;
  final String nameAr;
  final bool isElective;
  final int examDay;
}

class BookItem {
  const BookItem({
    required this.id,
    required this.title,
    required this.storagePath,
  });

  final String id;
  final String title;
  final String storagePath;
}

class LessonItem {
  const LessonItem({
    required this.id,
    required this.title,
    required this.order,
    required this.bookPage,
    required this.bestScore,
  });

  final String id;
  final String title;
  final int order;
  final int? bookPage;

  /// أفضل نتيجة مئوية للطالب في هذا الدرس، وnull إن لم يُكمله بعد.
  final double? bestScore;
}

class UnitItem {
  const UnitItem({
    required this.id,
    required this.title,
    required this.bookTitle,
    required this.order,
    required this.lessons,
  });

  final String id;
  final String title;
  final String bookTitle;
  final int order;
  final List<LessonItem> lessons;
}

class QuizOption {
  const QuizOption({required this.label, required this.value});

  final String label;

  /// القيمة المرسلة للخادم: رقم الخيار (اختيار من متعدد) أو true/false.
  final Object value;
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.text,
    required this.options,
    required this.isTrueFalse,
  });

  final String id;
  final String text;
  final List<QuizOption> options;
  final bool isTrueFalse;
}

class AnswerFeedback {
  const AnswerFeedback({
    required this.isCorrect,
    required this.explanation,
    required this.correctAnswer,
  });

  final bool isCorrect;
  final String? explanation;
  final Object? correctAnswer;
}

class ReviewResult {
  const ReviewResult({
    required this.correct,
    required this.total,
    required this.score,
  });

  final int correct;
  final int total;
  final double score;
}

class HomeData {
  const HomeData({
    required this.realName,
    required this.aliasName,
    required this.avatarUrl,
    required this.trackName,
    required this.subjects,
    required this.points,
    required this.rank,
  });

  final String realName;
  final String? aliasName;
  final String? avatarUrl;
  final String trackName;
  final List<HomeSubject> subjects;
  final int points;

  /// ترتيب الطالب في مساقه، ويكون null قبل اكتمال المواد السبع.
  final int? rank;
}

enum ExamPhase {
  upcoming,
  open,
  inProgress,
  awaitingResult,
  finished,
  missed,
}

class ExamItem {
  const ExamItem({
    required this.id,
    required this.subjectName,
    required this.isElective,
    required this.examDay,
    required this.opensAt,
    required this.closesAt,
    required this.durationMinutes,
    required this.sessionTitle,
    this.attemptId,
    this.attemptStatus,
    this.attemptExpiresAt,
    this.score,
  });

  /// معرّف مادة الامتحان في الدورة (exam_session_subjects).
  final String id;
  final String subjectName;
  final bool isElective;
  final int examDay;
  final DateTime opensAt;
  final DateTime closesAt;
  final int durationMinutes;
  final String sessionTitle;
  final String? attemptId;
  final String? attemptStatus;
  final DateTime? attemptExpiresAt;
  final double? score;

  ExamPhase phase(DateTime serverNow) {
    if (score != null) return ExamPhase.finished;
    if (attemptStatus == 'in_progress' &&
        attemptExpiresAt != null &&
        serverNow.isBefore(attemptExpiresAt!)) {
      return ExamPhase.inProgress;
    }
    if (attemptId != null) return ExamPhase.awaitingResult;
    if (serverNow.isBefore(opensAt)) return ExamPhase.upcoming;
    if (serverNow.isBefore(closesAt)) return ExamPhase.open;
    return ExamPhase.missed;
  }
}

class ExamsData {
  const ExamsData({required this.exams, required this.serverOffset});

  final List<ExamItem> exams;

  /// الفرق بين ساعة الخادم وساعة الجهاز.
  final Duration serverOffset;

  DateTime get serverNow => DateTime.now().toUtc().add(serverOffset);
}

class ExamAttemptInfo {
  const ExamAttemptInfo({
    required this.id,
    required this.status,
    required this.expiresAt,
  });

  final String id;
  final String status;
  final DateTime? expiresAt;
}

class ExamResult {
  const ExamResult({required this.score, required this.correctCount});

  final double score;
  final int? correctCount;
}

/// كل الاتصال بالخادم يمر من هنا.
/// الكتابة عبر دوال RPC فقط، والقراءة المباشرة للجداول المسموحة.
class StudentRepository {
  SupabaseClient get _db => Supabase.instance.client;

  String? get uid => _db.auth.currentUser?.id;

  /// ينفّذ طلباً بمهلة 15 ثانية، ويُلحق باسم الخطوة أي خطأ ليسهل تشخيصه.
  Future<T> _step<T>(String name, Future<T> request) async {
    try {
      return await request.timeout(const Duration(seconds: 15));
    } catch (e) {
      throw Exception('$name: $e');
    }
  }

  bool get isSignedIn => _db.auth.currentSession != null;

  Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(email: email, password: password);
  }

  /// يعيد true إن صار الطالب داخلاً فوراً، وfalse إن كان بانتظار التحقق من البريد.
  Future<bool> signUp(String email, String password) async {
    await _db.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: Env.authRedirect,
    );
    return isSignedIn;
  }

  Future<void> signOut() async {
    await _db.auth.signOut();
  }

  /// استعادة كلمة المرور: يرسل الخادم رمزاً من 6 أرقام إلى البريد.
  Future<void> sendRecoveryCode(String email) async {
    await _db.auth.resetPasswordForEmail(email);
  }

  /// يتحقق من الرمز (فيصير الطالب داخلاً) ثم يضبط كلمة المرور الجديدة.
  Future<void> resetPasswordWithCode(
      String email, String code, String newPassword) async {
    await _db.auth.verifyOTP(
      email: email,
      token: code,
      type: OtpType.recovery,
    );
    await _db.auth.updateUser(UserAttributes(password: newPassword));
  }

  /// طلب حذف الحساب: يُعطَّل فوراً ويُحذف نهائياً من الإدارة.
  Future<void> requestAccountDeletion() async {
    await _db.rpc('request_account_deletion');
  }

  Future<Map<String, dynamic>?> fetchProfile() async {
    final id = uid;
    if (id == null) return null;
    return _db
        .from('profiles')
        .select('real_name, alias_name, avatar_path, alias_changed_at')
        .eq('id', id)
        .maybeSingle();
  }

  /// الرابط العام لصورة الطالب، أو null إن لم يرفع صورة.
  String? avatarUrlFor(String? path) {
    if (path == null || path.isEmpty) return null;
    return _db.storage.from('avatars').getPublicUrl(path);
  }

  /// تغيير الاسم المستعار (مرة كل 30 يوماً، والخادم يفرض ذلك).
  Future<void> changeAlias(String alias) async {
    await _db.rpc('change_alias_name', params: {'p_alias': alias});
    profileChanged.value++;
  }

  /// يرفع صورة PNG جديدة ويربطها بالحساب، ثم يحذف القديمة إن وجدت.
  Future<void> uploadAvatar(Uint8List png, {String? oldPath}) async {
    final id = uid;
    if (id == null) throw Exception('not_authenticated');
    final path = '$id/avatar_${DateTime.now().millisecondsSinceEpoch}.png';
    await _db.storage.from('avatars').uploadBinary(
          path,
          png,
          fileOptions: const FileOptions(contentType: 'image/png'),
        );
    await _db.rpc('set_avatar', params: {'p_path': path, 'p_source': 'uploaded'});
    await _removeOldAvatar(oldPath);
    profileChanged.value++;
  }

  Future<void> removeAvatar({String? oldPath}) async {
    await _db.rpc('set_avatar', params: {'p_path': null, 'p_source': 'default'});
    await _removeOldAvatar(oldPath);
    profileChanged.value++;
  }

  Future<void> _removeOldAvatar(String? oldPath) async {
    if (oldPath == null || oldPath.isEmpty) return;
    try {
      await _db.storage.from('avatars').remove([oldPath]);
    } catch (_) {
      // حذف الصورة القديمة محاولة اختيارية، فلا نفشل العملية بسببها.
    }
  }

  /// إعدادات الطالب: وضع الاسم في الترتيب والإشعارات والصوت.
  Future<Map<String, dynamic>> fetchSettings() async {
    final id = uid;
    if (id == null) throw Exception('not_authenticated');
    final row = await _db
        .from('student_settings')
        .select(
            'ranking_name_mode, exam_notifications, result_notifications, sound_enabled')
        .eq('student_id', id)
        .maybeSingle();
    return row ??
        {
          'ranking_name_mode': 'alias',
          'exam_notifications': true,
          'result_notifications': true,
          'sound_enabled': true,
        };
  }

  Future<void> updateSettings(Map<String, dynamic> changes) async {
    final id = uid;
    if (id == null) throw Exception('not_authenticated');
    await _db.from('student_settings').update(changes).eq('student_id', id);
  }

  /// تغيير كلمة المرور لطالب داخل التطبيق.
  Future<void> changePassword(String newPassword) async {
    await _db.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> completeProfile(String realName, String alias) async {
    await _db.rpc('complete_profile', params: {
      'p_real_name': realName,
      'p_alias': alias,
    });
  }

  Future<List<TrackOption>> fetchTracks() async {
    final rows = await _db
        .from('tracks')
        .select('id, code, name_ar')
        .eq('is_active', true);
    return rows
        .map((r) => TrackOption(
              id: r['id'] as String,
              code: r['code'] as String,
              nameAr: r['name_ar'] as String,
            ))
        .toList();
  }

  Future<void> confirmTrack(String trackId) async {
    await _db.rpc('confirm_track_selection', params: {'p_track_id': trackId});
  }

  Future<String?> fetchSelectedTrackId() async {
    final id = uid;
    if (id == null) return null;
    final row = await _db
        .from('student_track_selections')
        .select('track_id')
        .eq('student_id', id)
        .maybeSingle();
    return row?['track_id'] as String?;
  }

  Future<List<ElectiveOption>> fetchElectives(String trackId) async {
    final rows = await _db
        .from('track_subjects')
        .select('id, subjects(name_ar)')
        .eq('track_id', trackId)
        .eq('subject_type', 'elective')
        .eq('is_active', true);
    return rows
        .map((r) => ElectiveOption(
              trackSubjectId: r['id'] as String,
              nameAr: (r['subjects'] as Map<String, dynamic>)['name_ar']
                  as String,
            ))
        .toList();
  }

  Future<void> confirmElective(String trackSubjectId) async {
    await _db.rpc('confirm_elective_selection', params: {
      'p_track_subject_id': trackSubjectId,
    });
  }

  /// يحدد الشاشة التالية حسب ما أكمله الطالب: تسجيل، ثم الملف، ثم المساق، ثم المادة الاختيارية.
  Future<StartStep> resolveStartStep() async {
    if (!isSignedIn) return StartStep.login;
    final id = uid!;

    final profile = await _step('profile', fetchProfile());
    if (profile == null || profile['real_name'] == null) {
      return StartStep.completeProfile;
    }

    final accountStatus =
        await _step('account-status', _db.rpc('get_my_account_status'));
    if (accountStatus == 'suspended') return StartStep.suspended;
    if (accountStatus == 'deleted') return StartStep.deleted;

    final track = await _step(
      'track',
      _db
          .from('student_track_selections')
          .select('track_id')
          .eq('student_id', id)
          .maybeSingle(),
    );
    if (track == null) {
      // المشرف بلا مسار يدخل لوحة الإدارة مباشرة بدل اختيار المسار.
      final admin = await _step('is-admin', _db.rpc('is_admin'));
      return admin == true ? StartStep.admin : StartStep.track;
    }

    final elective = await _step(
      'elective',
      _db
          .from('student_elective_selections')
          .select('student_id')
          .eq('student_id', id)
          .maybeSingle(),
    );
    if (elective == null) return StartStep.elective;

    return StartStep.home;
  }

  String? get email => _db.auth.currentUser?.email;

  /// بيانات الشاشة الرئيسية: الاسم، المساق، المواد السبع، النقاط، والترتيب.
  Future<HomeData> fetchHomeData() async {
    final id = uid;
    if (id == null) throw StateError('not_authenticated');

    final profile = await _step('profile', fetchProfile());

    final trackRow = await _step(
      'home-track',
      _db
          .from('student_track_selections')
          .select('tracks(name_ar)')
          .eq('student_id', id)
          .maybeSingle(),
    );
    final trackName =
        (trackRow?['tracks'] as Map<String, dynamic>?)?['name_ar'] as String? ??
            '';

    final subjectRows = await _step(
      'home-subjects',
      _db
          .from('student_subjects')
          .select('subject_id, is_elective, exam_day, subjects(name_ar)')
          .eq('student_id', id)
          .order('exam_day'),
    );
    final subjects = subjectRows
        .map((r) => HomeSubject(
              subjectId: r['subject_id'] as String,
              nameAr: (r['subjects'] as Map<String, dynamic>)['name_ar']
                  as String,
              isElective: r['is_elective'] as bool,
              examDay: (r['exam_day'] as num).toInt(),
            ))
        .toList();

    final pointRows = await _step(
      'home-points',
      _db.from('points_ledger').select('points').eq('student_id', id),
    );
    final points = pointRows.fold<int>(
      0,
      (sum, r) => sum + (r['points'] as num).toInt(),
    );

    // الترتيب يظهر بعد انتهاء الدورة فقط (من الخادم)؛ أي فشل هنا لا يمنع الرئيسية.
    int? rank;
    try {
      final status = await fetchRankingStatus();
      rank = status.isReady ? status.rank : null;
    } catch (_) {
      rank = null;
    }

    return HomeData(
      realName: (profile?['real_name'] as String?) ?? '',
      aliasName: profile?['alias_name'] as String?,
      avatarUrl: avatarUrlFor(profile?['avatar_path'] as String?),
      trackName: trackName,
      subjects: subjects,
      points: points,
      rank: rank,
    );
  }

  /// كتب المادة النشطة.
  Future<List<BookItem>> fetchBooks(String subjectId) async {
    final rows = await _step(
      'books',
      _db
          .from('books')
          .select('id, title_ar, storage_path')
          .eq('subject_id', subjectId)
          .eq('is_active', true)
          .order('title_ar'),
    );
    return rows
        .map((r) => BookItem(
              id: r['id'] as String,
              title: r['title_ar'] as String,
              storagePath: r['storage_path'] as String,
            ))
        .toList();
  }

  /// وحدات المراجعة لكتب المادة مع دروسها وأفضل نتيجة للطالب في كل درس.
  Future<List<UnitItem>> fetchUnits(String subjectId) async {
    final rows = await _step(
      'units',
      _db
          .from('units')
          .select('id, title_ar, unit_order, books!inner(title_ar, subject_id), '
              'lessons(id, title_ar, lesson_order, book_page, is_active)')
          .eq('books.subject_id', subjectId)
          .eq('is_active', true)
          .order('unit_order'),
    );

    final best = <String, double>{};
    final id = uid;
    if (id != null) {
      final attempts = await _step(
        'progress',
        _db
            .from('review_attempts')
            .select('lesson_id, score')
            .eq('student_id', id)
            .eq('status', 'completed'),
      );
      for (final a in attempts) {
        final lessonId = a['lesson_id'] as String?;
        final score = (a['score'] as num?)?.toDouble();
        if (lessonId == null || score == null) continue;
        if (score > (best[lessonId] ?? -1)) best[lessonId] = score;
      }
    }

    return rows.map((r) {
      final lessons = ((r['lessons'] as List<dynamic>?) ?? [])
          .cast<Map<String, dynamic>>()
          .where((l) => l['is_active'] == true)
          .map((l) => LessonItem(
                id: l['id'] as String,
                title: l['title_ar'] as String,
                order: (l['lesson_order'] as num).toInt(),
                bookPage: (l['book_page'] as num?)?.toInt(),
                bestScore: best[l['id'] as String],
              ))
          .toList()
        ..sort((x, y) => x.order.compareTo(y.order));
      return UnitItem(
        id: r['id'] as String,
        title: r['title_ar'] as String,
        bookTitle: (r['books'] as Map<String, dynamic>)['title_ar'] as String,
        order: (r['unit_order'] as num).toInt(),
        lessons: lessons,
      );
    }).toList();
  }

  /// أسئلة الدرس بلا الإجابات الصحيحة (تُقرأ بعد الإجابة عبر الدالة answer).
  Future<List<QuizQuestion>> fetchLessonQuestions(String lessonId) async {
    final rows = await _step(
      'questions',
      _db
          .from('review_questions')
          .select('id, question_type, question_text, options')
          .eq('lesson_id', lessonId)
          .eq('is_active', true),
    );
    return rows.map((r) {
      final isTf = r['question_type'] == 'true_false';
      final List<QuizOption> options;
      if (isTf) {
        options = const [
          QuizOption(label: 'صح', value: true),
          QuizOption(label: 'خطأ', value: false),
        ];
      } else {
        final list = (r['options'] as List<dynamic>).cast<String>();
        options = [
          for (var i = 0; i < list.length; i++)
            QuizOption(label: list[i], value: i),
        ];
      }
      return QuizQuestion(
        id: r['id'] as String,
        text: r['question_text'] as String,
        options: options,
        isTrueFalse: isTf,
      );
    }).toList();
  }

  Future<String> startReviewAttempt(String lessonId) async {
    final res = await _step(
      'start-review',
      _db.rpc('start_review_attempt', params: {'p_lesson_id': lessonId}),
    );
    return res as String;
  }

  Future<AnswerFeedback> answerReviewQuestion(
    String attemptId,
    String questionId,
    Object value,
  ) async {
    final res = await _step(
      'answer',
      _db.rpc('answer_review_question', params: {
        'p_attempt_id': attemptId,
        'p_question_id': questionId,
        'p_answer': value,
      }),
    );
    final row = (res as List).first as Map<String, dynamic>;
    return AnswerFeedback(
      isCorrect: row['is_correct'] as bool,
      explanation: row['explanation'] as String?,
      correctAnswer: row['correct_answer'],
    );
  }

  Future<ReviewResult> completeReviewAttempt(String attemptId) async {
    final res = await _step(
      'complete-review',
      _db.rpc('complete_review_attempt', params: {'p_attempt_id': attemptId}),
    );
    final row = (res as List).first as Map<String, dynamic>;
    return ReviewResult(
      correct: (row['correct_count'] as num).toInt(),
      total: (row['total_count'] as num).toInt(),
      score: (row['score_pct'] as num).toDouble(),
    );
  }

  /// يحمّل ملف الكتاب من الحاوية الخاصة books (الملفات الكبيرة تحتاج وقتاً أطول).
  Future<Uint8List> downloadBook(String storagePath) async {
    try {
      return await _db.storage
          .from('books')
          .download(storagePath)
          .timeout(const Duration(minutes: 3));
    } catch (e) {
      throw Exception('book-download: $e');
    }
  }

  Future<Duration> fetchServerOffset() async {
    final res = await _step('server-time', _db.rpc('get_server_time'));
    final server = DateTime.parse(res as String).toUtc();
    return server.difference(DateTime.now().toUtc());
  }

  /// امتحانات الطالب في دورات غير المسودة، مع حالة محاولته ونتيجته.
  Future<ExamsData> fetchExams() async {
    final id = uid;
    if (id == null) throw StateError('not_authenticated');
    final offset = await fetchServerOffset();

    final trackId = await fetchSelectedTrackId();
    if (trackId == null) return ExamsData(exams: [], serverOffset: offset);

    final subjectRows = await _step(
      'exam-subjects',
      _db
          .from('student_subjects')
          .select('subject_id, is_elective')
          .eq('student_id', id),
    );
    final electiveBy = {
      for (final r in subjectRows)
        r['subject_id'] as String: r['is_elective'] as bool,
    };
    if (electiveBy.isEmpty) return ExamsData(exams: [], serverOffset: offset);

    final rows = await _step(
      'exams',
      _db
          .from('exam_session_subjects')
          .select('id, subject_id, exam_day, opens_at, closes_at, '
              'subjects(name_ar), '
              'exam_sessions(title_ar, status, subject_duration_minutes)')
          .eq('track_id', trackId)
          .inFilter('subject_id', electiveBy.keys.toList())
          .order('exam_day'),
    );

    final attemptRows = await _step(
      'exam-attempts',
      _db
          .from('exam_attempts')
          .select('id, exam_session_subject_id, status, expires_at')
          .eq('student_id', id),
    );
    final attempts = {
      for (final a in attemptRows) a['exam_session_subject_id'] as String: a,
    };

    final resultRows = await _step(
      'exam-results',
      _db
          .from('subject_results')
          .select('exam_session_subject_id, score, status')
          .eq('student_id', id),
    );
    final results = {
      for (final r in resultRows)
        if (r['status'] == 'published')
          r['exam_session_subject_id'] as String: (r['score'] as num).toDouble(),
    };

    final exams = <ExamItem>[];
    for (final r in rows) {
      final session = r['exam_sessions'] as Map<String, dynamic>;
      if (session['status'] == 'draft') continue;
      final essId = r['id'] as String;
      final attempt = attempts[essId];
      exams.add(ExamItem(
        id: essId,
        subjectName: (r['subjects'] as Map<String, dynamic>)['name_ar'] as String,
        isElective: electiveBy[r['subject_id'] as String] ?? false,
        examDay: (r['exam_day'] as num).toInt(),
        opensAt: DateTime.parse(r['opens_at'] as String).toUtc(),
        closesAt: DateTime.parse(r['closes_at'] as String).toUtc(),
        durationMinutes: (session['subject_duration_minutes'] as num).toInt(),
        sessionTitle: session['title_ar'] as String,
        attemptId: attempt?['id'] as String?,
        attemptStatus: attempt?['status'] as String?,
        attemptExpiresAt: attempt?['expires_at'] == null
            ? null
            : DateTime.parse(attempt!['expires_at'] as String).toUtc(),
        score: results[essId],
      ));
    }
    return ExamsData(exams: exams, serverOffset: offset);
  }

  Future<ExamAttemptInfo> startExamAttempt(String examSessionSubjectId) async {
    final res = await _step(
      'start-exam',
      _db.rpc('start_exam_attempt', params: {
        'p_exam_session_subject_id': examSessionSubjectId,
      }),
    );
    final m = res as Map<String, dynamic>;
    return ExamAttemptInfo(
      id: m['id'] as String,
      status: m['status'] as String,
      expiresAt: m['expires_at'] == null
          ? null
          : DateTime.parse(m['expires_at'] as String).toUtc(),
    );
  }

  /// أسئلة المحاولة النشطة بلا إجاباتها الصحيحة.
  Future<List<QuizQuestion>> fetchExamQuestions(String attemptId) async {
    final res = await _step(
      'exam-questions',
      _db.rpc('get_exam_questions', params: {'p_attempt_id': attemptId}),
    );
    return (res as List).cast<Map<String, dynamic>>().map((r) {
      final isTf = r['question_type'] == 'true_false';
      final List<QuizOption> options;
      if (isTf) {
        options = const [
          QuizOption(label: 'صح', value: true),
          QuizOption(label: 'خطأ', value: false),
        ];
      } else {
        final list = (r['options'] as List<dynamic>).cast<String>();
        options = [
          for (var i = 0; i < list.length; i++)
            QuizOption(label: list[i], value: i),
        ];
      }
      return QuizQuestion(
        id: r['id'] as String,
        text: r['question_text'] as String,
        options: options,
        isTrueFalse: isTf,
      );
    }).toList();
  }

  Future<Map<String, Object>> fetchSavedExamAnswers(String attemptId) async {
    final rows = await _step(
      'exam-saved',
      _db
          .from('exam_answers')
          .select('exam_question_id, answer_value')
          .eq('attempt_id', attemptId),
    );
    return {
      for (final r in rows)
        if (r['answer_value'] != null)
          r['exam_question_id'] as String: r['answer_value'] as Object,
    };
  }

  Future<void> saveExamAnswer(
    String attemptId,
    String questionId,
    Object value,
  ) async {
    await _step(
      'save-answer',
      _db.rpc('save_exam_answer', params: {
        'p_attempt_id': attemptId,
        'p_question_id': questionId,
        'p_answer': value,
      }),
    );
  }

  /// يُرجع 'submitted' أو 'expired' إن انتهى الوقت قبل التسليم.
  Future<String> submitExam(String attemptId) async {
    final res = await _step(
      'submit-exam',
      _db.rpc('submit_exam_attempt', params: {'p_attempt_id': attemptId}),
    );
    return res as String;
  }

  Future<ExamResult?> fetchExamResult(String examSessionSubjectId) async {
    final id = uid;
    if (id == null) return null;
    final row = await _step(
      'exam-result',
      _db
          .from('subject_results')
          .select('score, correct_count, status')
          .eq('student_id', id)
          .eq('exam_session_subject_id', examSessionSubjectId)
          .maybeSingle(),
    );
    if (row == null || row['status'] != 'published') return null;
    return ExamResult(
      score: (row['score'] as num).toDouble(),
      correctCount: (row['correct_count'] as num?)?.toInt(),
    );
  }

  // ===== الترتيب =====

  Future<RankingStatus> fetchRankingStatus() async {
    final res = await _step('ranking-status', _db.rpc('get_ranking_status'));
    final rows = res as List;
    if (rows.isEmpty) return const RankingStatus(state: 'no_track');
    final r = rows.first as Map<String, dynamic>;
    return RankingStatus(
      state: r['state'] as String,
      rank: (r['rank_position'] as num?)?.toInt(),
      total: (r['total_students'] as num?)?.toInt(),
      average: (r['final_average'] as num?)?.toDouble(),
      totalScore: (r['total_score'] as num?)?.toDouble(),
    );
  }

  Future<List<RankingEntry>> fetchRanking({int limit = 103}) async {
    final res = await _step(
      'ranking',
      _db.rpc('get_ranking', params: {'p_limit': limit}),
    );
    return (res as List).map((e) {
      final r = e as Map<String, dynamic>;
      final path = r['avatar_path'] as String?;
      return RankingEntry(
        rank: (r['rank_position'] as num).toInt(),
        name: r['display_name'] as String,
        avatarUrl: (path == null || path.isEmpty)
            ? null
            : _db.storage.from('avatars').getPublicUrl(path),
        elective: r['elective_subject_name'] as String?,
        average: (r['final_average'] as num).toDouble(),
        totalScore: (r['total_score'] as num).toDouble(),
        isMe: r['is_me'] as bool,
      );
    }).toList();
  }
}

/// حالة ترتيب الطالب: no_track، incomplete، not_ended، ready.
class RankingStatus {
  const RankingStatus({
    required this.state,
    this.rank,
    this.total,
    this.average,
    this.totalScore,
  });

  final String state;
  final int? rank;
  final int? total;
  final double? average;
  final double? totalScore;

  bool get isReady => state == 'ready';
}

class RankingEntry {
  const RankingEntry({
    required this.rank,
    required this.name,
    required this.avatarUrl,
    required this.elective,
    required this.average,
    required this.totalScore,
    required this.isMe,
  });

  final int rank;
  final String name;
  final String? avatarUrl;
  final String? elective;
  final double average;
  final double totalScore;
  final bool isMe;
}
