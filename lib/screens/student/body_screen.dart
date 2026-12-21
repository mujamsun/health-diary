import 'package:material_ui/material_ui.dart';
import '../../data/models.dart';
import '../../ui/body_records.dart';
import '../../ui/widgets.dart';

/// 학생: 키·체중·인바디 기록과 변화 그래프
class BodyScreen extends StatelessWidget {
  final Profile me;
  const BodyScreen({super.key, required this.me});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          const MaxWidth(
            child: Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: Text('내 몸 기록', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
          ),
          MaxWidth(child: BodyRecordsPanel(studentId: me.id, viewer: BodyViewer.student)),
        ],
      );
}
