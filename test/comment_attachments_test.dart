import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_diary/data/models.dart';
import 'package:health_diary/ui/comment_composer.dart';
import 'package:health_diary/ui/emotes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> row({String body = '', List? attachments}) => {
      'id': 'c1',
      'log_id': 'l1',
      'student_id': 's1',
      'body': body,
      'created_at': '2026-12-22T00:00:00Z',
      'attachments': ?attachments,
    };

void main() {
  test('링크 정리: 웹 주소만 받는다', () {
    expect(normalizeLink(' naver.com '), 'https://naver.com');
    expect(normalizeLink('http://a.kr/b?c=1'), 'http://a.kr/b?c=1');
    for (final bad in ['', '안녕 하세요', 'naver', 'javascript:alert(1)', 'file:///etc/passwd', 'https://a.kr@evil.com']) {
      expect(normalizeLink(bad), isNull, reason: bad);
    }
  });

  test('글 속 주소를 조사·문장부호 없이 찾는다', () {
    expect(linksInText('https://a.kr/x에서 봐요. (https://b.kr/y). https://a.kr/x'), ['https://a.kr/x', 'https://b.kr/y']);
    expect(linksInText('주소 없음'), isEmpty);
  });

  test('사진·동영상 형식 확인', () {
    expect(MediaKind.of('a.MOV', video: true)?.mime, 'video/quicktime');
    expect(MediaKind.of('scaled', mime: 'image/png', video: false)?.ext, 'png');
    expect(MediaKind.of('a.avi', mime: 'video/x-msvideo', video: true), isNull);
    expect(MediaKind.of('a.mp4', video: false), isNull);
  });

  test('첨부 칸이 없는 예전 코멘트도 읽는다', () {
    final old = CommentItem.fromJson(row(body: '잘했어요'));
    expect(old.attachments, isEmpty);
    expect(old.attachmentSummary, '');
    final c = CommentItem.fromJson(row(attachments: [
      {'type': 'photo', 'value': 'p1'},
      {'type': 'emote', 'value': 'emote_clap'},
      {'type': 'photo', 'value': 'p2'},
    ]));
    expect(c.attachmentSummary, '이모티콘 1개 · 사진 2장');
  });

  test('색마다 이모티콘 그림 파일이 모두 있다', () {
    for (final c in EmoteColor.all) {
      for (final e in Emote.all) {
        expect(File('assets/emotes/${c.name}/${e.name}.png').existsSync(), isTrue, reason: '${c.name} ${e.name}');
      }
    }
  });

  test('이모티콘 색을 저장하고 읽는다', () {
    const pink = CommentAttachment('emote', 'emote_clap', color: 'pink');
    expect(CommentAttachment.fromJson(pink.toJson()).color, 'pink');
    // 색이 생기기 전에 보낸 이모티콘은 민트
    final old = CommentAttachment.fromJson({'type': 'emote', 'value': 'emote_clap'});
    expect(EmoteColor.byName(old.color), EmoteColor.mint);
    expect(old.toJson().containsKey('color'), isFalse);
  });

  testWidgets('이모티콘과 링크를 넣고 뺄 수 있다', (t) async {
    SharedPreferences.setMockInitialValues({});
    final draft = CommentDraft();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: CommentComposer(draft: draft, logId: 'l', studentId: 's', onSent: () {}),
        ),
      ),
    ));
    await t.tap(find.text('이모티콘'));
    await t.pumpAndSettle();
    for (final e in Emote.all) {
      expect(find.text(e.label), findsOneWidget);
    }
    await t.tap(find.text('박수'));
    await t.pump();
    expect(draft.items.single.value, 'emote_clap');
    expect(draft.items.single.color, 'pink');
    // 다른 색은 따로 더해지고, 고른 색을 기억한다
    await t.tap(find.bySemanticsLabel('하늘 이모티콘'));
    await t.pumpAndSettle();
    await t.tap(find.text('박수'));
    await t.pump();
    expect(draft.items.map((a) => a.color), ['pink', 'sky']);
    expect((await SharedPreferences.getInstance()).getString('emote_color'), 'sky');
    await t.tap(find.text('박수'));
    await t.pump();
    await t.tap(find.bySemanticsLabel('핑크 이모티콘'));
    await t.pumpAndSettle();
    await t.tap(find.text('박수'));
    await t.pump();
    expect(draft.items, isEmpty);

    await t.tap(find.text('링크'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '주소아님');
    await t.tap(find.text('넣기'));
    await t.pump();
    expect(find.text('주소를 다시 확인해 주세요.'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'youtube.com/watch?v=1');
    await t.tap(find.text('넣기'));
    await t.pumpAndSettle();
    expect(draft.items.single.value, 'https://youtube.com/watch?v=1');
    await t.tap(find.byTooltip('첨부 빼기'));
    await t.pump();
    expect(draft.isEmpty, isTrue);
  });
}
