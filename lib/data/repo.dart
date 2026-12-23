import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import 'models.dart';
import 'push.dart';

SupabaseClient get sb => Supabase.instance.client;

String loginToEmail(String login) => '${login.trim().toLowerCase()}@${AppConfig.loginDomain}';

class Repo {
  // ---------------- 인증 ----------------
  static Future<void> signIn(String login, String password) async {
    await sb.auth.signInWithPassword(email: loginToEmail(login), password: password);
    try {
      await sb.rpc('mark_login');
    } catch (_) {}
  }

  static Future<void> signOut() async {
    try {
      await PushRepo.unregister().timeout(const Duration(seconds: 5));
    } catch (_) {} // 알림 등록을 못 풀어도 로그아웃은 돼야 해요.
    await sb.auth.signOut();
  }

  static Future<void> changePassword(String pw) => sb.auth.updateUser(UserAttributes(password: pw));

  static Future<Profile?> myProfile() async {
    final uid = sb.auth.currentUser?.id;
    if (uid == null) return null;
    final r = await sb.from('profiles').select().eq('id', uid).maybeSingle();
    return r == null ? null : Profile.fromJson(r);
  }

  // ---------------- 일지 ----------------
  static const _logSelect = '*, meals(*), exercises(*)';

  static Future<DailyLog?> getLog(String studentId, DateTime date) async {
    final r = await sb
        .from('daily_logs')
        .select(_logSelect)
        .eq('student_id', studentId)
        .eq('log_date', ymd(date))
        .maybeSingle();
    return r == null ? null : DailyLog.fromJson(r);
  }

  static Future<List<DailyLog>> logsBetween(String studentId, DateTime from, DateTime to) async {
    final r = await sb
        .from('daily_logs')
        .select(_logSelect)
        .eq('student_id', studentId)
        .gte('log_date', ymd(from))
        .lte('log_date', ymd(to))
        .order('log_date');
    return r.map(DailyLog.fromJson).toList();
  }

  /// 전체 저장 (일지 + 끼니 + 운동). 학생 본인만.
  static Future<void> saveLog(DailyLog log) async {
    final row = await sb.from('daily_logs').upsert(log.toRow(), onConflict: 'student_id,log_date').select('id').single();
    log.id = row['id'];
    final meals = log.meals.values.map((m) => m.toRow(log.id!)).toList();
    final ex = log.exercises.values.map((e) => e.toRow(log.id!)).toList();
    await Future.wait([
      sb.from('meals').upsert(meals, onConflict: 'log_id,slot'),
      sb.from('exercises').upsert(ex, onConflict: 'log_id,time_slot'),
    ]);
  }

  // ---------------- 사진 ----------------
  static const bucket = 'meal-photos';
  static final Map<String, (String, DateTime)> _urlCache = {};

  /// [folder]를 주지 않으면 날짜 폴더(음식 사진), 'body'면 인바디 결과지 사진.
  static Future<String> uploadPhoto(String studentId, DateTime date, Uint8List bytes, String ext, {String? folder}) async {
    final e = ext.toLowerCase().replaceAll('.', '');
    final mime = switch (e) { 'png' => 'image/png', 'webp' => 'image/webp', 'heic' => 'image/heic', _ => 'image/jpeg' };
    final path = '$studentId/${folder ?? ymd(date)}/${DateTime.now().millisecondsSinceEpoch}.${e.isEmpty ? 'jpg' : e}';
    await sb.storage.from(bucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
    return path;
  }

  static Future<void> deletePhotos(List<String> paths) async {
    if (paths.isEmpty) return;
    await sb.storage.from(bucket).remove(paths);
  }

  static Future<String> photoUrl(String path, {String from = bucket}) async {
    final key = '$from/$path';
    final c = _urlCache[key];
    if (c != null && c.$2.isAfter(DateTime.now())) return c.$1;
    final url = await sb.storage.from(from).createSignedUrl(path, 3600);
    _urlCache[key] = (url, DateTime.now().add(const Duration(minutes: 50)));
    return url;
  }

  // ---------------- 코멘트 ----------------
  static const _commentSelect = '*, daily_logs(log_date), author:profiles!comments_author_id_fkey(name)';

  static Future<List<CommentItem>> myComments() async {
    final uid = sb.auth.currentUser!.id;
    final r = await sb.from('comments').select(_commentSelect).eq('student_id', uid).order('created_at', ascending: false);
    return r.map(CommentItem.fromJson).toList();
  }

  static Future<void> markCommentsRead() => sb.rpc('mark_comments_read');

  static Future<List<CommentItem>> commentsForLog(String logId) async {
    final r = await sb.from('comments').select(_commentSelect).eq('log_id', logId).order('created_at');
    return r.map(CommentItem.fromJson).toList();
  }

  static Future<List<CommentItem>> commentsForStudent(String studentId) async {
    final r = await sb.from('comments').select(_commentSelect).eq('student_id', studentId).order('created_at', ascending: false);
    return r.map(CommentItem.fromJson).toList();
  }

  static const commentBucket = 'comment-media';
  static int _mediaSeq = 0;

  /// 코멘트 사진·동영상 올리기 (보건 선생님만)
  static Future<String> uploadCommentMedia(String studentId, String logId, Uint8List bytes, MediaKind kind) async {
    final path = '$studentId/$logId/${DateTime.now().millisecondsSinceEpoch}_${_mediaSeq++}.${kind.ext}';
    await sb.storage.from(commentBucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: kind.mime));
    return path;
  }

