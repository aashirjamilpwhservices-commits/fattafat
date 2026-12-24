import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../core/tokens.dart';

abstract final class AppSnackbar {
  static void show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = Motion.snackbar,
  }) {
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
    required String body,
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
        content: ConstrainedBox(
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
}

/// Button or menu text on one line, cut with "…" when it doesn't fit.
class OneLine extends StatelessWidget {
  const OneLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
}
