import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'repo.dart';

/// 오늘의 미션: 기간(n주 i일) 동안 하루 목표를 [goalDays]일 해내면 별점 [stars]개
class Mission {
  final String id;
  final String title;
  final String amount;
  final DateTime start, end;
  final int weeks, days, totalDays, goalDays, stars;

  // 학생 화면
  final Set<String> dates; // 다 했다고 표시한 날 (yyyy-MM-dd)
  final bool completed;

  // 보건 선생님 화면 (학생 수)
  final int members, checkedToday, completedCount;

  Mission.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        title = j['title'],
        amount = j['amount'],
        start = parseYmd(j['start_date']),
        end = parseYmd(j['end_date']),
        weeks = j['weeks'],
        days = j['days'],
        totalDays = j['total_days'],
        goalDays = j['goal_days'],
        stars = j['stars'],
        dates = {...((j['dates'] as List?) ?? []).cast<String>()},
        completed = j['completed'] == true,
        members = j['members'] ?? 0,
        checkedToday = j['checked_today'] ?? 0,
        completedCount = j['completed'] is int ? j['completed'] : 0;

  bool isActive(DateTime today) => !today.isBefore(start) && !today.isAfter(end);
  bool isOver(DateTime today) => today.isAfter(end);
  bool checkedOn(DateTime d) => dates.contains(ymd(d));

  String get periodText => periodLabel(weeks, days);
  String get rangeText => '${mdLabel(start)} ~ ${mdLabel(end)}';
  String get goalText => goalDays == totalDays ? '$periodText 동안 매일' : '$periodText 중 $goalDays일';
}

/// 2주 3일 / 2주 / 3일
String periodLabel(int weeks, int days) => [if (weeks > 0) '$weeks주', if (days > 0) '$days일'].join(' ');

class StarAward {
  final String title;
  final int stars;
  final DateTime createdAt;
  StarAward.fromJson(Map<String, dynamic> j)
      : title = j['title'],
        stars = j['stars'],
        createdAt = DateTime.parse(j['created_at']).toLocal();
}

class MyMissions {
  final DateTime today; // 서버가 정한 한국 날짜
  final int totalStars;
  final List<Mission> missions;
  final List<StarAward> awards;
  MyMissions.fromJson(Map<String, dynamic> j)
      : today = parseYmd(j['today']),
        totalStars = j['total_stars'],
        missions = _list(j['missions']).map(Mission.fromJson).toList(),
        awards = _list(j['awards']).map(StarAward.fromJson).toList();

  /// 오늘 할 미션 (오늘 완수한 것도 하루 동안은 보여 줌)
  List<Mission> get todays => missions.where((m) => m.isActive(today) && (!m.completed || m.checkedOn(today))).toList();
}

class MissionList {
  final DateTime today;
  final List<Mission> missions;
  MissionList.fromJson(Map<String, dynamic> j)
      : today = parseYmd(j['today']),
        missions = _list(j['missions']).map(Mission.fromJson).toList();
}

class MemberProgress {
  final String name, loginId;
  final Set<String> dates;
  final bool completed;
  MemberProgress.fromJson(Map<String, dynamic> j)
      : name = j['name'],
        loginId = j['login_id'],
        dates = {...(j['dates'] as List).cast<String>()},
        completed = j['completed'];
}

class StarTotal {
  final String name, loginId;
  final int stars, missions;
  StarTotal.fromJson(Map<String, dynamic> j)
      : name = j['name'],
        loginId = j['login_id'],
        stars = j['stars'],
        missions = j['missions'];
}

List<Map<String, dynamic>> _list(dynamic v) => (v as List).map((e) => Map<String, dynamic>.from(e)).toList();

class MissionRepo {
  /// 앱이 먼저 업데이트되고 서버에 미션 SQL을 아직 실행하지 않은 경우
  static bool notInstalled(Object e) => e is PostgrestException && e.code == 'PGRST202';

  // ---------------- 학생 ----------------
  static Future<MyMissions> mine() async => MyMissions.fromJson(Map<String, dynamic>.from(await sb.rpc('my_missions')));

  /// 오늘 다 했다는 표시. 이번 표시로 완수했으면 받은 별 수, 아니면 0.
  static Future<int> check(String id) async => (await sb.rpc('check_mission', params: {'p_mission': id})) as int;

  static Future<void> uncheck(String id) => sb.rpc('uncheck_mission', params: {'p_mission': id});

  // ---------------- 보건 선생님 ----------------
  static Future<MissionList> all() async =>
      MissionList.fromJson(Map<String, dynamic>.from(await sb.rpc('list_missions')));

  static Future<List<MemberProgress>> progress(String id) async =>
      _list(await sb.rpc('mission_progress', params: {'p_mission': id})).map(MemberProgress.fromJson).toList();

  static Future<List<StarTotal>> starTotals() async =>
      _list(await sb.rpc('star_totals')).map(StarTotal.fromJson).toList();

  static Future<void> create({
    required String title,
    required String amount,
    required DateTime start,
    required int weeks,
    required int days,
    required int goalDays,
    required int stars,
    required List<String> studentIds,
  }) =>
      sb.rpc('create_mission', params: {
        'p_title': title,
        'p_amount': amount,
        'p_start': ymd(start),
        'p_weeks': weeks,
        'p_days': days,
        'p_goal_days': goalDays,
        'p_stars': stars,
        'p_students': studentIds,
      });

  static Future<void> delete(String id) => sb.rpc('delete_mission', params: {'p_mission': id});
}
