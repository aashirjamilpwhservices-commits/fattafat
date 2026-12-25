import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_path.dart';
import '../core/browser_push.dart';
import '../core/icons.dart';
import '../core/push_config.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/push_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

/// What the Order alerts card shows on this device.
enum AlertsView { notSetUp, unsupported, homeScreen, blocked, off, on }

class AlertsState {
  const AlertsState(this.view, {this.endpoint});
  final AlertsView view;

  /// This browser's subscription, when it has one.
  final String? endpoint;
}

/// Order alerts on this device (v1.5 section 6). Each device is turned on
/// separately; every device with alerts on gets its own notification.
class AlertsController extends AsyncNotifier<AlertsState> {
  PushRepo get _repo => ref.read(pushRepoProvider);

  @override
  Future<AlertsState> build() async {
    if (!alertsSetUp) return const AlertsState(AlertsView.notSetUp);
    switch (BrowserPush.support()) {
      case PushSupport.needsHomeScreen:
        return const AlertsState(AlertsView.homeScreen);
      case PushSupport.unsupported:
        return const AlertsState(AlertsView.unsupported);
      case PushSupport.ok:
        break;
    }
    if (BrowserPush.permission() == 'denied') return const AlertsState(AlertsView.blocked);
    final endpoint = await BrowserPush.currentEndpoint();
    final devices = await ref.watch(pushDevicesProvider.future);
    final on = endpoint != null && devices.any((d) => d.endpoint == endpoint);
    return AlertsState(on ? AlertsView.on : AlertsView.off, endpoint: endpoint);
  }

  /// True while this device gets the notification instead of the app's tone.
  bool get onHere => state.value?.view == AlertsView.on;

  /// Only this tap asks the browser for permission, never by itself.
  Future<void> turnOn(BuildContext context) async {
    try {
      final keys = await BrowserPush.turnOn(vapidPublicKey);
      if (keys == null) {
        ref.invalidateSelf();
        return;
      }
      await _repo.save(
        endpoint: keys.endpoint,
        p256dh: keys.p256dh,
        auth: keys.auth,
        label: BrowserPush.deviceLabel(),
        adminUrl: '${BrowserPush.origin}$adminRoot',
      );
      ref.invalidate(pushDevicesProvider);
      if (context.mounted) AppSnackbar.show(context, S.alertsTurnedOn);
    } catch (_) {
      if (context.mounted) AppSnackbar.show(context, S.alertsFailed);
    }
    ref.invalidateSelf();
  }

  Future<void> turnOff(BuildContext context) async {
    final ok = await _removeThisDevice();
    ref.invalidate(pushDevicesProvider);
    if (context.mounted) AppSnackbar.show(context, ok ? S.alertsTurnedOff : S.somethingWrong);
  }

  Future<void> remove(BuildContext context, PushDevice d) async {
    try {
      await _repo.remove(d.id);
      if (d.endpoint == state.value?.endpoint) await BrowserPush.turnOff();
      if (context.mounted) AppSnackbar.show(context, S.alertsDeviceRemoved);
    } catch (_) {
      if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
    }
    ref.invalidate(pushDevicesProvider);
  }

  Future<void> test(BuildContext context, PushDevice d) async {
    try {
      await _repo.test(d.id);
      if (context.mounted) AppSnackbar.show(context, S.alertsTestSent);
    } catch (_) {
      if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
    }
  }

  /// Sign out removes this device, so no alerts reach someone signed out.
  /// Other devices keep theirs.
  Future<void> signOut() => _removeThisDevice();

