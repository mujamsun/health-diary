import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'emotes.dart';
import 'photo.dart';
import 'theme.dart';
import 'widgets.dart';

/// 코멘트 글과 첨부(이모티콘, 사진, 동영상, 링크)를 보여 줌
class CommentContent extends StatelessWidget {
  final CommentItem comment;
  final TextStyle style;
  const CommentContent(this.comment, {super.key, this.style = const TextStyle(fontSize: 15, height: 1.6)});

  @override
  Widget build(BuildContext context) {
    List<String> of(String type) => [for (final a in comment.attachments) if (a.type == type) a.value];
    final emotes = comment.attachments.where((a) => a.type == 'emote');
    final photos = of('photo'), videos = of('video');
    // 글 안에 적은 주소도 누를 수 있게 함께 보여 줘요.
    final links = {...of('link').map(normalizeLink).nonNulls, ...linksInText(comment.body)};
    final parts = [
      if (comment.body.isNotEmpty) Text(comment.body, style: style),
      if (emotes.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: [for (final e in emotes) EmoteImage(e.value, color: e.color)]),
      if (photos.isNotEmpty || videos.isNotEmpty)
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in photos)
            PhotoThumb(p, key: ValueKey(p), size: 96, label: '코멘트 사진', bucket: Repo.commentBucket),
          for (final v in videos) VideoThumb(v, key: ValueKey(v)),
        ]),
      for (final l in links) LinkChip(l),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, p) in parts.indexed) ...[if (i > 0) const SizedBox(height: 8), p],
    ]);
  }
}

Future<void> _openUrl(BuildContext context, String url) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) toast(context, '열지 못했어요.');
}

/// 누르면 브라우저로 여는 사이트 링크
class LinkChip extends StatelessWidget {
  final String url;
  const LinkChip(this.url, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: Material(
          color: C.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10), side: const BorderSide(color: C.border)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _openUrl(context, url),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(LucideIcons.link, size: 16, color: C.primary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(url.replaceFirst(RegExp(r'^https?://'), ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, color: C.primary, fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// 동영상 칸. 누르면 재생 창을 열어요.
class VideoThumb extends StatefulWidget {
  final String path;
  const VideoThumb(this.path, {super.key});
  @override
  State<VideoThumb> createState() => _VideoThumbState();
}

class _VideoThumbState extends State<VideoThumb> {
  bool opening = false;

  Future<void> _open() async {
    setState(() => opening = true);
    try {
      final url = await Repo.photoUrl(widget.path, from: Repo.commentBucket);
      if (!mounted) return;
      // 윈도우 앱은 앱 안에서 재생할 수 없어서 브라우저로 열어요.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
        await _openUrl(context, url);
      } else {
        showDialog(context: context, builder: (_) => _VideoDialog(url));
      }
    } catch (e) {
      if (mounted) toast(context, '동영상을 열지 못했어요: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: '코멘트 동영상 재생',
        button: true,
        excludeSemantics: true,
        child: Material(
          color: C.ink,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: opening ? null : _open,
            child: SizedBox(
              width: 96,
              height: 96,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (opening)
                  const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: C.white))
                else
                  const Icon(LucideIcons.circlePlay, color: C.white, size: 32),
                const SizedBox(height: 4),
                const Text('동영상', style: TextStyle(fontSize: 12, color: C.white)),
              ]),
            ),
          ),
        ),
      );
}

class _VideoDialog extends StatefulWidget {
  final String url;
  const _VideoDialog(this.url);
  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  late final VideoPlayerController ctl = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  Object? error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await ctl.initialize();
      if (!mounted) return;
      setState(() {});
      await ctl.play();
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        backgroundColor: C.ink,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: '닫기',
              color: C.white,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(LucideIcons.x),
            ),
          ),
          Flexible(
            child: ValueListenableBuilder(
              valueListenable: ctl,
              builder: (c, v, _) {
                if (error != null || v.hasError) return _failed();
                if (!v.isInitialized) return const Loading();
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(ctl))),
                  Row(children: [
                    IconButton(
                      tooltip: v.isPlaying ? '멈추기' : '재생',
                      color: C.white,
                      onPressed: () => v.isPlaying ? ctl.pause() : ctl.play(),
                      icon: Icon(v.isPlaying ? LucideIcons.pause : LucideIcons.play),
                    ),
                    Expanded(
                      child: VideoProgressIndicator(ctl,
                          allowScrubbing: true, colors: const VideoProgressColors(playedColor: C.primary)),
                    ),
                    const SizedBox(width: 16),
                  ]),
                ]);
              },
            ),
          ),
        ]),
      );

  /// 기기가 지원하지 않는 형식(예: 일부 아이폰 영상)일 때
  Widget _failed() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('이 기기에서 바로 재생할 수 없는 동영상이에요.', textAlign: TextAlign.center, style: TextStyle(color: C.white)),
          const SizedBox(height: 14),
          FilledButton(onPressed: () => _openUrl(context, widget.url), child: const Text('브라우저로 열기')),
        ]),
      );
}
