import 'package:material_ui/material_ui.dart';

/// 코멘트 이모티콘 목록.
/// 그림은 assets/emotes 아래 색 폴더의 "이름.png" 를 써요. 파일이 없으면 [emoji]가 대신 보여요.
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

/// 이모티콘 피부색. [name]은 assets/emotes 아래 폴더 이름이에요.
class EmoteColor {
  final String name;
  final String label;
  final Color skin;
  const EmoteColor(this.name, this.label, this.skin);

  static const mint = EmoteColor('mint', '민트', Color(0xFFBDFDD5));
  static const pink = EmoteColor('pink', '핑크', Color(0xFFFFD7DD));
  static const all = [
    pink,
    EmoteColor('orange', '주황', Color(0xFFFFC581)),
    EmoteColor('yellow', '노랑', Color(0xFFFFEFA6)),
    mint,
    EmoteColor('sky', '하늘', Color(0xFFCAE3FC)),
    EmoteColor('purple', '보라', Color(0xFFE1D3FA)),
    EmoteColor('white', '흰색', Color(0xFFF3F2F0)),
  ];

  /// 색을 고를 수 있기 전에 보낸 이모티콘에는 색이 없어서 원래 색인 민트로 보여 줘요.
  static EmoteColor byName(String? name) => all.where((c) => c.name == name).firstOrNull ?? mint;
}

class EmoteImage extends StatelessWidget {
  final String name;
  final String? color;
  final double size;
  const EmoteImage(this.name, {super.key, this.color, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final e = Emote.byName(name);
    return Semantics(
      label: '${e?.label ?? '알 수 없는'} 이모티콘',
      image: true,
      excludeSemantics: true,
      child: Image.asset(
        'assets/emotes/${EmoteColor.byName(color).name}/$name.png',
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
