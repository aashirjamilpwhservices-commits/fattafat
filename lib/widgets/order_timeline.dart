import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'status_chip.dart';

class TimelineStep {
  const TimelineStep(this.status, this.time);
  final OrderStatus status;
  final DateTime? time;
}

/// Vertical steps with the time under each finished step.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.current, required this.times, this.kind = 'shop'});

  final OrderStatus current;

  /// shop, parcel or errand: picks the words for each step.
  final String kind;

  /// Times for placed, confirmed, out for delivery and delivered.
  final Map<OrderStatus, DateTime?> times;

  static const steps = [OrderStatus.placed, OrderStatus.confirmed, OrderStatus.outForDelivery, OrderStatus.delivered];

  @override
  Widget build(BuildContext context) {
    final currentIndex = steps.indexOf(current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++)
          _StepRow(
            status: steps[i],
            done: i <= currentIndex,
            isCurrent: i == currentIndex,
            isLast: i == steps.length - 1,
            nextDone: i + 1 <= currentIndex,
            time: times[steps[i]],
            label: steps[i].labelFor(kind),
          ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.status,
    required this.done,
    required this.isCurrent,
    required this.isLast,
    required this.nextDone,
    required this.time,
    required this.label,
  });

  final String label;
  final OrderStatus status;
  final bool done;
  final bool isCurrent;
  final bool isLast;
  final bool nextDone;
  final DateTime? time;

  @override
  Widget build(BuildContext context) {
    final dotColor = done ? status.foreground : AppColors.divider;
    return Semantics(
      label: '$label${done && time != null ? ', ${formatClock(time!)}' : ''}',
      selected: isCurrent,
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: Sizes.timelineDot,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: Motion.of(context, Motion.normal),
                    curve: Motion.standard,
                    width: Sizes.timelineDot,
                    height: Sizes.timelineDot,
                    decoration: BoxDecoration(
                      color: done ? status.background : AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: dotColor, width: Sizes.timelineLine),
                    ),
                    child: done
                        ? Icon(status.icon, size: Sizes.iconInButton - Space.xs, color: status.foreground)
                        : null,
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: Sizes.timelineLine,
                        color: nextDone ? AppColors.outline : AppColors.divider,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: (isCurrent ? AppText.itemTitle : AppText.body).copyWith(
                        color: done ? AppColors.text : AppColors.textMuted,
                      ),
                    ),
                    if (done && time != null) Text(formatClock(time!), style: AppText.tabular(AppText.caption)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four steps in one row for My orders: Placed, Confirmed, On the way,
/// Delivered, with their symbols. Done steps are green, the current one uses
/// its status colour, the rest are grey. Updates live without moving.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.current});
  final OrderStatus current;

  static String _label(OrderStatus s) => s == OrderStatus.outForDelivery ? S.stepOnTheWay : s.label;

  @override
  Widget build(BuildContext context) {
    final steps = OrderTimeline.steps;
    final at = steps.indexOf(current);
    Widget dot(int i) {
      final s = steps[i];
      final done = i < at || (i == at && s == OrderStatus.delivered);
      final now = i == at && !done;
      final (bg, fg, border) = done
          ? (AppColors.deliveredBg, AppColors.deliveredFg, AppColors.deliveredFg)
          : now
          ? (s.foreground, AppColors.onPrimary, s.foreground)
          : (AppColors.surface, AppColors.textMuted, AppColors.outline);
      return AnimatedContainer(
        duration: Motion.of(context, Motion.normal),
        width: Sizes.stepDot,
        height: Sizes.stepDot,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: border, width: Sizes.timelineLine),
        ),
        child: Icon(s.icon, size: Sizes.iconSmall - Space.xs, color: fg),
      );
    }

    return Semantics(
      label: [for (var i = 0; i <= at && i < steps.length; i++) _label(steps[i])].join(', '),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: Sizes.stepDot,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // The line runs from this dot to the next, half on each side.
                        Row(
                          children: [
                            Expanded(
                              child: i == 0
                                  ? const SizedBox()
                                  : Container(
                                      height: Sizes.timelineLine,
                                      color: i <= at ? AppColors.deliveredFg : AppColors.divider,
                                    ),
                            ),
                            Expanded(
                              child: i == steps.length - 1
                                  ? const SizedBox()
                                  : Container(
                                      height: Sizes.timelineLine,
                                      color: i < at ? AppColors.deliveredFg : AppColors.divider,
                                    ),
                            ),
                          ],
                        ),
                        dot(i),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    _label(steps[i]),
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(
                      color: i == at && steps[i] != OrderStatus.delivered ? steps[i].foreground : AppColors.textMuted,
                      fontWeight: i == at ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
