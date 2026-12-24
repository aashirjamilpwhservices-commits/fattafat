import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../data/models.dart';
import 'layout.dart';

/// The open / closed banner customers see on Home. Also used as the
/// admin Settings preview.
class StoreBanner extends StatelessWidget {
  const StoreBanner({super.key, required this.status});
  final StoreStatus status;

  @override
  Widget build(BuildContext context) {
    final opens = formatTimeOfDay(status.opensAt);
    final closes = formatTimeOfDay(status.closesAt);
    if (status.openNow) {
      final allDay = status.opensAt == status.closesAt;
      return InfoBanner.success(text: allDay ? S.openNow : S.openUntil(closes), icon: AppIcons.delivered);
    }
    final msg = status.closedMessage.trim();
    return InfoBanner(
      icon: AppIcons.schedule,
      // The app adds the time itself; the switch being off has no time to add.
      text: [if (msg.isNotEmpty) msg, if (status.isOpen) S.orderingStartsAt(opens)].join('\n'),
    );
  }
}
