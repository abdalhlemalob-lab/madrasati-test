import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';

/// الشاشة الأولى التي يجب أن يراها الطالب حسب حالته.
enum StartStep { login, completeProfile, track, elective, home }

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

class UnitItem {
  const UnitItem({
    required this.id,
    required this.title,
    required this.bookTitle,
    required this.order,
  });

  final String id;
  final String title;
  final String bookTitle;
  final int order;
}

class HomeData {
  const HomeData({
    required this.realName,
    required this.aliasName,
    required this.trackName,
    required this.subjects,
    required this.points,
    required this.rank,
  });

  final String realName;
  final String? aliasName;
  final String trackName;
  final List<HomeSubject> subjects;
  final int points;

  /// ترتيب الطالب في مساقه، ويكون null قبل اكتمال المواد السبع.
  final int? rank;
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

  Future<Map<String, dynamic>?> fetchProfile() async {
    final id = uid;
    if (id == null) return null;
    return _db
        .from('profiles')
        .select('real_name, alias_name')
        .eq('id', id)
        .maybeSingle();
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

    final track = await _step(
      'track',
      _db
          .from('student_track_selections')
          .select('track_id')
          .eq('student_id', id)
          .maybeSingle(),
    );
    if (track == null) return StartStep.track;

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

    final rankRow = await _step(
      'home-rank',
      _db
          .from('ranking_board')
          .select('rank_position')
          .eq('student_id', id)
          .maybeSingle(),
    );
    final rank = (rankRow?['rank_position'] as num?)?.toInt();

    return HomeData(
      realName: (profile?['real_name'] as String?) ?? '',
      aliasName: profile?['alias_name'] as String?,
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

  /// وحدات المراجعة لكتب المادة، مرتبة حسب رقم الوحدة.
  Future<List<UnitItem>> fetchUnits(String subjectId) async {
    final rows = await _step(
      'units',
      _db
          .from('units')
          .select('id, title_ar, unit_order, books!inner(title_ar, subject_id)')
          .eq('books.subject_id', subjectId)
          .eq('is_active', true)
          .order('unit_order'),
    );
    return rows
        .map((r) => UnitItem(
              id: r['id'] as String,
              title: r['title_ar'] as String,
              bookTitle:
                  (r['books'] as Map<String, dynamic>)['title_ar'] as String,
              order: (r['unit_order'] as num).toInt(),
            ))
        .toList();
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
}
