import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/tokens.dart';
import 'status_chip.dart';

class TimelineStep {
  const TimelineStep(this.status, this.time);
  final OrderStatus status;
  final DateTime? time;
}

/// Vertical steps with the time under each finished step.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.current, required this.times});

  final OrderStatus current;

  /// Times for placed, confirmed, out for delivery and delivered.
  final Map<OrderStatus, DateTime?> times;

  static const steps = [
    OrderStatus.placed,
    OrderStatus.confirmed,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
  ];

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
  });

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
      label: '${status.label}${done && time != null ? ', ${formatClock(time!)}' : ''}',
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
                      status.label,
                      style: (isCurrent ? AppText.itemTitle : AppText.body)
                          .copyWith(color: done ? AppColors.text : AppColors.textMuted),
                    ),
                    if (done && time != null)
                      Text(formatClock(time!), style: AppText.tabular(AppText.caption)),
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
