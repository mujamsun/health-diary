import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../data/models.dart';
import '../data/repo.dart';
import 'emotes.dart';
import 'theme.dart';
import 'widgets.dart';

/// 아직 보내지 않은 첨부. 사진·동영상은 보낼 때 올려요.
class PendingAttachment {
  final String type; // emote | photo | video | link
  final String value; // 이모티콘 이름, 링크 주소, 파일 이름
  final XFile? file;
  final MediaKind? media;
  final String? color; // 이모티콘 색
  const PendingAttachment(this.type, this.value, {this.file, this.media, this.color});
}

/// 쓰고 있는 코멘트. 다른 날짜를 보고 와도 남아 있도록 화면이 들고 있어요.
class CommentDraft extends ChangeNotifier {
  static const maxItems = 20;
  static const maxFileBytes = 50 * 1024 * 1024;

  final text = TextEditingController();
  final List<PendingAttachment> items = [];
  bool sending = false;
  bool _disposed = false;

  bool get isEmpty => text.text.trim().isEmpty && items.isEmpty;

  void changed(VoidCallback f) {
    if (_disposed) return;
    f();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    text.dispose();
    super.dispose();
  }

  /// 파일을 올리고 코멘트를 저장해요. 실패하면 올린 파일을 지우고 쓰던 내용은 그대로 둬요.
  Future<void> send(String logId, String studentId) async {
    final body = text.text.trim();
    final list = [...items];
    final uploaded = <String>[];
    var saving = false;
    changed(() => sending = true);
    try {
      final done = <CommentAttachment>[];
      for (final a in list) {
        var value = a.value;
        if (a.file != null) {
          value = await Repo.uploadCommentMedia(studentId, logId, await a.file!.readAsBytes(), a.media!);
          uploaded.add(value);
        }
        done.add(CommentAttachment(a.type, value, color: a.color));
      }
      saving = true;
      await Repo.addComment(logId, studentId, body, attachments: done);
      changed(() {
        text.clear();
        items.clear();
      });
    } catch (e) {
      // 저장 중 연결이 끊기면 서버에는 저장됐을 수 있으니, 서버가 거절했을 때만 지워요.
      if (!saving || e is PostgrestException) {
        try {
          await Repo.deleteCommentMedia(uploaded);
        } catch (_) {}
      }
      rethrow;
    } finally {
      changed(() => sending = false);
    }
  }
}

/// 코멘트 쓰기: 글 + 이모티콘, 사진, 동영상, 링크
class CommentComposer extends StatefulWidget {
  final CommentDraft draft;
  final String logId;
  final String studentId;
  final VoidCallback onSent;
  const CommentComposer(
      {super.key, required this.draft, required this.logId, required this.studentId, required this.onSent});
  @override
  State<CommentComposer> createState() => _CommentComposerState();
}

class _CommentComposerState extends State<CommentComposer> {
  static const _colorKey = 'emote_color';
  bool showEmotes = false;
  EmoteColor color = EmoteColor.pink;

  CommentDraft get d => widget.draft;

  void _add(PendingAttachment a) {
    if (d.items.length >= CommentDraft.maxItems) {
      toast(context, '첨부는 ${CommentDraft.maxItems}개까지 넣을 수 있어요.');
      return;
    }
    d.changed(() => d.items.add(a));
  }

  @override
  void initState() {
    super.initState();
    _loadColor();
  }

  /// 마지막으로 고른 이모티콘 색을 기억해요.
  Future<void> _loadColor() async {
    final saved = (await SharedPreferences.getInstance()).getString(_colorKey);
    if (saved != null && mounted) setState(() => color = EmoteColor.byName(saved));
  }

  Future<void> _pickColor(EmoteColor c) async {
    setState(() => color = c);
    await (await SharedPreferences.getInstance()).setString(_colorKey, c.name);
  }

  int _indexOf(Emote e) =>
      d.items.indexWhere((a) => a.type == 'emote' && a.value == e.name && a.color == color.name);

  void _toggleEmote(Emote e) {
    final i = _indexOf(e);
    if (i >= 0) {
      d.changed(() => d.items.removeAt(i));
    } else {
      _add(PendingAttachment('emote', e.name, color: color.name));
    }
  }