  Future<bool> _removeThisDevice() async {
    try {
      final endpoint = state.value?.endpoint ?? await BrowserPush.currentEndpoint();
      if (endpoint != null) await _repo.removeEndpoint(endpoint);
      await BrowserPush.turnOff();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final alertsProvider = AsyncNotifierProvider<AlertsController, AlertsState>(AlertsController.new);

/// Settings: "Order alerts on this device", the list of devices, and the line
/// about the sound under it.
class AlertsCard extends ConsumerStatefulWidget {
  const AlertsCard({super.key});

  @override
  ConsumerState<AlertsCard> createState() => _AlertsCardState();
}

class _AlertsCardState extends ConsumerState<AlertsCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(alertsProvider);
    final c = ref.read(alertsProvider.notifier);
    final view = async.value?.view;
    final devices = ref.watch(pushDevicesProvider).value ?? const <PushDevice>[];
    final mine = async.value?.endpoint;
    final me = devices.where((d) => d.endpoint == mine).firstOrNull;

    final body = <Widget>[
      switch (view) {
        null => const SizedBox(height: Sizes.touch),
        AlertsView.notSetUp => const Text(S.alertsNotSetUp, style: AppText.body),
        AlertsView.unsupported => const Text(S.alertsUnsupported, style: AppText.body),
        AlertsView.homeScreen => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(S.alertsIos, style: AppText.body),
            const SizedBox(height: Space.s),
            for (final (i, step) in S.alertsIosSteps.indexed)
              Padding(
                padding: const EdgeInsets.only(top: Space.xs),
                child: Text('${i + 1}. $step', style: AppText.body),
              ),
          ],
        ),
        AlertsView.blocked => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(S.alertsBlocked, style: AppText.body),
            const SizedBox(height: Space.m),
            AppButton.tonal(label: S.tryAgain, onPressed: () => ref.invalidate(alertsProvider)),
          ],
        ),
        AlertsView.off => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(S.alertsHelp, style: AppText.body),
            const SizedBox(height: Space.m),
            AppButton(
              label: S.alertsTurnOn,
              icon: AppIcons.notifications,
              loading: _busy,
              onPressed: () => _run(() => c.turnOn(context)),
            ),
            if (BrowserPush.isWindows) ...[
              const SizedBox(height: Space.s),
              const Text(S.alertsWindows, style: AppText.caption),
            ],
          ],
        ),
        AlertsView.on => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconText(icon: AppIcons.check, text: S.alertsOn, color: AppColors.deliveredFg, style: AppText.label),
            const SizedBox(height: Space.m),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                AppButton.tonal(
                  label: S.alertsSendTest,
                  onPressed: me == null ? null : () => _run(() => c.test(context, me)),
                ),
                AppButton.text(label: S.alertsTurnOff, onPressed: () => _run(() => c.turnOff(context))),
              ],
            ),
            if (BrowserPush.isWindows) ...[
              const SizedBox(height: Space.s),
              const Text(S.alertsWindows, style: AppText.caption),
            ],
          ],
        ),
      },
      if (devices.isNotEmpty && view != AlertsView.notSetUp) ...[
        const SizedBox(height: Space.l),
        const Divider(),
        const SizedBox(height: Space.m),
        Semantics(header: true, child: const Text(S.alertsDevices, style: AppText.label)),
        const SizedBox(height: Space.xs),
        for (final d in devices)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.touch),
            child: Row(
              children: [
                const Icon(AppIcons.notifications, size: Sizes.iconSmall, color: AppColors.textMuted),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(d.endpoint == mine ? '${d.label} (${S.alertsThisDevice})' : d.label, style: AppText.body),
                ),
                AppIconButton(
                  icon: AppIcons.delete,
                  label: S.alertsRemove(d.label),
                  onPressed: () => _run(() => c.remove(context, d)),
                ),
              ],
            ),
          ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(AppIcons.notifications, color: AppColors.primary),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Semantics(header: true, child: const Text(S.alertsTitle, style: AppText.title)),
                  ),
                ],
              ),
              const SizedBox(height: Space.m),
              ...body,
            ],
          ),
        ),
        const SizedBox(height: Space.s),
        const Text(S.alertsSound, style: AppText.caption),
      ],
    );
  }
}

bool _listening = false;

/// Opens the order when a notification is tapped while this admin tab is open.
void listenForAlertTaps(GoRouter router) {
  if (_listening) return;
  _listening = true;
  BrowserPush.onOpenRequest((url) {
    final u = Uri.tryParse(url);
    if (u == null || !isAdminPath(u.path)) return;
    router.go(u.path + (u.hasQuery ? '?${u.query}' : ''));
  });
}
