import 'package:material_ui/material_ui.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class CommentsScreen extends StatefulWidget {
  final Profile me;
  const CommentsScreen({super.key, required this.me});
  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  late Future<List<CommentItem>> f = _load();

  Future<List<CommentItem>> _load() async {
    final r = await Repo.myComments();
    // 화면을 열면 읽음 처리 (이번 화면에서는 '새 코멘트' 표시를 유지)
    if (r.any((c) => c.readAt == null)) Repo.markCommentsRead().catchError((_) {});
    return r;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CommentItem>>(
      future: f,
      builder: (c, s) {
        if (s.hasError) return ErrorView(s.error!, onRetry: () => setState(() => f = _load()));
        if (!s.hasData) return const Loading();
        final list = s.data!;
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => f = _load());
            await f;
          },
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: [
            MaxWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('선생님 코멘트', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('보건 선생님이 내 기록에 남긴 말이에요.', style: TextStyle(color: C.sub)),
                const SizedBox(height: 16),
                if (list.isEmpty) const Panel(child: EmptyState(icon: 'empty_comment', text: '아직 받은 코멘트가 없어요.')),
                for (final cm in list) ...[
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        if (cm.readAt == null) ...[const Badge2('새 코멘트'), const SizedBox(width: 8)],
                        Expanded(
                          child: Text('${cm.logDate != null ? mdLabel(cm.logDate!) : ''} 기록에 대한 코멘트',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        ),
                        Text(whenLabel(cm.createdAt), style: const TextStyle(fontSize: 13, color: C.sub)),
                      ]),
                      const SizedBox(height: 8),
                      Text(cm.body, style: const TextStyle(fontSize: 15, height: 1.6)),
                      const SizedBox(height: 6),
                      Text(cm.authorName ?? '보건 선생님', style: const TextStyle(fontSize: 13, color: C.sub)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                ],
              ]),
            ),
          ]),
        );
      },
    );
  }
}
