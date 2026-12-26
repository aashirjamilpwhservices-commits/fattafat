import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/shop_image.dart';
import '../widgets/states.dart';
import 'add_to_cart.dart';
import 'quantity.dart';

/// Opens the item sheet at `/item/<id>`, so Back closes it and the link can be shared.
void openItem(BuildContext context, String id) => context.push('/item/$id');

/// An item card (v2.0 section 1): photo, name (two lines at most), shop, price, the old price
/// crossed out, and Add, which becomes minus, quantity, plus in the same place. The rest of the
/// card opens the item. An item of a closed shop says Closed and can't be added.
class ItemCard extends ConsumerWidget {
  const ItemCard({super.key, required this.item, this.showShop = true});
  final FoundItem item;
  final bool showShop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = item;
    final ordering = ref.watch(orderingProvider);
    final canAdd = i.shopOpen && !ordering.closed;
    final inCart = ref.watch(cartProvider.select((c) => c.quantityOf(i.id)));
    final old = i.oldPrice != null && i.oldPrice! > i.price ? i.oldPrice : null;

    final Widget action = !canAdd
        ? Text(S.closed, style: AppText.label.copyWith(color: AppColors.textMuted))
        : inCart > 0
        ? CartStepper(id: i.id, name: i.name, quantity: inCart)
        : AppButton.tonal(
            label: S.add,
            icon: AppIcons.add,
            size: AppButtonSize.small,
            semanticLabel: S.addItem(i.name),
            onPressed: () => addToCart(context, ref, i.asMenuItem, restaurantId: i.shopId, restaurantName: i.shopName),
          );

    final label = [
      i.name,
      if (showShop) S.inShop(i.shopName),
      formatPrice(i.price),
      if (old != null) S.wasPrice(formatPrice(old)),
      if (!canAdd) S.closed,
    ].join(', ');

    return AppCard(
      padding: EdgeInsets.zero,
      // Always inside a row of one height (ItemRowSection, ResponsiveGrid), so price and Add sit at the bottom.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            container: true,
            button: true,
            label: label,
            child: InkWell(
              onTap: () => openItem(context, i.id),
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: Sizes.pickImage,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          (i.imageUrl ?? '').isNotEmpty
                              ? FoodImage.fill(url: i.imageUrl, semanticLabel: i.name, radius: 0, greyed: !canAdd)
                              : ShopImage(
                                  id: i.id,
                                  name: i.name,
                                  imageUrl: null,
                                  typeIcon: i.storeTypeIcon,
                                  height: Sizes.pickImage,
                                  greyed: !canAdd,
                                ),
                          if (old != null) const Positioned(left: Space.s, top: Space.s, child: _DealBadge()),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i.name, style: AppText.itemTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                          if (showShop)
                            Text(i.shopName, style: AppText.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.s, Space.m),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // One line: a long price gets smaller rather than wrapping.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: PriceText(i.price, unit: i.unitLabel),
                      ),
                      if (old != null) OldPrice(old),
                    ],
                  ),
                ),
                const SizedBox(width: Space.xs),
                action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The old price, crossed out.
class OldPrice extends StatelessWidget {
  const OldPrice(this.value, {super.key});
  final num value;

  @override
  Widget build(BuildContext context) => Text(
    formatPrice(value),
    semanticsLabel: S.wasPrice(formatPrice(value)),
    style: AppText.tabular(AppText.caption)
        .copyWith(decoration: TextDecoration.lineThrough, color: AppColors.textMuted),
  );
}

class _DealBadge extends StatelessWidget {
  const _DealBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs - 1),
    decoration: const BoxDecoration(color: AppColors.primary, borderRadius: Radii.pillAll),
    child: Text(
      S.deal,
      style: AppText.caption.copyWith(color: AppColors.onPrimary, fontWeight: FontWeight.w700),
    ),
  );
}

/// Width of one item card: two side by side on phones, a fixed width on larger screens.
double itemCardWidth(double width) {
  if (width >= Breakpoints.medium) return Sizes.pickCardWidth - Space.xl;
  return (width - Space.l * 2 - Space.m) / 2;
}

/// A titled row of item cards that scrolls sideways, with See all. All cards have the same height.
class ItemRowSection extends StatelessWidget {
  const ItemRowSection({
    super.key,
    required this.title,
    required this.async,
    required this.onSeeAll,
    required this.onRetry,
    this.hideWhenEmpty = true,
  });
  final String title;
  final AsyncValue<List<FoundItem>> async;
  final VoidCallback onSeeAll;
  final VoidCallback onRetry;
  final bool hideWhenEmpty;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cardW = itemCardWidth(width);
    final items = async.value;
    if (items != null && items.isEmpty && hideWhenEmpty) return const SizedBox.shrink();
    final header = SectionHeader(
      title: title,
      trailing: items == null || items.isEmpty
          ? null
          : AppButton.text(
              label: S.seeAll,
              semanticLabel: S.seeAllOf(title),
              size: AppButtonSize.small,
              onPressed: onSeeAll,
            ),
    );
    Widget body;
    if (async.hasError && items == null) {
      body = ErrorState(onRetry: onRetry);
    } else if (items == null) {
      body = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: Space.m),
              SizedBox(width: cardW, child: const ItemCardSkeleton()),
            ],
          ],
        ),
      );
    } else {
      body = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (n, i) in items.indexed) ...[
                if (n > 0) const SizedBox(width: Space.m),
                SizedBox(
                  width: cardW,
                  child: ItemCard(item: i),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, body]);
  }
}

class ItemCardSkeleton extends StatelessWidget {
  const ItemCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Skeleton.box(height: Sizes.pickImage),
        Padding(padding: EdgeInsets.all(Space.m), child: SkeletonLines(lines: 3)),
      ],
    ),
  );
}
