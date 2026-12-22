import 'package:material_ui/material_ui.dart';

const starColor = Color(0xFFF2A900);

/// ★ 12
class StarCount extends StatelessWidget {
  final int count;
  final double size;
  const StarCount(this.count, {super.key, this.size = 16});
  @override
  Widget build(BuildContext context) => Semantics(
        label: '별 $count개',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.star_rounded, color: starColor, size: size + 6),
          const SizedBox(width: 2),
          Text('$count', style: TextStyle(fontSize: size, fontWeight: FontWeight.w700)),
        ]),
      );
}
