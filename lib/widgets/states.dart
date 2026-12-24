import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'app_button.dart';
import 'shimmer.dart';

/// Symbol, one-line message, one action button.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.helper,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.secondary,
  });

  final IconData icon;
  final String message;
  final String? helper;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final Widget? secondary;

  @override
  // Only as tall as its content, also in a panel with room to spare.
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Sizes.readingMaxWidth),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: const BoxDecoration(color: AppColors.primaryContainer, shape: BoxShape.circle),
                child: Padding(
                  padding: const EdgeInsets.all(Space.l),
                  child: Icon(icon, size: Sizes.iconLarge, color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: Space.l),
            Text(message, style: AppText.title, textAlign: TextAlign.center),
            if (helper != null) ...[
              const SizedBox(height: Space.xs),
              Text(helper!, style: AppText.bodySmall, textAlign: TextAlign.center),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: Space.xl),
              AppButton(label: actionLabel!, icon: actionIcon, onPressed: onAction),
            ],
            if (secondary != null) ...[const SizedBox(height: Space.s), secondary!],
          ],
        ),
      ),
    ),
  );
}

/// Error with Try again.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, this.message = S.loadError, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: AppIcons.wifiOff,
    message: message,
    actionLabel: S.tryAgain,
    actionIcon: AppIcons.refresh,
    onAction: onRetry,
  );
}

/// Grey loading shape with the shimmer. Matches the shape of what is loading.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.width, this.height = Sizes.skeletonLine, this.radius = Space.xs});

  const Skeleton.box({super.key, this.width, required this.height}) : radius = Radii.smallImage;

  const Skeleton.pill({super.key, this.width, this.height = Sizes.chipHeight}) : radius = Radii.pill;

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => ShimmerBox(width: width, height: height, radius: radius);
}

/// Skeleton for an aspect-ratio image.
class SkeletonImage extends StatelessWidget {
  const SkeletonImage({super.key, this.aspectRatio = Sizes.bannerImageAspect});
  final double aspectRatio;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspectRatio,
    child: const Skeleton.box(height: double.infinity),
  );
}

/// Several text-line skeletons.
class SkeletonLines extends StatelessWidget {
  const SkeletonLines({super.key, this.lines = 3});
  final int lines;

  @override
  Widget build(BuildContext context) => Semantics(
    label: S.loading,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines; i++) ...[
          if (i > 0) const SizedBox(height: Space.s),
          FractionallySizedBox(widthFactor: i == 0 ? 0.6 : (i.isEven ? 0.9 : 0.75), child: const Skeleton()),
        ],
      ],
    ),
  );
}