  Future<void> _pick({required bool video}) async {
    final what = video ? '동영상' : '사진';
    try {
      final picker = ImagePicker();
      final files = video
          ? [await picker.pickVideo(source: ImageSource.gallery)].nonNulls
          : await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80);
      for (final x in files) {
        final media = MediaKind.of(x.name, mime: x.mimeType, video: video);
        final size = await x.length();
        if (!mounted) return;
        if (media == null) {
          toast(context, video ? 'mp4, mov, webm, 3gp 동영상만 넣을 수 있어요.' : 'jpg, png, webp, heic, gif 사진만 넣을 수 있어요.');
        } else if (size > CommentDraft.maxFileBytes) {
          toast(context, '$what 하나는 50MB까지 넣을 수 있어요. 더 짧게 줄여 주세요.');
        } else {
          _add(PendingAttachment(video ? 'video' : 'photo', x.name.replaceFirst('scaled_', ''), file: x, media: media));
        }
      }
    } catch (e) {
      if (mounted) toast(context, '$what을 불러오지 못했어요: ${friendlyError(e)}');
    }
  }

  Future<void> _addLink() async {
    final url = await showDialog<String>(context: context, builder: (_) => const _LinkDialog());
    if (url != null && mounted) _add(PendingAttachment('link', url));
  }

  Future<void> _send() async {
    if (d.isEmpty) {
      toast(context, '글이나 첨부를 넣어 주세요.');
      return;
    }
    try {
      await d.send(widget.logId, widget.studentId);
      if (mounted) {
        setState(() => showEmotes = false);
        toast(context, '코멘트를 보냈어요. 학생 앱에 알림이 떠요.');
      }
      widget.onSent();
    } catch (e) {
      if (mounted) toast(context, _errorText(e));
    }
  }

  /// 서버에 첨부용 설정(20261222030000_comment_attachments.sql)을 아직 안 했을 때 알기 쉽게
  String _errorText(Object e) {
    final s = e.toString();
    if (s.contains('Bucket not found') || s.contains("'attachments' column")) {
      return '서버에 첨부 기능이 아직 설정되지 않았어요. 글만 보낼 수 있어요.';
    }
    return '코멘트를 보내지 못했어요: ${friendlyError(e)}';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: d,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LabeledField(
            '학생에게 남길 말',
            TextField(
              controller: d.text,
              enabled: !d.sending,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(hintText: '예: 시험 기간이라도 6시간은 꼭 자도록 해요.'),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _tool(LucideIcons.smile, '이모티콘', () => setState(() => showEmotes = !showEmotes), on: showEmotes),
            _tool(LucideIcons.image, '사진', () => _pick(video: false)),
            _tool(LucideIcons.video, '동영상', () => _pick(video: true)),
            _tool(LucideIcons.link, '링크', _addLink),
          ]),
          if (showEmotes) ...[const SizedBox(height: 8), _emotePanel()],
          if (d.items.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: [for (final a in d.items) _preview(a)]),
          ],
          const SizedBox(height: 10),
          FilledButton(
            onPressed: d.sending ? null : _send,
            child: Text(d.sending ? '보내는 중이에요…' : '코멘트 보내기 (학생에게 알림)'),
          ),
        ]),
      );

  Widget _tool(IconData icon, String label, VoidCallback onTap, {bool on = false}) => OutlinedButton.icon(
        onPressed: d.sending ? null : onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          backgroundColor: on ? C.mint : null,
          side: BorderSide(color: on ? C.primary : C.border),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label),
      );

  Widget _emotePanel() => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Wrap(alignment: WrapAlignment.center, children: [for (final c in EmoteColor.all) _colorButton(c)]),
          const SizedBox(height: 4),
          Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
            for (final e in Emote.all) _emoteButton(e, _indexOf(e) >= 0),
          ]),
        ]),
      );

  Widget _colorButton(EmoteColor c) => Tooltip(
        message: c.label,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          selected: c == color,
          label: '${c.label} 이모티콘',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: d.sending ? null : () => _pickColor(c),
            child: Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c == color ? C.primary : Colors.transparent, width: 2),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.skin, shape: BoxShape.circle, border: Border.all(color: C.border)),
              ),
            ),
          ),
        ),
      );

  Widget _emoteButton(Emote e, bool on) => Semantics(
        button: true,
        selected: on,
        label: e.label,
        excludeSemantics: true,
        child: Material(
          color: on ? C.mint : Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10), side: BorderSide(color: on ? C.primary : Colors.transparent)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: d.sending ? null : () => _toggleEmote(e),
            child: SizedBox(
              width: 72,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [EmoteImage(e.name, color: color.name), Text(e.label, style: const TextStyle(fontSize: 12))]),
              ),
            ),
          ),
        ),
      );

  Widget _preview(PendingAttachment a) {
    final child = a.type == 'emote'
        ? EmoteImage(a.value, color: a.color)
        : Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                switch (a.type) {
                  'photo' => LucideIcons.image,
                  'video' => LucideIcons.video,
                  _ => LucideIcons.link,
                },
                size: 16,
                color: C.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(a.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
            ),
          ]);
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: child),
        IconButton(
          tooltip: '첨부 빼기',
          onPressed: d.sending ? null : () => d.changed(() => d.items.remove(a)),
          icon: const Icon(LucideIcons.x, size: 16),
        ),
      ]),
    );
  }
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog();
  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final ctl = TextEditingController();
  String? error;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  void _ok() {
    final url = normalizeLink(ctl.text);
    if (url == null) {
      setState(() => error = '주소를 다시 확인해 주세요.');
    } else {
      Navigator.pop(context, url);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('사이트 링크 넣기'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(hintText: 'https://', errorText: error),
          onSubmitted: (_) => _ok(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: _ok,
            child: const Text('넣기'),
          ),
        ],
      );
}
