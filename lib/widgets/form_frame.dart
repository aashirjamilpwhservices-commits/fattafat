// Admin forms: the buttons sit in a bar that never scrolls away, an error
// takes the admin to the first wrong field, and typed text is never lost
// without a question.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../core/tokens.dart';
import 'feedback.dart';

/// Forms on a whole page (not in a dialog) that have unsaved changes.
/// Leaving the page asks first.
abstract final class Unsaved {
  static final _owners = <Object>{};

  static void mark(Object owner, bool dirty) => dirty ? _owners.add(owner) : _owners.remove(owner);
  static bool get any => _owners.isNotEmpty;

  /// True when there is nothing to lose or the admin chose Leave.
  static Future<bool> confirmLeave(BuildContext context) async {
    if (!any) return true;
    final leave = await askLeave(context);
    if (leave) _owners.clear();
    return leave;
  }
}

/// "Leave without saving?" with Keep editing and Leave.
Future<bool> askLeave(BuildContext context) =>
    AppDialog.confirm(context, title: S.leaveWithoutSaving, confirmLabel: S.leave, cancelLabel: S.keepEditing);

/// Brings a field into view and puts the cursor in it.
void focusField(FocusNode node) {
  node.requestFocus();
  // The pressed button takes the browser's focus just after the tap, so
  // focus the field once more when the tap has settled.
  Timer(Motion.fast, () {
    if (!(node.context?.mounted ?? false)) return;
    if (!node.hasFocus) return node.requestFocus();
    // Still focused for the app but not for the browser: focus it afresh.
    node.unfocus();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (node.context?.mounted ?? false) node.requestFocus();
      })
      ..scheduleFrame();
  });
  final ctx = node.context;
  if (ctx != null && ctx.mounted) {
    Scrollable.ensureVisible(ctx, alignment: 0.2, duration: Motion.fast);
  }
}

/// The row of buttons under a form: [leading] (such as Delete) at the left,
/// the other buttons at the right with the main one last, and [error]
/// ("Check the marked fields") beside them.
class FormBar extends StatelessWidget {
  const FormBar({super.key, required this.buttons, this.leading, this.error});
  final List<Widget> buttons;
  final Widget? leading;
  final String? error;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final message = error == null
          ? null
          // Its own node, so screen readers find and announce it.
          : Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                error!,
                textAlign: TextAlign.end,
                style: AppText.bodySmall.copyWith(color: AppColors.primary),
              ),
            );
      // Narrow: the message above the buttons, the buttons may take two
      // lines, and Delete goes last.
      if (c.maxWidth < Sizes.formBarStack) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (message != null) ...[message, const SizedBox(height: Space.s)],
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.s,
              runSpacing: Space.s,
              children: buttons,
            ),
            if (leading != null) ...[
              const SizedBox(height: Space.s),
              Align(alignment: Alignment.centerLeft, child: leading),
            ],
          ],
        );
      }
      // Wide: one line, Delete at the left, the message just before the buttons.
      return Row(
        children: [
          if (leading != null) Flexible(child: leading!),
          const SizedBox(width: Space.l),
          Expanded(child: message ?? const SizedBox.shrink()),
          const SizedBox(width: Space.m),
          for (var i = 0; i < buttons.length; i++) ...[if (i > 0) const SizedBox(width: Space.s), buttons[i]],
        ],
      );
    },
  );
}

/// The inside of a form dialog (see [AppDialog.form]): the fields scroll,
/// the [bar] stays at the bottom. With [dirty], a click outside, Esc or
/// Back asks "Leave without saving?" first. Buttons that close the dialog
/// on purpose call Navigator.pop; Cancel calls Navigator.maybePop.
class DialogForm extends StatelessWidget {
  const DialogForm({super.key, required this.body, required this.bar, this.dirty = false, this.controller});
  final Widget body;
  final Widget bar;
  final bool dirty;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (await askLeave(context) && context.mounted) Navigator.of(context).pop();
    },
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.l),
            child: body,
          ),
        ),
        const Divider(),
        Padding(padding: const EdgeInsets.fromLTRB(Space.xl, Space.m, Space.xl, Space.l), child: bar),
      ],
    ),
  );
}

/// The dark "Saved" message: as wide as its text, at the bottom centre of
/// the content, under dialogs and never over the side menu. Put one in a
/// [Stack] over the content; [AppSnackbar.show] uses it while it is there.
class ToastHost extends StatefulWidget {
  const ToastHost({super.key});

  static final _hosts = <_ToastHostState>[];

  /// Room kept free at the bottom, such as a page's bar of buttons.
  static final bottomInset = ValueNotifier<double>(0);

  /// False when no host is on screen (the caller then uses a snack bar).
  static bool show(String text, {String? actionLabel, VoidCallback? onAction, Duration duration = Motion.snackbar}) {
    if (_hosts.isEmpty) return false;
    _hosts.last._show(text, actionLabel, onAction, duration);
    return true;
  }

  @override
  State<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<ToastHost> {
  ({String text, String? action, VoidCallback? onAction})? _toast;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    ToastHost._hosts.add(this);
  }

  @override
  void dispose() {
    ToastHost._hosts.remove(this);
    _timer?.cancel();
    super.dispose();
  }

  void _show(String text, String? action, VoidCallback? onAction, Duration duration) {
    _timer?.cancel();
    setState(() => _toast = (text: text, action: action, onAction: onAction));
    _timer = Timer(duration, () {
      if (mounted) setState(() => _toast = null);
    });
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: ToastHost.bottomInset,
    builder: (context, inset, _) => Positioned(
      left: Space.l,
      right: Space.l,
      bottom: Space.l + inset,
      child: Center(
        child: AnimatedSwitcher(
          duration: Motion.fast,
          child: _toast == null
              ? const SizedBox.shrink()
              : Semantics(
                  key: ValueKey(_toast),
                  liveRegion: true,
                  container: true,
                  child: Material(
                    color: AppColors.text,
                    shape: const RoundedRectangleBorder(borderRadius: Radii.inputAll),
                    elevation: Shadows.elevation,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        Space.l,
                        Space.s,
                        _toast!.action == null ? Space.l : Space.xs,
                        Space.s,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: Space.xs),
                              child: Text(_toast!.text, style: AppText.body.copyWith(color: AppColors.onPrimary)),
                            ),
                          ),
                          if (_toast!.action != null) ...[
                            const SizedBox(width: Space.s),
                            TextButton(
                              style: TextButton.styleFrom(foregroundColor: AppColors.chartSoft),
                              onPressed: () {
                                final f = _toast!.onAction;
                                setState(() => _toast = null);
                                f?.call();
                              },
                              child: Text(_toast!.action!),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    ),
  );
}

/// Keeps the "Saved" message clear of a page's bar of buttons while shown.
class ToastInset extends StatefulWidget {
  const ToastInset({super.key, required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  State<ToastInset> createState() => _ToastInsetState();
}

class _ToastInsetState extends State<ToastInset> {
  @override
  void initState() {
    super.initState();
    ToastHost.bottomInset.value = widget.height;
  }

  @override
  void dispose() {
    ToastHost.bottomInset.value = 0;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// State of a page's [FormBar] (busy, "Check the marked fields"), shared
/// between the form and the page that shows the bar.
class FormBarController extends ChangeNotifier {
  bool _busy = false;
  String? _error;

  bool get busy => _busy;
  String? get error => _error;

  set busy(bool v) {
    if (v == _busy) return;
    _busy = v;
    notifyListeners();
  }

  set error(String? v) {
    if (v == _error) return;
    _error = v;
    notifyListeners();
  }
}
