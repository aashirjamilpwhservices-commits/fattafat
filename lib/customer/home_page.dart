import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import '../widgets/store_banner.dart';
import 'location_bar.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(storeStatusProvider);
    final restaurants = ref.watch(restaurantsProvider);
    final phone = ref.watch(contactNumberProvider);
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= Breakpoints.expanded ? 3 : (width >= Breakpoints.medium ? 2 : 1);
    final gap = Space.betweenCards(width);

    Future<void> reload() async {
      ref.invalidate(storeStatusProvider);
      ref.invalidate(restaurantsProvider);
      await ref.read(restaurantsProvider.future);
    }

    Widget body;
    if (restaurants.hasValue) {
      final list = restaurants.requireValue;
      body = list.isEmpty
          ? EmptyState(
              icon: AppIcons.restaurant,
              message: S.comingSoon,
              helper: S.comingSoonHelp,
              actionLabel: S.whatsappUs,
              actionIcon: AppIcons.whatsapp,
              onAction: () => whatsappNumber(phone),
            )
          : ResponsiveGrid(
              columns: cols,
              gap: gap,
              children: [for (final r in list) RestaurantCard(restaurant: r)],
            );
    } else if (restaurants.hasError) {
      body = ErrorState(onRetry: reload);
    } else {
      body = ResponsiveGrid(columns: cols, gap: gap, children: List.generate(cols * 2, (_) => const _CardSkeleton()));
    }

    return PageScaffold(
      onRefresh: reload,
      children: [
        if (status.hasValue)
          StoreBanner(status: status.requireValue)
        else if (!status.hasError)
          const Skeleton.box(height: Sizes.touch),
        const SizedBox(height: Space.l),
        const LocationBar(),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: S.restaurants),
        body,
      ],
    );
  }
}

class RestaurantCard extends StatelessWidget {
  const RestaurantCard({super.key, required this.restaurant});
  final RestaurantSummary restaurant;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final muted = !r.openNow;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.go('/r/${r.id}'),
      semanticLabel: '${r.name}, ${r.openNow ? S.open : S.closed}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FoodImage(url: r.imageUrl, semanticLabel: r.name, radius: 0, greyed: muted),
          Padding(
            padding: const EdgeInsets.all(Space.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.name,
                  style: AppText.title.copyWith(color: muted ? AppColors.textMuted : AppColors.text),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: Space.s),
                Wrap(
                  spacing: Space.m,
                  runSpacing: Space.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OpenChip(open: r.openNow),
                    IconText(icon: AppIcons.schedule, text: S.aboutMinutes(r.etaMinutes)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => const AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SkeletonImage(),
        Padding(padding: EdgeInsets.all(Space.cardPadding), child: SkeletonLines(lines: 2)),
      ],
    ),
  );
}

/// Shown for any address that isn't a page.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) => PageScaffold(
    children: [
      EmptyState(
        icon: AppIcons.search,
        message: S.pageNotFound,
        helper: S.pageNotFoundHelp,
        actionLabel: S.goHome,
        actionIcon: AppIcons.home,
        onAction: () => context.go('/'),
      ),
    ],
  );
}
