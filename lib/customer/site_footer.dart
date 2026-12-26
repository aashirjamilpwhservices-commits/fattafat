import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/logo.dart';
import 'location_bar.dart';
import 'call_us.dart';

/// Dark footer on every customer page except checkout (section 16): five
/// columns from 1000 px, two per row below that, with the first and last in
/// full width on phones. No map: the location picker opens only when asked.
class SiteFooter extends ConsumerWidget {
  const SiteFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final phone = ref.watch(contactNumberProvider);
    final hours = S.dailyHours(formatTimeOfDay(s.opensAt), formatTimeOfDay(s.closesAt));
    final shops = ref.watch(restaurantsProvider).value ?? const <RestaurantSummary>[];
    final typeOrder = ref.watch(storeTypesProvider).value ?? const <StoreType>[];
    // Up to 5 types that have a visible shop, in the admin's order.
    final withShops = {for (final r in shops) r.storeTypeId};
    final types = typeOrder.where((t) => withShops.contains(t.id)).take(5).toList();

    return LayoutBuilder(
      builder: (context, c) {
        final insets = pageInsets(c.maxWidth, Sizes.customerMaxWidth, top: Space.xxl, bottom: Space.l);
        final wide = c.maxWidth >= Sizes.footerFiveColumns;
        final phoneWidth = c.maxWidth < Breakpoints.medium;

        final about = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Wordmark(onDark: true),
            const SizedBox(height: Space.m),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Sizes.footerColumn * 1.6),
              child: Text(S.footerAbout, style: AppText.bodySmall.copyWith(color: AppColors.footerLink)),
            ),
            const SizedBox(height: Space.m),
            for (final (icon, text) in const [
              (AppIcons.call, S.footerPoint1),
              (AppIcons.rider, S.footerPoint2),
              (AppIcons.cash, S.footerPoint3),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s),
                child: Row(
                  children: [
                    Icon(icon, size: Sizes.iconSmall - 2, color: AppColors.accent),
                    const SizedBox(width: Space.s),
                    Flexible(
                      child: Text(text, style: AppText.bodySmall.copyWith(color: AppColors.footerLink)),
                    ),
                  ],
                ),
              ),
          ],
        );
        final shopsCol = _Column(
          title: S.footerShops,
          links: [
            _Link(S.allShops, () => context.go('/?s=shops')),
            for (final t in types) _Link(t.name, () => context.go('/?s=shops&type=${t.id}')),
            // Rider bulao, each only while the admin has it on (v2.0).
            if (s.rates.parcelOn) _Link(S.sendParcel, () => context.go('/rider?for=parcel')),
            if (s.rates.errandOn) _Link(S.buyForMe, () => context.go('/rider?for=errand')),
          ],
        );
        final order = _Column(
          title: S.footerYourOrder,
          links: [
            _Link(S.navOrders, () => context.go('/orders')),
            _Link(S.findOrderTitle, () => context.go('/orders')),
            _Link(S.navCart, () => context.go('/order')),
          ],
        );
        final contact = _Column(
          title: S.footerContact,
          links: [
            if (phone.isNotEmpty) ...[
              _Link(
                displayPhone(phone),
                () => callUs(context),
                icon: AppIcons.call,
                semantic: '${S.call} ${displayPhone(phone)}',
              ),
              _Link(S.whatsappUs, () => whatsappUs(context), icon: AppIcons.whatsapp),
            ],
            // With the store switched off nobody knows when it opens, so no hours.
            if (s.ordering != Ordering.closedByHand) _Link(hours, null, icon: AppIcons.schedule),
          ],
        );
        final where = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Column(
              title: S.footerWhere,
              links: [_Link(S.deliverArea(formatKm(s.radiusKm)), null, icon: AppIcons.locationOn)],
            ),
            const SizedBox(height: Space.s),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.onFooter,
                side: const BorderSide(color: AppColors.footerLink),
                minimumSize: const Size(0, Sizes.buttonSmall),
                padding: const EdgeInsets.symmetric(horizontal: Sizes.buttonPadSmall),
                textStyle: AppText.bodySmall,
              ),
              onPressed: () => openLocationPicker(context, ref),
              icon: const Icon(AppIcons.location, size: Sizes.iconSmall - 2),
              label: const Text(S.checkMyLocation),
            ),
          ],
        );

        Widget pair(Widget a, Widget? b) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: Space.l),
            Expanded(child: b ?? const SizedBox()),
          ],
        );
        final Widget columns;
        if (wide) {
          columns = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: about),
              const SizedBox(width: Space.xl),
              Expanded(flex: 3, child: shopsCol),
              Expanded(flex: 3, child: order),
              Expanded(flex: 4, child: contact),
              Expanded(flex: 4, child: where),
            ],
          );
        } else if (phoneWidth) {
          columns = Spaced(gap: Space.xl, children: [about, pair(shopsCol, order), pair(contact, null), where]);
        } else {
          columns = Spaced(gap: Space.xl, children: [pair(about, shopsCol), pair(order, contact), pair(where, null)]);
        }

        final small = AppText.caption.copyWith(color: AppColors.footerLink);
        return Semantics(
          container: true,
          explicitChildNodes: true,
          child: ColoredBox(
            color: AppColors.footer,
            child: Padding(
              padding: insets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  columns,
                  const SizedBox(height: Space.xl),
                  const Divider(color: AppColors.footerDivider),
                  const SizedBox(height: Space.s),
                  // One centred line; on phones it may wrap to two, still centred.
                  Wrap(
                    alignment: WrapAlignment.center,
                    runAlignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(S.copyright(DateTime.now().year), style: small),
                      Text(' · ', style: small),
                      _InlineLink(label: S.privacyLink, onTap: () => context.go('/privacy')),
                      Text(' · ${S.builtByPrefix}', style: small),
                      _InlineLink(label: S.builtBy, onTap: () => openUrl(S.builtByUrl)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Link {
  const _Link(this.label, this.onTap, {this.icon, this.semantic});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? semantic;
}

class _Column extends StatelessWidget {
  const _Column({required this.title, required this.links});
  final String title;
  final List<_Link> links;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        container: true,
        child: Text(title, style: AppText.label.copyWith(color: AppColors.onFooter)),
      ),
      const SizedBox(height: Space.xs),
      for (final l in links) _FooterLink(link: l),
    ],
  );
}

/// A footer link: 48 px tall for touch, underline and white on hover / focus.
class _FooterLink extends StatefulWidget {
  const _FooterLink({required this.link});
  final _Link link;

  @override
  State<_FooterLink> createState() => _FooterLinkState();
}

class _FooterLinkState extends State<_FooterLink> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final l = widget.link;
    final color = _hot ? AppColors.onFooter : AppColors.footerLink;
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: isTouchPlatform(context) ? Sizes.touch : Sizes.footerLink),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (l.icon != null) ...[
            Icon(l.icon, size: Sizes.iconSmall - 2, color: AppColors.footerLink),
            const SizedBox(width: Space.s),
          ],
          Flexible(
            child: Text(
              l.label,
              style: AppText.bodySmall.copyWith(
                color: color,
                decoration: _hot && l.onTap != null ? TextDecoration.underline : null,
                decorationColor: color,
              ),
            ),
          ),
        ],
      ),
    );
    if (l.onTap == null) return content;
    return Semantics(
      container: true,
      link: true,
      label: l.semantic,
      // Replacing the spoken label hides the InkWell's own tap, so keep it here.
      onTap: l.semantic != null ? l.onTap : null,
      focusable: l.semantic != null ? true : null,
      excludeSemantics: l.semantic != null,
      child: InkWell(
        onTap: l.onTap,
        onHover: (h) => setState(() => _hot = h),
        onFocusChange: (h) => setState(() => _hot = h),
        borderRadius: Radii.inputAll,
        child: content,
      ),
    );
  }
}

class _InlineLink extends StatelessWidget {
  const _InlineLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    link: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: Radii.inputAll,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: isTouchPlatform(context) ? Sizes.touch : Sizes.footerLink),
        child: Align(
          widthFactor: 1,
          child: Text(
            label,
            style: AppText.caption.copyWith(
              color: AppColors.onFooter,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.onFooter,
            ),
          ),
        ),
      ),
    ),
  );
}