  static Future<void> deleteCommentMedia(List<String> paths) async {
    if (paths.isEmpty) return;
    await sb.storage.from(commentBucket).remove(paths);
  }

  static Future<void> addComment(String logId, String studentId, String body,
      {List<CommentAttachment> attachments = const []}) async {
    await sb.from('comments').insert({
      'log_id': logId,
      'student_id': studentId,
      'author_id': sb.auth.currentUser!.id,
      'body': body,
      if (attachments.isNotEmpty) 'attachments': [for (final a in attachments) a.toJson()],
    });
  }

  // ---------------- 알림 ----------------
  static Future<List<AppNotification>> myNotifications() async {
    final uid = sb.auth.currentUser!.id;
    final r = await sb.from('notifications').select().eq('user_id', uid).order('created_at', ascending: false).limit(50);
    return r.map(AppNotification.fromJson).toList();
  }

  static Future<void> markNotificationsRead() async {
    final uid = sb.auth.currentUser!.id;
    await sb.from('notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()}).eq('user_id', uid).isFilter('read_at', null);
  }

  static Future<int> notifyMissing(DateTime date) async => (await sb.rpc('notify_missing', params: {'p_date': ymd(date)})) as int;

  // ---------------- 보건 선생님 ----------------
  /// 재학생만 (졸업생은 빼요)
  static Future<List<Profile>> students() async => (await allStudents()).where((s) => !s.graduated).toList();

  static Future<List<Profile>> allStudents() async {
    final r = await sb.from('profiles').select().eq('role', 'student').order('login_id');
    return r.map(Profile.fromJson).toList();
  }

  static Future<List<Profile>> teachers() async {
    final r = await sb.from('profiles').select().neq('role', 'student').order('created_at');
    return r.map(Profile.fromJson).toList();
  }

  /// 특정 날짜 모든 학생의 일지 (요약용)
  static Future<Map<String, DailyLog>> logsOn(DateTime date) async {
    final r = await sb.from('daily_logs').select(_logSelect).eq('log_date', ymd(date));
    return {for (final j in r) j['student_id'] as String: DailyLog.fromJson(j)};
  }

  static Future<Map<DateTime, int>> inputCounts(DateTime from, DateTime to) async {
    final r = await sb.rpc('daily_input_counts', params: {'p_from': ymd(from), 'p_to': ymd(to)}) as List;
    return {for (final j in r) parseYmd(j['log_date']): (j['cnt'] as num).toInt()};
  }

  /// 학생별 가장 최근 코멘트 시각
  static Future<Map<String, DateTime>> lastCommentTimes() async {
    final r = await sb.from('comments').select('student_id, created_at').order('created_at', ascending: false).limit(2000);
    final m = <String, DateTime>{};
    for (final j in r) {
      m.putIfAbsent(j['student_id'], () => DateTime.parse(j['created_at']).toLocal());
    }
    return m;
  }

  static Future<String> createStudent(int grade, int cls, int no, String name, String password) async =>
      await sb.rpc('admin_create_student', params: {
        'p_grade': grade,
        'p_class': cls,
        'p_number': no,
        'p_name': name,
        'p_password': password,
      }) as String;

  static Future<String> createTeacher(String login, String password, String role, String name) async =>
      await sb.rpc('admin_create_teacher', params: {
        'p_login': login,
        'p_password': password,
        'p_role': role,
        'p_name': name,
      }) as String;

  static Future<void> resetPassword(String userId, String pw) =>
      sb.rpc('admin_reset_password', params: {'p_user': userId, 'p_password': pw});

  static Future<void> deleteUser(String userId) async {
    // 사진 먼저 지우기 (날짜 폴더 순회)
    try {
      final days = await sb.storage.from(bucket).list(path: userId);
      for (final d in days) {
        final files = await sb.storage.from(bucket).list(path: '$userId/${d.name}');
        await deletePhotos(files.map((f) => '$userId/${d.name}/${f.name}').toList());
      }
    } catch (_) {}
    try {
      const all = SearchOptions(limit: 1000);
      final logs = await sb.storage.from(commentBucket).list(path: userId, searchOptions: all);
      for (final l in logs) {
        final files = await sb.storage.from(commentBucket).list(path: '$userId/${l.name}', searchOptions: all);
        await deleteCommentMedia(files.map((f) => '$userId/${l.name}/${f.name}').toList());
      }
    } catch (_) {}
    await sb.rpc('admin_delete_user', params: {'p_user': userId});
  }

  static Future<Map<String, int>> logCounts() async {
    final r = await sb.from('daily_logs').select('student_id');
    final m = <String, int>{};
    for (final j in r) {
      m[j['student_id']] = (m[j['student_id']] ?? 0) + 1;
    }
    return m;
  }

  // ---------------- 신체·인바디 기록 ----------------
  static Future<List<BodyRecord>> bodyRecords(String studentId) async {
    final r = await sb
        .from('body_records')
        .select()
        .eq('student_id', studentId)
        .order('measured_on')
        .order('created_at');
    return r.map(BodyRecord.fromJson).toList();
  }

  static Future<void> saveBodyRecord(BodyRecord rec) async {
    final row = rec.toRow();
    if (rec.id == null) {
      row['entered_by'] = sb.auth.currentUser!.id;
      final r = await sb.from('body_records').insert(row).select('id').single();
      rec.id = r['id'];
    } else {
      await sb.from('body_records').update(row).eq('id', rec.id!);
    }
  }

  static Future<void> deleteBodyRecord(BodyRecord rec) async {
    await sb.from('body_records').delete().eq('id', rec.id!);
    try {
      await deletePhotos(rec.photos);
    } catch (_) {}
  }

  /// 체육/영양 선생님용: 의뢰 학생의 키·체중·인바디 수치만
  static Future<List<BodyRecord>> referralBodyRecords(String studentId) async {
    final r = await sb.rpc('get_referral_body', params: {'p_student': studentId}) as List;
    return r.map((j) => BodyRecord.fromJson(Map<String, dynamic>.from(j))).toList();
  }

  static Future<HealthProfile> healthProfile(String studentId) async {
    final r = await sb.from('health_profiles').select().eq('student_id', studentId).maybeSingle();
    return r == null ? HealthProfile(studentId) : HealthProfile.fromJson(r);
  }

  /// 보건 선생님: 관리 대상 여부와 건강 문제 저장
  static Future<void> saveHealthProfile(HealthProfile hp) =>
      sb.from('health_profiles').upsert(hp.toRow(), onConflict: 'student_id');

  /// 학생: 자기 기타 건강 문제 저장
  static Future<void> saveMyConditions(String text) => sb.rpc('set_my_conditions', params: {'p_text': text});

  // ---------------- 의뢰 ----------------
  static const _refSelect = '*, student:profiles!referrals_student_id_fkey(*)';

  static Future<List<Referral>> referrals({String? studentId}) async {
    var q = sb.from('referrals').select(_refSelect);
    if (studentId != null) q = q.eq('student_id', studentId);
    final r = await q.order('created_at', ascending: false);
    return r.map(Referral.fromJson).toList();
  }

  static Future<void> createReferral(String studentId, String kind, String memo) async {
    await sb.from('referrals').insert({
      'student_id': studentId,
      'kind': kind,
      'memo': memo.isEmpty ? null : memo,
      'created_by': sb.auth.currentUser!.id,
    });
  }

  static Future<void> updateReferralMemo(String id, String memo) =>
      sb.from('referrals').update({'memo': memo}).eq('id', id);

  static Future<void> deleteReferral(String id) => sb.from('referrals').delete().eq('id', id);

  static Future<void> setReferralStatus(String id, String status) =>
      sb.rpc('set_referral_status', params: {'p_referral': id, 'p_status': status});

  static Future<List<CounselNote>> notes(String referralId) async {
    final r = await sb
        .from('counsel_notes')
        .select('*, author:profiles!counsel_notes_author_id_fkey(name)')
        .eq('referral_id', referralId)
        .order('created_at', ascending: false);
    return r.map(CounselNote.fromJson).toList();
  }

  static Future<void> addNote(String referralId, String body) async {
    await sb.from('counsel_notes').insert({'referral_id': referralId, 'author_id': sb.auth.currentUser!.id, 'body': body});
  }

  /// 체육/영양 선생님용 기록 (서버에서 허용된 항목만 돌려줌)
  static Future<List<DailyLog>> referralLogs(String studentId, DateTime from, DateTime to) async {
    final r = await sb.rpc('get_referral_logs', params: {'p_student': studentId, 'p_from': ymd(from), 'p_to': ymd(to)}) as List;
    return r.map((j) => DailyLog.fromJson({...Map<String, dynamic>.from(j), 'student_id': studentId})).toList();
  }
}
