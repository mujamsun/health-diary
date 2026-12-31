import 'package:intl/intl.dart';

const mealSlots = ['아침', '간식1', '점심', '간식2', '저녁', '간식3'];
const mealSlotLabel = {'아침': '아침', '간식1': '간식', '점심': '점심', '간식2': '간식', '저녁': '저녁', '간식3': '간식'};
const mealSlotIcon = {
  '아침': 'meal_breakfast',
  '간식1': 'meal_snack',
  '점심': 'meal_lunch',
  '간식2': 'meal_snack',
  '저녁': 'meal_dinner',
  '간식3': 'meal_snack'
};
const places = ['집', '학교', '식당', '편의점', '기타'];
const placeIcon = {'집': 'place_home', '학교': 'place_school', '식당': 'place_restaurant', '편의점': 'place_store', '기타': 'place_etc'};
const exSlots = ['아침', '점심', '저녁'];
const exKinds = ['걷기(등하교)', '체육', '달리기', '구기', '헬스', '기타'];
const exIcon = {'걷기(등하교)': 'ex_walk', '체육': 'ex_pe', '달리기': 'ex_run', '구기': 'ex_ball', '헬스': 'ex_gym', '기타': 'ex_etc'};
const intensities = ['가볍게', '보통', '힘들게'];
const intensityIcon = {'가볍게': 'intensity_light', '보통': 'intensity_mid', '힘들게': 'intensity_hard'};
const stresses = ['낮음', '중간', '높음'];
const stressIcon = {'낮음': 'stress_low', '중간': 'stress_mid', '높음': 'stress_high'};
const drinkKinds = ['이온음료', '카페인 음료', '주스', '우유']; // 기타 음료는 otherDrinks 목록
const drinkIcon = {'이온음료': 'drink_ion', '카페인 음료': 'drink_caffeine', '주스': 'drink_juice', '우유': 'drink_milk', '기타': 'drink_etc'};
const symptomList = ['두통', '복통', '감기 기운', '피로', '생리통', '기타'];
const symptomIcon = {'두통': 'sym_headache', '복통': 'sym_stomach', '감기 기운': 'sym_cold', '피로': 'sym_tired', '생리통': 'sym_period', '기타': 'sym_etc'};

final _d = DateFormat('yyyy-MM-dd');
String ymd(DateTime d) => _d.format(d);
DateTime parseYmd(String s) => _d.parse(s);
DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String mdLabel(DateTime d) => '${d.month}월 ${d.day}일';
String mdwLabel(DateTime d) => '${d.month}월 ${d.day}일 ${DateFormat.EEEE('ko').format(d)}';
const weekdayShort = ['월', '화', '수', '목', '금', '토', '일'];

