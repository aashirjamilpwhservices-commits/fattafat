import 'alerts.dart';
import '../core/admin_path.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../widgets/logo.dart';
import '../widgets/form_frame.dart';
import 'order_watch.dart';

class _Dest {
  const _Dest(this.path, this.label, this.icon);
  final String path;
  final String label;
  final IconData icon;
}

final _all = [
  _Dest(adminRoot, S.navDashboard, AppIcons.dashboard),
  _Dest('$adminRoot/orders', S.navAdminOrders, AppIcons.orders),
  _Dest('$adminRoot/shops', S.navShops, AppIcons.store),
  _Dest('$adminRoot/items', S.navItems, AppIcons.menuBook),
  _Dest('$adminRoot/rates', S.navRates, AppIcons.rates),
  _Dest('$adminRoot/delivery', S.navDelivery, AppIcons.areas),
  _Dest('$adminRoot/settings', S.navSettings, AppIcons.settings),
  _Dest('$adminRoot/customers', S.navCustomers, AppIcons.people),
  _Dest('$adminRoot/reviews', S.navReviews, AppIcons.star),
  _Dest('$adminRoot/reports', S.navReports, AppIcons.reports),
];

/// Phone bottom bar: Dashboard, Orders, Shops, Items, More.
const _phone = [0, 1, 2, 3];

class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _selected {
    for (var i = _all.length - 1; i >= 0; i--) {
      final p = _all[i].path;
      if (location == p || (p != adminRoot && location.startsWith('$p/'))) return i;
    }
    return 0;
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    if (!await Unsaved.confirmLeave(context)) return;
    // This device stops getting order alerts; other devices keep theirs.
    await ref.read(alertsProvider.notifier).signOut();
    await ref.read(adminRepoProvider).signOut();
    if (context.mounted) context.go('$adminRoot/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final sel = _selected;
    listenForAlertTaps(GoRouter.of(context));
    // Known on every admin page, so a hidden page knows to leave the sound to the notification.
    ref.watch(alertsProvider);
    final pending = ref.watch(orderWatchProvider.select((s) => s.newCount));
    Widget icon(int i) => i == 1 && pending > 0
        ? Badge(
            label: Text('$pending'),
            backgroundColor: AppColors.primary,
            textColor: AppColors.onPrimary,
            child: Icon(_all[i].icon),
          )
        : Icon(_all[i].icon);

    // The new order banner floats over the page and never pushes it down.
    final body = Stack(
      children: [
        Column(
          children: [
            const OrderWatchBars(),
            Expanded(child: child),
          ],
        ),
        const Positioned(top: 0, left: 0, right: 0, child: NewOrderBanner()),
        const AdminOfflineNotice(),
        const ToastHost(),
      ],
    );

    if (width < Breakpoints.medium) {
      final phoneSel = _phone.contains(sel) ? _phone.indexOf(sel) : _phone.length;
      return Scaffold(
        appBar: AppBar(
          titleSpacing: Space.l,
          title: const Wordmark(),
          actions: const [
            SoundButton(),
            SizedBox(width: Space.s),
          ],
          bottom: const PreferredSize(preferredSize: Size.fromHeight(Sizes.border), child: Divider()),
        ),
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: phoneSel,
          height: Sizes.touch + Space.xl,
          onDestinationSelected: (i) {
            if (i < _phone.length) {
              context.go(_all[_phone[i]].path);
            } else {
              _showMore(context, ref, sel);
            }
          },
          destinations: [
            for (final i in _phone) NavigationDestination(icon: icon(i), label: _all[i].label),
            const NavigationDestination(icon: Icon(AppIcons.more), label: S.navMore),
          ],
        ),
      );
    }

    final Widget nav;
    if (width >= Breakpoints.large) {
      // Rows of 44 px with 20 px symbols; the count of new orders sits at
      // the right of Orders.
      final theme = Theme.of(context);
      nav = SizedBox(
        width: Sizes.sideNavWidth,
        child: Theme(
          data: theme.copyWith(
            navigationDrawerTheme: theme.navigationDrawerTheme.copyWith(
              tileHeight: Sizes.sideNavRow,
              iconTheme: const WidgetStatePropertyAll(IconThemeData(size: Sizes.iconSmall)),
            ),
          ),
          child: NavigationDrawer(
            selectedIndex: sel,
            backgroundColor: AppColors.surface,
            elevation: 0,
            tilePadding: const EdgeInsets.symmetric(horizontal: Space.m),
            onDestinationSelected: (i) => context.go(_all[i].path),
            header: const Padding(
              padding: EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, Space.l),
              child: Row(children: [Wordmark(), Spacer(), SoundButton()]),
            ),
            footer: Padding(
              padding: const EdgeInsets.all(Space.m),
              child: ListTile(
                leading: const Icon(AppIcons.logout),
                title: const Text(S.signOut, style: AppText.label),
                shape: const StadiumBorder(),
                onTap: () => _signOut(context, ref),
              ),
            ),
            children: [
              for (var i = 0; i < _all.length; i++)
                NavigationDrawerDestination(
                  icon: Icon(_all[i].icon),
                  selectedIcon: Icon(_all[i].icon, fill: 1),
                  label: i == 1 && pending > 0
                      ? SizedBox(
                          width: Sizes.sideNavLabel,
                          child: Row(
                            children: [
                              Expanded(child: Text(_all[i].label)),
                              Badge(
                                label: Text('$pending'),
                                backgroundColor: AppColors.primary,
                                textColor: AppColors.onPrimary,
                              ),
                            ],
                          ),
                        )
                      : Text(_all[i].label),
                ),
            ],
          ),
        ),
      );
    } else {
      final labels = width >= Breakpoints.expanded;
      nav = NavigationRail(
        selectedIndex: sel,
        labelType: labels ? NavigationRailLabelType.all : NavigationRailLabelType.none,
        minWidth: Sizes.railWidth,
        leading: const Padding(
          padding: EdgeInsets.symmetric(vertical: Space.l),
          child: Column(
            children: [
              LogoIcon(),
              SizedBox(height: Space.s),
              SoundButton(),
            ],
          ),
        ),
        trailing: Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: Space.l),
              child: IconButton(
                icon: const Icon(AppIcons.logout),
                tooltip: S.signOut,
                onPressed: () => _signOut(context, ref),
              ),
            ),
          ),
        ),
        onDestinationSelected: (i) => context.go(_all[i].path),
        destinations: [
          for (var i = 0; i < _all.length; i++) NavigationRailDestination(icon: icon(i), label: Text(_all[i].label)),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            nav,
            const VerticalDivider(width: Sizes.border, thickness: Sizes.border),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  void _showMore(BuildContext context, WidgetRef ref, int sel) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.only(bottom: Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final i in [4, 5, 6, 7, 8])
              ListTile(
                leading: Icon(_all[i].icon),
                title: Text(_all[i].label),
                selected: sel == i,
                selectedColor: AppColors.onPrimaryContainer,
                selectedTileColor: AppColors.primaryContainer,
                onTap: () {
                  Navigator.of(sheet).pop();
                  context.go(_all[i].path);
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(AppIcons.logout),
              title: const Text(S.signOut),
              onTap: () {
                Navigator.of(sheet).pop();
                _signOut(context, ref);
              },
            ),
          ],
        ),
      ),
    );
  }
}
