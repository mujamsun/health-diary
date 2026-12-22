import 'package:material_ui/material_ui.dart';

/// 코멘트 이모티콘 목록.
/// 그림은 assets/icons 폴더의 "이름.png" 를 써요. 파일이 없으면 [emoji]가 대신 보이고,
/// 같은 이름으로 파일을 넣으면 코드 수정 없이 그림으로 바뀌어요.
class Emote {
  final String name;
  final String label;
  final String emoji;
  const Emote(this.name, this.label, this.emoji);

  static const all = [
    Emote('emote_laugh', '웃기', '😆'),
    Emote('emote_thumbsup', '따봉', '👍'),
    Emote('emote_glare', '째려보기', '😒'),
    Emote('emote_cry', '울기', '😭'),
    Emote('emote_beg', '빌기', '🙏'),
    Emote('emote_clap', '박수', '👏'),
    Emote('emote_awkward', '난감', '😅'),
    Emote('emote_angry', '화내기', '😡'),
    Emote('emote_heart', '하트·응원', '💚'),
    Emote('emote_fighting', '화이팅', '💪'),
    Emote('emote_star', '잘했어요', '🌟'),
    Emote('emote_thanks', '고마워요', '🙇'),
    Emote('emote_sleepy', '졸려요', '😴'),
    Emote('emote_sick', '아파요', '🤒'),
    Emote('emote_surprised', '깜짝', '😲'),
    Emote('emote_question', '궁금해요', '🤔'),
  ];

  static Emote? byName(String name) => all.where((e) => e.name == name).firstOrNull;
}

class EmoteImage extends StatelessWidget {
  final String name;
  final double size;
  const EmoteImage(this.name, {super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final e = Emote.byName(name);
    return Semantics(
      label: '${e?.label ?? '알 수 없는'} 이모티콘',
      image: true,
      excludeSemantics: true,
      child: Image.asset(
        'assets/icons/$name.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, _, _) => SizedBox(
          width: size,
          height: size,
          child: Center(child: Text(e?.emoji ?? '🙂', style: TextStyle(fontSize: size * 0.62, height: 1))),
        ),
      ),
    );
  }
}
