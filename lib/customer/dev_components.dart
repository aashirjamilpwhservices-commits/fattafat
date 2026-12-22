// Temporary page to check every shared component. Removed in Phase 8.
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/logo.dart';
import '../widgets/money.dart';
import '../widgets/order_timeline.dart';
import '../widgets/qty_stepper.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';

class DevComponentsPage extends StatefulWidget {
  const DevComponentsPage({super.key});

  @override
  State<DevComponentsPage> createState() => _DevComponentsPageState();
}

class _DevComponentsPageState extends State<DevComponentsPage> {
  int _qty = 2;
  bool _loading = false;
  bool _switch = true;
  String? _area;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= Breakpoints.expanded ? 3 : (width >= Breakpoints.medium ? 2 : 1);
    return PageScaffold(
      title: S.devComponents,
      subtitle: 'Temporary page for checking shared components',
      children: [
        const SectionHeader(title: 'Logo and type'),
        const Wrap(
          spacing: Space.xl,
          runSpacing: Space.l,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [Wordmark(), LogoIcon(size: Sizes.iconLarge)],
        ),
        const SizedBox(height: Space.l),
        const Text('FF-0042', style: AppText.display),
        const Text('Headline 24', style: AppText.headline),
        const Text('Title 18', style: AppText.title),
        const Text('Item title 16', style: AppText.itemTitle),
        const Text('Body 16. The quick brown fox jumps over the lazy dog.', style: AppText.body),
        const Text('Body small 14 for descriptions and helper text.', style: AppText.bodySmall),
        const Text('Label 14', style: AppText.label),
        const Text('Caption 12', style: AppText.caption),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'Buttons'),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            AppButton(label: 'Filled', icon: AppIcons.add, onPressed: () {}),
            AppButton.tonal(label: 'Tonal', onPressed: () {}),
            AppButton.outlined(label: 'Outlined', onPressed: () {}),
            AppButton.text(label: 'Text', onPressed: () {}),
            const AppButton(label: 'Disabled', onPressed: null),
            AppButton(
              label: 'Tap to load',
              loading: _loading,
              onPressed: () async {
                setState(() => _loading = true);
                await Future<void>.delayed(const Duration(seconds: 2));
                if (mounted) setState(() => _loading = false);
              },
            ),
            AppIconButton(icon: AppIcons.call, label: S.call, onPressed: () {}),
          ],
        ),
        const SizedBox(height: Space.l),
        AppButton(label: S.placeOrder('Rs 1,240'), large: true, expand: true, onPressed: () {}),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'Fields'),
        FormWidth(
          child: Spaced(
            gap: Space.fieldToField,
            children: [
              const AppTextField(label: S.name, autofillHints: [AutofillHints.name]),
              const AppTextField(
                label: S.phone,
                hint: S.phoneHint,
                keyboardType: TextInputType.phone,
                error: S.enterPhone,
              ),
              AppDropdown<String>(
                label: S.area,
                hint: S.chooseArea,
                value: _area,
                onChanged: (v) => setState(() => _area = v),
                items: const [
                  DropdownMenuItem(value: 'a', child: Text('Sample Area 1, Rs 100')),
                  DropdownMenuItem(value: 'b', child: Text('Sample Area 2, Rs 100')),
                ],
              ),
              const AppTextField(label: S.landmark, optional: true, helper: S.landmarkHelp),
              SwitchRow(
                label: S.openToday,
                helper: S.openTodayHelp,
                value: _switch,
                onChanged: (v) => setState(() => _switch = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'Chips and badges'),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            for (final s in OrderStatus.values) StatusChip(status: s),
            const OpenChip(open: true),
            const OpenChip(open: false),
            const AppBadge(label: S.unavailable),
            const AppBadge(label: S.repeat, icon: AppIcons.repeat, accent: true),
          ],
        ),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'Cards and images'),
        ResponsiveGrid(
          columns: cols,
          gap: Space.betweenCards(width),
          children: [
            for (final n in [
              'Sample Karahi House',
              'A restaurant with a very long name that keeps going and going',
              'Sample Bakery',
            ])
              AppCard(
                padding: EdgeInsets.zero,
                onTap: () {},
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FoodImage(url: null, semanticLabel: n, radius: 0, greyed: n == 'Sample Bakery'),
                    Padding(
                      padding: const EdgeInsets.all(Space.cardPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n, style: AppText.title),
                          const SizedBox(height: Space.s),
                          Wrap(
                            spacing: Space.s,
                            runSpacing: Space.s,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OpenChip(open: n != 'Sample Bakery'),
                              IconText(icon: AppIcons.schedule, text: S.aboutMinutes(40)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.l),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Chicken Karahi (Half) with an extra long sixty character name',
                        style: AppText.itemTitle),
                    const Text('Serves 2. Cooked fresh in a wok with tomatoes and green chillies.',
                        style: AppText.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: Space.s),
                    const PriceText(900),
                    const SizedBox(height: Space.s),
                    QtyStepper(
                      quantity: _qty,
                      itemName: 'Chicken Karahi',
                      onChanged: (q) => setState(() => _qty = q),
                      onRemove: () {
                        setState(() => _qty = 1);
                        AppSnackbar.show(context, S.removed('Chicken Karahi'), actionLabel: S.undo);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.l),
              const FoodImage.square(url: null, semanticLabel: 'Chicken Karahi'),
            ],
          ),
        ),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'Bill and timeline'),
        ResponsiveGrid(
          columns: cols >= 2 ? 2 : 1,
          gap: Space.betweenCards(width),
          children: [
            const AppCard(child: BillSummary(subtotal: 1140, deliveryFee: 100, showCash: true)),
            AppCard(
              child: OrderTimeline(
                current: OrderStatus.outForDelivery,
                times: {
                  OrderStatus.placed: DateTime.now().subtract(const Duration(minutes: 30)),
                  OrderStatus.confirmed: DateTime.now().subtract(const Duration(minutes: 25)),
                  OrderStatus.outForDelivery: DateTime.now().subtract(const Duration(minutes: 5)),
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.l),
        const AppCard(child: BillSummary(subtotal: 1140, deliveryFee: null, deliveryFeeText: 'From Rs 100, depends on your area')),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'Banners'),
        const Spaced(gap: Space.s, children: [
          InfoBanner.success(text: 'Open now, order until 10:00 PM', icon: AppIcons.delivered),
          InfoBanner.warning(text: S.soundOff, icon: AppIcons.volumeOff),
          InfoBanner.error(text: S.connectionLost, icon: AppIcons.wifiOff),
        ]),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: 'States'),
        const AppCard(child: SkeletonLines()),
        const SizedBox(height: Space.l),
        const SizedBox(width: Sizes.cartPanelWidth, child: SkeletonImage()),
        EmptyState(
          icon: AppIcons.restaurant,
          message: S.comingSoon,
          actionLabel: S.whatsappUs,
          actionIcon: AppIcons.whatsapp,
          onAction: () {},
        ),
        ErrorState(onRetry: () {}),
        const SizedBox(height: Space.l),
        Wrap(spacing: Space.s, runSpacing: Space.s, children: [
          AppButton.outlined(
            label: 'Show dialog',
            onPressed: () => AppDialog.confirm(context,
                title: S.startNewCartTitle,
                body: S.startNewCartBody('Sample Karahi House'),
                confirmLabel: S.startNewCart,
                cancelLabel: S.keepCart),
          ),
          AppButton.outlined(label: 'Show snackbar', onPressed: () => AppSnackbar.show(context, S.saved)),
        ]),
      ],
    );
  }
}
