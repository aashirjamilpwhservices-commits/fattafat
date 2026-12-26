import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';

/// The screens log_call_tap knows (v2.0 section 8).
enum CallScreen { home, items, shop, order, rider, orders, tracking, error, other }

/// The screen of the page a customer is on, from its address.
CallScreen callScreenFor(String path) {
  if (path == '/' || path.startsWith('/item/')) return CallScreen.home;
  if (path.startsWith('/items')) return CallScreen.items;
  if (path.startsWith('/r/')) return CallScreen.shop;
  if (path == '/order') return CallScreen.order;
  if (path.startsWith('/rider')) return CallScreen.rider;
  if (path == '/orders') return CallScreen.orders;
  if (path.startsWith('/track/') || path.startsWith('/order/')) return CallScreen.tracking;
  return CallScreen.other;
}

CallScreen _screenOf(BuildContext context) {
  try {
    return callScreenFor(GoRouter.of(context).routerDelegate.currentConfiguration.uri.path);
  } catch (_) {
    return CallScreen.other;
  }
}

/// Calls the number from Settings and counts the tap, without waiting for it.
void callUs(BuildContext context, {CallScreen? screen}) {
  final c = ProviderScope.containerOf(context, listen: false);
  final n = c.read(contactNumberProvider);
  if (n.isEmpty) return;
  c.read(orderRepoProvider).logCallTap((screen ?? _screenOf(context)).name, 'call');
  callNumber(n);
}

/// Opens WhatsApp to the number from Settings and counts the tap.
void whatsappUs(BuildContext context, {CallScreen? screen, String? text}) {
  final c = ProviderScope.containerOf(context, listen: false);
  final n = c.read(contactNumberProvider);
  if (n.isEmpty) return;
  c.read(orderRepoProvider).logCallTap((screen ?? _screenOf(context)).name, 'whatsapp');
  whatsappNumber(n, text);
}

/// The yellow Call button floating on phone pages. It opens a small sheet with Call and WhatsApp.
class CallFab extends StatelessWidget {
  const CallFab({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: S.callOrWhatsapp,
    excludeSemantics: true,
    child: Material(
      color: AppColors.accent,
      elevation: Space.xs,
      shadowColor: AppColors.shadow,
      borderRadius: Radii.cardAll,
      child: InkWell(
        borderRadius: Radii.cardAll,
        onTap: () => _openSheet(context),
        child: const SizedBox.square(
          dimension: Sizes.callFab,
          child: Icon(AppIcons.call, color: AppColors.onAccent),
        ),
      ),
    ),
  );

  void _openSheet(BuildContext context) {
    final screen = _screenOf(context);
    final page = context;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheet) => Consumer(
        builder: (context, ref, _) {
          final phone = ref.watch(contactNumberProvider);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(S.callToOrder, style: AppText.title),
                  const SizedBox(height: Space.xs),
                  Text(displayPhone(phone), style: AppText.tabular(AppText.body)),
                  const SizedBox(height: Space.l),
                  AppButton(
                    label: S.call,
                    icon: AppIcons.call,
                    expand: true,
                    size: AppButtonSize.main,
                    onPressed: () {
                      callUs(page, screen: screen);
                      Navigator.pop(sheet);
                    },
                  ),
                  const SizedBox(height: Space.m),
                  AppButton.outlined(
                    label: S.whatsapp,
                    icon: AppIcons.whatsapp,
                    expand: true,
                    size: AppButtonSize.main,
                    onPressed: () {
                      whatsappUs(page, screen: screen);
                      Navigator.pop(sheet);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Call karke order karein" with the number and Call, on Home (as in the picture).
class CallStrip extends ConsumerWidget {
  const CallStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = ref.watch(contactNumberProvider);
    if (number.isEmpty) return const SizedBox.shrink();
    final phone = displayPhone(number);
    return Container(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.m, Space.m),
      decoration: const BoxDecoration(color: AppColors.placedBg, borderRadius: Radii.cardAll),
      child: Row(
        children: [
          const ExcludeSemantics(child: Icon(AppIcons.call, color: AppColors.placedFg)),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(S.callToOrder, style: AppText.label.copyWith(color: AppColors.placedFg)),
                Text(phone, style: AppText.tabular(AppText.bodySmall.copyWith(color: AppColors.placedFg))),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          AppButton(
            label: S.call,
            size: AppButtonSize.small,
            touch48: true,
            background: AppColors.text,
            foreground: AppColors.onPrimary,
            semanticLabel: '${S.call} $phone',
            onPressed: () => callUs(context, screen: CallScreen.home),
          ),
        ],
      ),
    );
  }
}

/// "Or order by phone" with Call, under an error that stops an order.
class OrderByPhone extends ConsumerWidget {
  const OrderByPhone({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(contactNumberProvider).isEmpty
      ? const SizedBox.shrink()
      : Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s,
          children: [
            Text(S.orderByPhone, style: AppText.bodySmall),
            AppButton.text(
              label: S.call,
              icon: AppIcons.call,
              size: AppButtonSize.small,
              onPressed: () => callUs(context, screen: CallScreen.error),
            ),
          ],
        );
}
