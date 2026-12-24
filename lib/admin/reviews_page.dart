import '../core/admin_path.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/live.dart';
import '../data/models.dart';
import '../widgets/layout.dart';
import '../widgets/stars.dart';
import '../widgets/states.dart';
import 'admin_widgets.dart';
import 'menu_chip.dart';

final adminReviewSummaryProvider = FutureProvider<ReviewSummary>((ref) {
  ref.watch(liveReviewsProvider);
  return ref.read(adminRepoProvider).reviewSummary();
});

final adminReviewsProvider = FutureProvider.family<List<ReviewRow>, int?>((ref, stars) {
  ref.watch(liveReviewsProvider);
  return ref.read(adminRepoProvider).reviews(stars: stars);
});

/// Customer reviews of FattaFat: average, total, newest first, filter by stars.
class ReviewsPage extends ConsumerStatefulWidget {
  const ReviewsPage({super.key});

  @override
  ConsumerState<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends ConsumerState<ReviewsPage> {
  int? _stars;

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(adminReviewSummaryProvider).value;
    final async = ref.watch(adminReviewsProvider(_stars));
    final width = MediaQuery.sizeOf(context).width;

    Widget body;
    if (async.hasValue) {
      final list = async.requireValue;
      body = list.isEmpty
          ? EmptyState(icon: AppIcons.star, message: _stars == null ? S.noReviews : S.noReviewsForFilter)
          : ResponsiveGrid(
              columns: width >= Breakpoints.large ? 2 : 1,
              gap: Space.m,
              children: [for (final r in list) _ReviewCard(row: r)],
            );
    } else if (async.hasError) {
      body = ErrorState(onRetry: () => ref.invalidate(adminReviewsProvider(_stars)));
    } else {
      body = const AdminListSkeleton();
    }

    return AdminPage(
      title: S.reviewsTitle,
      onRefresh: () async {
        ref.invalidate(adminReviewSummaryProvider);
        ref.invalidate(adminReviewsProvider(_stars));
        await ref.read(adminReviewsProvider(_stars).future);
      },
      children: [
        if (summary != null)
          Wrap(
            spacing: Space.xl,
            runSpacing: Space.s,
            children: [
              _Figure(
                label: S.averageRating,
                child: summary.average == null
                    ? Text('—', style: AppText.tabular(AppText.headline))
                    : StarScore(summary.average!, style: AppText.headline),
              ),
              _Figure(
                label: S.reviewsTotal,
                child: Text('${summary.reviews}', style: AppText.tabular(AppText.headline)),
              ),
            ],
          ),
        const SizedBox(height: Space.l),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MenuChip<int?>(
              icon: AppIcons.star,
              value: _stars,
              isDefault: _stars == null,
              choices: [
                const MenuChoice(null, S.allStars, icon: AppIcons.star),
                for (var i = 5; i >= 1; i--) MenuChoice(i, S.starsLabel(i), icon: AppIcons.star),
              ],
              onSelected: (v) => setState(() => _stars = v),
            ),
            if (_stars != null) ClearFiltersButton(onPressed: () => setState(() => _stars = null)),
          ],
        ),
        const SizedBox(height: Space.xl),
        body,
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppText.label),
      const SizedBox(height: Space.xs),
      child,
    ],
  );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.row});
  final ReviewRow row;

  @override
  Widget build(BuildContext context) {
    final r = row.review;
    final comment = (r.comment ?? '').trim();
    return AppCard(
      onTap: () => context.go('$adminRoot/orders/${r.orderId}'),
      semanticLabel: '${row.orderNumber}, ${S.starsLabel(r.rating)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: StarPicker(value: r.rating, size: Sizes.icon),
              ),
              const ExcludeSemantics(child: Icon(AppIcons.chevronRight, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: Space.s),
          Text(
            comment.isEmpty ? S.noComment : comment,
            style: AppText.body.copyWith(color: comment.isEmpty ? AppColors.textMuted : AppColors.text),
          ),
          const SizedBox(height: Space.s),
          Text(
            '${row.orderNumber} · ${row.customerName} · ${formatDateTime(r.createdAt)}',
            style: AppText.tabular(AppText.bodySmall),
          ),
        ],
      ),
    );
  }
}
