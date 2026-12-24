import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../core/tokens.dart';
import 'form_frame.dart';

abstract final class AppSnackbar {
  static void show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = Motion.snackbar,
  }) {
    if (ToastHost.show(message, actionLabel: actionLabel, onAction: onAction, duration: duration)) return;
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        persist: false,
        action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
      ),
    );
  }
}

abstract final class AppDialog {
  /// Confirmation dialog. Returns true when confirmed.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    String? body,
    required String confirmLabel,
    String cancelLabel = S.cancel,
    bool destructive = false,
  }) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Own nodes: otherwise the dialog swallows them and screen readers
        // only hear the buttons.
        title: Semantics(container: true, header: true, child: Text(title)),
        content: body == null
            ? null
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
                child: Semantics(container: true, child: Text(body, style: AppText.body)),
              ),
        actionsPadding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: OneLine(cancelLabel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: OneLine(confirmLabel)),
        ],
      ),
    );
    return r ?? false;
  }

  /// Dialog with custom content.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget Function(BuildContext) builder,
  }) => showDialog<T>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(Space.l),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(container: true, header: true, child: Text(title, style: AppText.title)),
              const SizedBox(height: Space.l),
              Flexible(child: SingleChildScrollView(child: builder(context))),
            ],
          ),
        ),
      ),
    ),
  );

  /// A form dialog: the form's [DialogForm] keeps its buttons at the bottom,
  /// and a click outside or Esc goes through its unsaved-changes question.
  static Future<T?> form<T>(
    BuildContext context, {
    required String title,
    required Widget Function(BuildContext) builder,
  }) => showDialog<T>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(Space.l),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, Space.l),
              child: Semantics(container: true, header: true, child: Text(title, style: AppText.title)),
            ),
            Flexible(child: builder(context)),
          ],
        ),
      ),
    ),
  );
}

/// Button or menu text on one line, cut with "…" when it doesn't fit.
class OneLine extends StatelessWidget {
  const OneLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
}

/// A message that floats over the page and never pushes it down, such as
/// "No internet". Put it in a [Stack] over the page.
class FloatingNotice extends StatelessWidget {
  const FloatingNotice({super.key, required this.text, required this.icon});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Positioned(
    left: Space.l,
    right: Space.l,
    bottom: Space.l,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.noticeMaxWidth),
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: AppColors.placedBg,
            borderRadius: Radii.cardAll,
            elevation: Shadows.elevation,
            shadowColor: AppColors.shadow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
              child: Row(
                children: [
                  Icon(icon, color: AppColors.placedFg, size: Sizes.icon),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(text, style: AppText.body.copyWith(color: AppColors.placedFg)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
