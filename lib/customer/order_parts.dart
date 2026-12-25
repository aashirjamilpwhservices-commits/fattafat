import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import 'location_bar.dart';

// Pieces shared by Your order and Rider bulao (v2.0).

/// The saved location as one card with Change, or a button to set one.
class DeliverToCard extends StatelessWidget {
  const DeliverToCard({super.key, required this.location, required this.error, required this.onChange});
  final DeliveryLocation? location;
  final bool error;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final loc = location;
    if (loc == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: AppButton.outlined(label: S.setYourLocation, icon: AppIcons.locationOn, onPressed: onChange),
      );
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.s, Space.xs),
      borderColor: error ? AppColors.primary : AppColors.divider,
      child: Row(
        children: [
          const Icon(AppIcons.locationOn, fill: 1, color: AppColors.primary, size: Sizes.iconSmall),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(placeName(loc), style: AppText.label, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          AppButton.text(label: S.change, onPressed: onChange),
        ],
      ),
    );
  }
}

/// "Need help? Call us" under Place order.
class HelpLine extends StatelessWidget {
  const HelpLine({super.key, required this.onCall});
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(S.needHelpShort, style: AppText.bodySmall.copyWith(color: AppColors.textMuted)),
      AppButton.text(label: S.callUs, onPressed: onCall),
    ],
  );
}
