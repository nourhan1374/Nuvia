import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/glass_card.dart';

// Building blocks of a mode space (see ModeHubScreen).

class HubStatTile extends StatelessWidget {
  const HubStatTile(this.icon, this.label, this.value, this.color, {super.key});
  final IconData icon;
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(19)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11.5)),
        ],
      ),
    );
  }
}