double _num(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
double? _numN(dynamic v) => v == null ? null : _num(v);
String? _time(dynamic v) => v == null ? null : v.toString().substring(0, 5);

class Profile {
  final String id;
  final String role;
  final String loginId;
  final String name;
  final int? grade, classNo, number;
  final DateTime? firstLoginAt;
  final bool graduated;
  Profile.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        role = j['role'],
        loginId = j['login_id'],
        name = j['name'],
        grade = j['grade'],
        classNo = j['class_no'],
        number = j['number'],
        firstLoginAt = j['first_login_at'] == null ? null : DateTime.parse(j['first_login_at']).toLocal(),
        graduated = j['graduated_on'] != null;
  String get classLabel => grade == null ? '' : '$grade학년 $classNo반 $number번';
  String get roleLabel =>
      const {'student': '학생', 'nurse': '보건 선생님', 'pe': '체육 선생님', 'nutrition': '영양 선생님'}[role] ?? role;
}

class FoodItem {
  String name;
  double cups;
  FoodItem(this.name, this.cups);
  Map<String, dynamic> toJson() => {'name': name, 'cups': cups};
  factory FoodItem.fromJson(Map<String, dynamic> j) => FoodItem(j['name'] ?? '', _num(j['cups']));
}

class Meal {
  final String slot;
  String? place;
  List<FoodItem> foods;
  List<String> photos;
  Meal(this.slot, {this.place, List<FoodItem>? foods, List<String>? photos})
      : foods = foods ?? [],
        photos = photos ?? [];
  factory Meal.fromJson(Map<String, dynamic> j) => Meal(j['slot'],
      place: j['place'],
      foods: ((j['foods'] as List?) ?? []).map((e) => FoodItem.fromJson(Map<String, dynamic>.from(e))).toList(),
      photos: ((j['photos'] as List?) ?? []).cast<String>());
  bool get hasContent => photos.isNotEmpty || foods.any((f) => f.name.trim().isNotEmpty);
  String get foodText => foods.where((f) => f.name.trim().isNotEmpty).map((f) => '${f.name} ${fmt(f.cups)}컵').join(', ');
  Map<String, dynamic> toRow(String logId) => {
        'log_id': logId,
        'slot': slot,
        'place': place,
        'foods': foods.where((f) => f.name.trim().isNotEmpty).map((f) => f.toJson()).toList(),
        'photos': photos,
      };
}

class Exercise {
  final String timeSlot;
  String? kind;
  String? kindEtc;
  int? minutes;
  String? intensity;
  Exercise(this.timeSlot, {this.kind, this.kindEtc, this.minutes, this.intensity});
  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(j['time_slot'],
      kind: j['kind'], kindEtc: j['kind_etc'], minutes: j['minutes'], intensity: j['intensity']);
  bool get hasContent => kind != null && (minutes ?? 0) > 0;
  String get kindText => kind == '기타' && (kindEtc ?? '').isNotEmpty ? kindEtc! : (kind ?? '');
  Map<String, dynamic> toRow(String logId) => {
        'log_id': logId,
        'time_slot': timeSlot,
        'kind': kind,
        'kind_etc': kindEtc,
        'minutes': minutes,
        'intensity': intensity,
      };
}

String fmt(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String sleepText(double? h) {
  if (h == null) return '-';
  final hh = h.floor();
  final mm = ((h - hh) * 60).round();
  return mm == 0 ? '$hh시간' : '$hh시간 $mm분';
}

class DailyLog {
  String? id;
  final String studentId;
  final DateTime date;
  double? sleepHours;
  String? sleepStart, wakeTime;
  String? stress;
  List<String> symptoms;
  String? symptomEtc, medicine, memo;
  double waterCups;
  Map<String, double> drinks;
  List<FoodItem> otherDrinks; // 기타 음료 (이름 + 컵)
  Map<String, Meal> meals;
  Map<String, Exercise> exercises;
  DateTime? updatedAt;

  DailyLog.empty(this.studentId, this.date)
      : symptoms = [],
        waterCups = 0,
        drinks = {for (final k in drinkKinds) k: 0},
        otherDrinks = [],
        meals = {for (final s in mealSlots) s: Meal(s)},
        exercises = {for (final s in exSlots) s: Exercise(s)};

  factory DailyLog.fromJson(Map<String, dynamic> j) {
    final l = DailyLog.empty(j['student_id'], parseYmd(j['log_date']));
    l.id = j['id'];
    l.sleepHours = _numN(j['sleep_hours']);
    l.sleepStart = _time(j['sleep_start']);
    l.wakeTime = _time(j['wake_time']);
    l.stress = j['stress'];
    l.symptoms = ((j['symptoms'] as List?) ?? []).cast<String>();
    l.symptomEtc = j['symptom_etc'];
    l.medicine = j['medicine'];
    l.memo = j['memo'];
    l.waterCups = _num(j['water_cups']);
    final d = Map<String, dynamic>.from(j['drinks'] ?? {});
    for (final k in drinkKinds) {
      l.drinks[k] = _num(d[k]);
    }
    l.otherDrinks = ((d['기타목록'] as List?) ?? [])
        .map((e) => FoodItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    // 예전 형식(기타 1칸) 호환
    if (l.otherDrinks.isEmpty && _num(d['기타']) > 0) {
      l.otherDrinks.add(FoodItem((d['기타이름'] ?? '기타').toString(), _num(d['기타'])));
    }
    for (final m in (j['meals'] as List? ?? [])) {
      final meal = Meal.fromJson(Map<String, dynamic>.from(m));
      l.meals[meal.slot] = meal;
    }
    for (final e in (j['exercises'] as List? ?? [])) {
      final ex = Exercise.fromJson(Map<String, dynamic>.from(e));
      l.exercises[ex.timeSlot] = ex;
    }
    l.updatedAt = j['updated_at'] == null ? null : DateTime.parse(j['updated_at']).toLocal();
    return l;
  }

  Map<String, dynamic> toRow() => {
        'student_id': studentId,
        'log_date': ymd(date),
        'sleep_hours': sleepHours,
        'sleep_start': sleepStart,
        'wake_time': wakeTime,
        'stress': stress,
        'symptoms': symptoms,
        'symptom_etc': symptomEtc,
        'medicine': medicine,
        'memo': memo,
        'water_cups': waterCups,
        'drinks': {
          ...drinks,
          '기타목록': otherDrinks.where((f) => f.name.trim().isNotEmpty || f.cups > 0).map((f) => f.toJson()).toList(),
        },
      };

  // 홈 화면 진행 상황 (5개 영역)
  bool get doneSleep => sleepHours != null && stress != null;
  bool get doneMeal => meals.values.any((m) => m.hasContent);
  bool get doneExercise => exercises.values.any((e) => e.hasContent);
  bool get doneWater => waterCups > 0 || drinkTotal > 0;
  bool get doneEtc =>
      symptoms.isNotEmpty || (medicine ?? '').trim().isNotEmpty || (memo ?? '').trim().isNotEmpty;
  int get doneCount => [doneSleep, doneMeal, doneExercise, doneWater, doneEtc].where((b) => b).length;

  double get drinkTotal =>
      drinks.values.fold(0.0, (a, b) => a + b) + otherDrinks.fold(0.0, (a, f) => a + f.cups);
  int get mealCount => meals.values.where((m) => m.hasContent).length;
  int get waterMl => (waterCups * 180).round();
  bool get needsAttention => stress == '높음' || symptoms.isNotEmpty;
  List<String> get symptomTexts =>
      symptoms.map((s) => s == '기타' && (symptomEtc ?? '').isNotEmpty ? '기타: $symptomEtc' : s).toList();
  String get drinksText => [
        for (final k in drinkKinds)
          if ((drinks[k] ?? 0) > 0) '$k ${fmt(drinks[k]!)}컵',
        for (final f in otherDrinks)
          if (f.cups > 0) '${f.name.trim().isEmpty ? '기타' : f.name.trim()} ${fmt(f.cups)}컵',
      ].join(' · ');
  int get exerciseMinutes => exercises.values.where((e) => e.hasContent).fold(0, (a, e) => a + (e.minutes ?? 0));
}

/// 코멘트 첨부 하나. value 는 이모티콘 이름, 저장소 경로, 링크 주소 중 하나예요.
class CommentAttachment {
  final String type; // emote | photo | video | link
  final String value;
  final String? color; // 이모티콘 색
  const CommentAttachment(this.type, this.value, {this.color});
  CommentAttachment.fromJson(Map<String, dynamic> j)
      : type = j['type'],
        value = j['value'],
        color = j['color'];
  Map<String, dynamic> toJson() => {'type': type, 'value': value, 'color': ?color};
}

/// 첨부 파일의 확장자와 형식
class MediaKind {
  final String ext;
  final String mime;
  const MediaKind(this.ext, this.mime);

  static const _photo = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'gif': 'image/gif',
  };
  static const _video = {
    'mp4': 'video/mp4',
    'm4v': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    '3gp': 'video/3gpp',
  };

  /// 파일 이름의 확장자로 정하고, 없으면 [mime]으로 정해요. 넣을 수 없는 형식이면 null.
  static MediaKind? of(String name, {String? mime, required bool video}) {
    final map = video ? _video : _photo;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (map[ext] case final m?) return MediaKind(ext, m);
    final m = mime?.split(';').first;
    final hit = map.entries.where((e) => e.value == m).firstOrNull;
    return hit == null ? null : MediaKind(hit.key, hit.value);
  }
}

/// 입력한 사이트 주소를 https 주소로 정리. 웹 주소가 아니면 null.
String? normalizeLink(String input) {
  final t = input.trim();
  if (t.isEmpty || t.contains(RegExp(r'\s'))) return null;
  final u = Uri.tryParse(t.contains('://') ? t : 'https://$t');
  if (u == null || !(u.isScheme('http') || u.isScheme('https'))) return null;
  if (!RegExp(r'[^.]\.[^.]').hasMatch(u.host) || u.userInfo.isNotEmpty) return null;
  return u.toString();
}

/// 글 안에 적힌 http(s) 주소들
List<String> linksInText(String text) => RegExp(r"https?://[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+")
    .allMatches(text)
    .map((m) => normalizeLink(m[0]!.replaceFirst(RegExp(r"[.,!?:;')\]]+$"), '')))
    .nonNulls
    .toSet()
    .toList();

class CommentItem {
  final String id;
  final String logId;
  final String studentId;
  final String body;
  final List<CommentAttachment> attachments;
  final DateTime createdAt;
  final DateTime? readAt;
  final DateTime? logDate;
  final String? authorName;
  CommentItem.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        logId = j['log_id'],
        studentId = j['student_id'],
        body = j['body'],
        attachments = [
          for (final a in j['attachments'] as List? ?? const [])
            CommentAttachment.fromJson(Map<String, dynamic>.from(a)),
        ],
        createdAt = DateTime.parse(j['created_at']).toLocal(),
        readAt = j['read_at'] == null ? null : DateTime.parse(j['read_at']).toLocal(),
        logDate = j['daily_logs'] == null ? null : parseYmd(j['daily_logs']['log_date']),
        authorName = j['author'] == null ? null : j['author']['name'];

  /// '사진 2장 · 링크 1개' 처럼 첨부를 짧게. 첨부가 없으면 빈 글.
  String get attachmentSummary => [
        for (final (type, label) in const [
          ('emote', '이모티콘 %개'),
          ('photo', '사진 %장'),
          ('video', '동영상 %개'),
          ('link', '링크 %개'),
        ])
          if (attachments.where((a) => a.type == type).length case final n when n > 0) label.replaceFirst('%', '$n'),
      ].join(' · ');
}

class Referral {
  final String id;
  final String studentId;
  final String kind; // exercise | nutrition
  final String? memo;
  final String status; // requested | in_progress | done
  final DateTime createdAt;
  final DateTime updatedAt;
  final Profile? student;
  Referral.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        studentId = j['student_id'],
        kind = j['kind'],
        memo = j['memo'],
        status = j['status'],
        createdAt = DateTime.parse(j['created_at']).toLocal(),
        updatedAt = DateTime.parse(j['updated_at']).toLocal(),
        student = j['student'] == null ? null : Profile.fromJson(Map<String, dynamic>.from(j['student']));
  String get kindLabel => kind == 'exercise' ? '맞춤형 운동 상담·지도' : '영양 상담·교육';
  String get toLabel => kind == 'exercise' ? '체육 선생님' : '영양 선생님';
  String get statusLabel => statusLabels[status] ?? status;
}

const statusLabels = {'requested': '새 의뢰', 'in_progress': '상담 중', 'done': '완료'};

class CounselNote {
  final String id;
  final String body;
  final DateTime createdAt;
  final String? authorName;
  CounselNote.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        body = j['body'],
        createdAt = DateTime.parse(j['created_at']).toLocal(),
        authorName = j['author'] == null ? null : j['author']['name'];
}

class AppNotification {
  final String id;
  final String title;
  final String? body;
  final DateTime createdAt;
  final DateTime? readAt;
  AppNotification.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        title = j['title'],
        body = j['body'],
        createdAt = DateTime.parse(j['created_at']).toLocal(),
        readAt = j['read_at'] == null ? null : DateTime.parse(j['read_at']).toLocal();
}

String whenLabel(DateTime t) {
  final now = DateTime.now();
  final diff = now.difference(t);
  if (diff.inMinutes < 1) return '방금';
  if (diff.inHours < 1) return '${diff.inMinutes}분 전';
  if (diff.inDays < 1 && now.day == t.day) return '오늘 ${DateFormat('HH:mm').format(t)}';
  return '${t.month}월 ${t.day}일 ${DateFormat('HH:mm').format(t)}';
}

// ---------------- 신체·인바디 기록 ----------------
const glucoseTimings = ['공복', '식후', '기타'];

/// 그래프로 볼 수 있는 항목
class BodyMetric {
  final String key;
  final String label;
  final String unit;
  final double? Function(BodyRecord r) value;
  const BodyMetric(this.key, this.label, this.unit, this.value);
}

final inbodyMetrics = <BodyMetric>[
  BodyMetric('height', '키', 'cm', (r) => r.heightCm),
  BodyMetric('weight', '체중', 'kg', (r) => r.weightKg),
  BodyMetric('muscle', '골격근량', 'kg', (r) => r.muscleKg),
  BodyMetric('fat', '체지방량', 'kg', (r) => r.fatKg),
  BodyMetric('fatPct', '체지방률', '%', (r) => r.fatPct),
];
final bpSysMetric = BodyMetric('bpSys', '수축기', 'mmHg', (r) => r.bpSys?.toDouble());
final bpDiaMetric = BodyMetric('bpDia', '이완기', 'mmHg', (r) => r.bpDia?.toDouble());
final glucoseMetric = BodyMetric('glucose', '혈당', 'mg/dL', (r) => r.glucose?.toDouble());

class BodyRecord {
  String? id;
  final String studentId;
  DateTime measuredOn;
  double? heightCm, weightKg, muscleKg, fatKg, fatPct;
  int? bpSys, bpDia, glucose;
  String? glucoseTiming;
  String? memo;
  List<String> photos;
  String? enteredBy;

  BodyRecord.empty(this.studentId, this.measuredOn) : photos = [];

  factory BodyRecord.fromJson(Map<String, dynamic> j) {
    final r = BodyRecord.empty(j['student_id'], parseYmd(j['measured_on']));
    r.id = j['id'];
    r.heightCm = _numN(j['height_cm']);
    r.weightKg = _numN(j['weight_kg']);
    r.muscleKg = _numN(j['muscle_kg']);
    r.fatKg = _numN(j['fat_kg']);
    r.fatPct = _numN(j['fat_pct']);
    r.bpSys = (j['bp_sys'] as num?)?.toInt();
    r.bpDia = (j['bp_dia'] as num?)?.toInt();
    r.glucose = (j['glucose'] as num?)?.toInt();
    r.glucoseTiming = j['glucose_timing'];
    r.memo = j['memo'];
    r.photos = ((j['photos'] as List?) ?? []).cast<String>();
    r.enteredBy = j['entered_by'];
    return r;
  }

  Map<String, dynamic> toRow() => {
        if (id != null) 'id': id,
        'student_id': studentId,
        'measured_on': ymd(measuredOn),
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'muscle_kg': muscleKg,
        'fat_kg': fatKg,
        'fat_pct': fatPct,
        'bp_sys': bpSys,
        'bp_dia': bpDia,
        'glucose': glucose,
        'glucose_timing': glucose == null ? null : glucoseTiming,
        'memo': (memo ?? '').trim().isEmpty ? null : memo!.trim(),
        'photos': photos,
      };

  bool get hasBp => bpSys != null || bpDia != null;
  bool get isEmpty =>
      inbodyMetrics.every((m) => m.value(this) == null) &&
      !hasBp &&
      glucose == null &&
      photos.isEmpty &&
      (memo ?? '').trim().isEmpty;

  /// 목록에 보여 줄 수치 요약
  List<String> get summary => [
        for (final m in inbodyMetrics)
          if (m.value(this) != null) '${m.label} ${fmt(m.value(this)!)}${m.unit}',
        if (hasBp) '혈압 ${bpSys ?? '-'}/${bpDia ?? '-'}',
        if (glucose != null) '혈당 $glucose${glucoseTiming == null ? '' : '($glucoseTiming)'}',
      ];
}

class HealthProfile {
  final String studentId;
  bool trackBp;
  bool trackGlucose;
  String? conditions;
  HealthProfile(this.studentId, {this.trackBp = false, this.trackGlucose = false, this.conditions});
  factory HealthProfile.fromJson(Map<String, dynamic> j) => HealthProfile(j['student_id'],
      trackBp: j['track_bp'] ?? false, trackGlucose: j['track_glucose'] ?? false, conditions: j['conditions']);
  Map<String, dynamic> toRow() => {
        'student_id': studentId,
        'track_bp': trackBp,
        'track_glucose': trackGlucose,
        'conditions': (conditions ?? '').trim().isEmpty ? null : conditions!.trim(),
      };
}
