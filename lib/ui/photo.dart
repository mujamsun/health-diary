import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../data/repo.dart';
import 'theme.dart';

/// 저장소 사진 (서명된 주소로 불러옴). 누르면 크게 보기.
class PhotoThumb extends StatelessWidget {
  final String path;
  final double size;
  final VoidCallback? onDelete;
  final String label;
  final String bucket;
  const PhotoThumb(this.path,
      {super.key, this.size = 76, this.onDelete, this.label = '음식 사진', this.bucket = Repo.bucket});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: Repo.photoUrl(path, from: bucket),
      builder: (c, s) {
        final img = s.hasData
            ? Image.network(s.data!, width: size, height: size, fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _box(const Icon(LucideIcons.image, color: C.sub)))
            : _box(const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)));
        return Stack(clipBehavior: Clip.none, children: [
          Semantics(
            label: '$label 크게 보기',
            button: true,
            child: GestureDetector(
              onTap: s.hasData ? () => _open(context, s.data!) : null,
              child: ClipRRect(borderRadius: BorderRadius.circular(10), child: img),
            ),
          ),
          if (onDelete != null)
            Positioned(
              right: -8,
              top: -8,
              child: Material(
                color: C.ink,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onDelete,
                  child: const Padding(
                    padding: EdgeInsets.all(5),
                    child: Icon(LucideIcons.x, size: 14, color: C.white, semanticLabel: '사진 지우기'),
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }

  Widget _box(Widget child) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
        child: child,
      );

  void _open(BuildContext context, String url) => showDialog(
        context: context,
        builder: (c) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton.filled(
                tooltip: '닫기',
                onPressed: () => Navigator.pop(c),
                icon: const Icon(LucideIcons.x),
              ),
            ),
          ]),
        ),
      );
}
