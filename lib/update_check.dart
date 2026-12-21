import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';
import 'reload_stub.dart' if (dart.library.js_interop) 'reload_web.dart';
import 'ui/theme.dart';

/// 새 버전 알림과 업데이트
///  - CI 가 빌드할 때 APP_BUILD(빌드 번호)를 넣고, 사이트에 version.json 을 올려요.
///  - 앱은 시작할 때 version.json 을 읽어 더 높은 번호가 있으면 알려 줘요.
class AppVersion {
  static const build = int.fromEnvironment('APP_BUILD', defaultValue: 0);
  static String get label => build == 0 ? '개발용' : '1.0.$build';
}

class RemoteVersion {
  final int build;
  final String version;
  final String notes;
  RemoteVersion(this.build, this.version, this.notes);
}

Future<RemoteVersion?> fetchRemoteVersion() async {
  if (AppConfig.siteUrl.isEmpty) return null;
  try {
    final uri = Uri.parse('${AppConfig.siteUrl}version.json?t=${DateTime.now().millisecondsSinceEpoch}');
    final r = await http.get(uri).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    return RemoteVersion((j['build'] as num).toInt(), j['version']?.toString() ?? '', j['notes']?.toString() ?? '');
  } catch (_) {
    return null;
  }
}

String get _downloadUrl {
  final base = '${AppConfig.siteUrl}download/';
  if (kIsWeb) return AppConfig.siteUrl;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => '${base}health-diary.apk',
    _ => base,
  };
}

/// 업데이트하기: 웹은 새로고침, 안드로이드는 APK 받기, PC 는 다운로드 페이지 열기
Future<void> applyUpdate() async {
  if (kIsWeb) {
    await reloadPage();
    return;
  }
  await launchUrl(Uri.parse(_downloadUrl), mode: LaunchMode.externalApplication);
}

bool _shownThisRun = false;

/// 새 버전이 있으면 창을 띄움. [manual] 이면 최신일 때도 알려 줌.
Future<void> checkForUpdate(BuildContext context, {bool manual = false}) async {
  if (AppVersion.build == 0 && !manual) return;
  if (!manual && _shownThisRun) return;
  final remote = await fetchRemoteVersion();
  if (!context.mounted) return;
  if (remote == null) {
    if (manual) _snack(context, '업데이트 정보를 확인하지 못했어요. 인터넷 연결을 확인해 주세요.');
    return;
  }
  if (remote.build <= AppVersion.build) {
    if (manual) _snack(context, '지금 최신 버전이에요 (${AppVersion.label}).');
    return;
  }
  _shownThisRun = true;
  final how = kIsWeb
      ? '업데이트를 누르면 화면을 새로 불러와요.'
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => '업데이트를 누르면 새 설치 파일(APK)을 받아요. 받은 파일을 열어 설치하면 기록은 그대로 남아요.',
          _ => '업데이트를 누르면 다운로드 페이지가 열려요. 새 파일을 받아 이전 앱 대신 실행해 주세요.',
        };
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('새 버전이 나왔어요'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('지금 ${AppVersion.label} → 새 버전 ${remote.version}', style: const TextStyle(fontWeight: FontWeight.w700)),
        if (remote.notes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('바뀐 점: ${remote.notes}'),
        ],
        const SizedBox(height: 8),
        Text(how, style: const TextStyle(color: C.sub, fontSize: 14)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('나중에')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: () {
            Navigator.pop(c);
            applyUpdate();
          },
          child: const Text('업데이트'),
        ),
      ],
    ),
  );
}

void _snack(BuildContext context, String msg) =>
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(msg)));
