import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'theme.dart';

/// 도트 아이콘 (assets/icons/<name>.png)
class Dot extends StatelessWidget {
  final String name;
  final double size;
  const Dot(this.name, {super.key, this.size = 32});
  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/icons/$name.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      );
}

/// 흰 카드
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.radius = 18});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(radius)),
        child: child,
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? icon;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.icon, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [
        if (icon != null) ...[Dot(icon!, size: 28), const SizedBox(width: 8)],
        Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
        ?trailing,
      ]);
}

/// 선택 칩 (선택되면 초록 배경)
class Pill extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final String? icon;
  const Pill({super.key, required this.label, required this.on, this.onTap, this.icon});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? C.primary : C.white,
          shape: StadiumBorder(side: BorderSide(color: on ? C.primary : C.border)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: icon != null ? 10 : 14, vertical: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Dot(icon!, size: 24), const SizedBox(width: 6)],
                  Text(label,
                      style: TextStyle(
                          fontSize: 14, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? C.white : C.ink)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// 큰 그림 선택 버튼 (스트레스, 강도 등)
class IconChoice extends StatelessWidget {
  final String label;
  final String icon;
  final bool on;
  final VoidCallback onTap;
  const IconChoice({super.key, required this.label, required this.icon, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? C.mint : C.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? C.primary : C.border, width: on ? 2 : 1)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Dot(icon, size: 40),
                const SizedBox(height: 4),
                Text(label,
                    style: TextStyle(
                        fontSize: 14, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? C.primaryDark : C.ink)),
              ]),
            ),
          ),
        ),
      );
}

/// − 1.5컵 + 조절기 (0.5 단위)
class CupStepper extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final String unit;
  final String label;
  const CupStepper({super.key, required this.value, required this.onChanged, this.unit = '컵', this.label = ''});
  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, String tip, VoidCallback? f) => SizedBox(
          width: 40,
          height: 40,
          child: IconButton.outlined(
            tooltip: tip,
            onPressed: f,
            padding: EdgeInsets.zero,
            icon: Icon(i, size: 18),
            style: IconButton.styleFrom(side: const BorderSide(color: C.border)),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(LucideIcons.minus, '$label 반 컵 줄이기', value <= 0 ? null : () => onChanged((value - 0.5).clamp(0, 99))),
      SizedBox(
          width: 58,
          child: Text('${fmtCups(value)}$unit',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
      btn(LucideIcons.plus, '$label 반 컵 늘리기', () => onChanged(value + 0.5)),
    ]);
  }
}

String fmtCups(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

class Badge2 extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const Badge2(this.text, {super.key, this.bg = C.warn, this.fg = C.white});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      );
}

class EmptyState extends StatelessWidget {
  final String icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(children: [
          Dot(icon, size: 72),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: C.sub, fontSize: 15)),
        ]),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(
        padding: EdgeInsets.all(32),
        child: CircularProgressIndicator(color: C.primary),
      ));
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorView(this.error, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(LucideIcons.triangleAlert, color: C.warn),
            const SizedBox(height: 8),
            Text(friendlyError(error), textAlign: TextAlign.center, style: const TextStyle(color: C.sub)),
            if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('다시 시도')),
          ]),
        ),
      );
}

String friendlyError(Object e) {
  final s = e.toString();
  if (s.contains('Invalid login credentials')) return '아이디 또는 비밀번호가 맞지 않아요.';
  if (s.contains('SocketException') || s.contains('Failed host lookup') || s.contains('ClientException')) {
    return '인터넷 연결을 확인해 주세요.';
  }
  final m = RegExp(r'message: ([^,]+)').firstMatch(s);
  if (m != null) return m.group(1)!;
  return s.length > 160 ? '${s.substring(0, 160)}…' : s;
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirm(BuildContext context, String title, String body, {String ok = '확인', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger ? C.warn : C.primary, minimumSize: const Size(64, 44)),
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// 라벨 + 입력
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const LabeledField(this.label, this.child, {super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        child,
      ]);
}

/// 화면 폭 제한 (넓은 화면에서 모바일 레이아웃을 가운데로)
class MaxWidth extends StatelessWidget {
  final double width;
  final Widget child;
  const MaxWidth({super.key, this.width = 560, required this.child});
  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width), child: child));
}
