import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../data/push.dart';
import '../push_stub.dart' if (dart.library.js_interop) '../push_web.dart';
import 'theme.dart';
import 'widgets.dart';

/// 학생 홈: 휴대폰 알림을 아직 안 켰으면 켜는 방법을 보여 줘요. 이미 켰으면 아무것도 안 보여요.
class PushCard extends StatefulWidget {
  const PushCard({super.key});
  @override
  State<PushCard> createState() => _PushCardState();
}

class _PushCardState extends State<PushCard> {
  static bool _closed = false; // 앱을 다시 열 때까지 닫아 둠
  String state = PushDevice.state;
  String? key_;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (state == 'default' || state == 'granted') _prepare();
  }

  // 서버 키를 미리 받아 둠. 이미 허용한 기기는 바로 다시 등록 (주소가 바뀌었거나 다른 학생이 로그인했을 때)
  Future<void> _prepare() async {
    try {
      final k = await PushRepo.serverKey();
      if (state == 'granted') await PushRepo.register(k);
      if (mounted) setState(() => key_ = k);
    } catch (e) {
      debugPrint('push: $e'); // 알림 서버가 없으면 카드를 보여 주지 않아요.
    }
  }

  Future<void> _enable() async {
    setState(() => busy = true);
    try {
      final s = await PushDevice.ask(); // 이 앞에 await 를 두면 아이폰에서 허용 창이 안 떠요.
      if (s == 'granted') {
        await PushRepo.register(key_!);
        if (mounted) toast(context, '이제 휴대폰으로 알림이 와요.');
      }
      state = s;
    } catch (e) {
      if (mounted) toast(context, '알림을 켜지 못했어요. 잠시 뒤 다시 해 주세요.');
      debugPrint('push: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_closed) return const SizedBox.shrink();
    final (String, Widget?)? c = switch (state) {
      'default' when key_ != null => (
          '일기를 깜빡했을 때 보건 선생님이 보내는 알림을 휴대폰으로 받을 수 있어요.',
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
              onPressed: busy ? null : _enable,
              child: const Text('알림 켜기'))
        ),
      'denied' => ('알림이 막혀 있어요. 휴대폰 설정에서 이 앱(또는 브라우저)의 알림을 허용해 주세요.', null),
      'install' => ('아이폰은 사파리의 공유 버튼에서 "홈 화면에 추가"를 누르고, 홈 화면의 앱으로 들어오면 알림을 켤 수 있어요.', null),
      'native' when defaultTargetPlatform == TargetPlatform.android => (
          '휴대폰 알림은 웹앱에서 켤 수 있어요. 웹앱에서 한 번 로그인하고 "알림 켜기"를 눌러 주세요.',
          OutlinedButton(
              onPressed: () => launchUrl(Uri.parse(AppConfig.siteUrl), mode: LaunchMode.externalApplication),
              child: const Text('웹앱 열기'))
        ),
      _ => null,
    };
    if (c == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(LucideIcons.bellRing, color: C.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('휴대폰으로 알림 받기', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(c.$1, style: const TextStyle(color: C.sub, fontSize: 14, height: 1.5)),
              if (c.$2 != null) ...[const SizedBox(height: 10), c.$2!],
            ]),
          ),
          IconButton(
              tooltip: '닫기', icon: const Icon(LucideIcons.x, size: 18), onPressed: () => setState(() => _closed = true)),
        ]),
      ),
    );
  }
}
