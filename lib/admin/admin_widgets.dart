import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/food_image.dart';
import '../widgets/form_frame.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'image_tools.dart';
import 'photo_crop.dart';

import 'package:flutter/foundation.dart' show listEquals;

import '../widgets/status_chip.dart';

/// Admin page body: same rhythm as the customer side, max 1400 wide.
class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.children = const [],
    this.slivers,
    this.onRefresh,
    this.bottomBar,
  });

  /// A form's [FormBar]: fixed at the bottom, never scrolled away.
  final Widget? bottomBar;

  /// Null when the page draws its own heading, as the dashboard does.
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final List<Widget>? slivers;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final page = PageScaffold(
      title: title,
      subtitle: subtitle,
      actions: actions,
      maxWidth: Sizes.adminMaxWidth,
      slivers: slivers,
      onRefresh: onRefresh,
      bottomBar: bottomBar,
      children: children,
    );
    return bottomBar == null ? page : ToastInset(height: Sizes.formBarHeight, child: page);
  }
}

/// Skeleton list for admin pages.
class AdminListSkeleton extends StatelessWidget {
  const AdminListSkeleton({super.key, this.rows = 4});
  final int rows;

  @override
  Widget build(BuildContext context) => Spaced(
    gap: Space.m,
    children: [
      for (var i = 0; i < rows; i++)
        const AppCard(
          child: Row(
            children: [
              Skeleton.box(width: Sizes.touch, height: Sizes.touch),
              SizedBox(width: Space.l),
              Expanded(child: SkeletonLines(lines: 2)),
            ],
          ),
        ),
    ],
  );
}

/// Time field that opens the time picker. Value is `HH:mm`.
class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    Future<void> pick() async {
      final p = parseTime(value);
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: p.h, minute: p.m),
      );
      if (t != null) {
        onChanged('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: label),
        const SizedBox(height: Space.s),
        Semantics(
          container: true,
          button: true,
          label: '$label, ${formatTimeOfDay(value)}',
          child: InkWell(
            borderRadius: Radii.inputAll,
            onTap: pick,
            child: ExcludeSemantics(
              child: InputDecorator(
                decoration: const InputDecoration(suffixIcon: Icon(AppIcons.schedule)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(formatTimeOfDay(value), style: AppText.tabular(AppText.body), maxLines: 1),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Numbers only.
final digitsOnly = [FilteringTextInputFormatter.digitsOnly];
final decimalOnly = [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))];

/// Photo picker with preview, upload progress and remove.
/// Calls [onChanged] with the new public URL (or null when removed).
/// The old file is deleted by the caller after the record is saved.
class PhotoField extends ConsumerStatefulWidget {
  const PhotoField({super.key, required this.url, required this.onChanged, required this.label});
  final String? url;
  final ValueChanged<String?> onChanged;
  final String label;

  @override
  ConsumerState<PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends ConsumerState<PhotoField> {
  double? _progress;

  Future<void> _pick() async {
    final file = await pickImageFile();
    if (file == null || !mounted) return;
    // The whole photo fitted in a square, with move and zoom (section 18).
    PhotoFrame frame;
    int fill;
    try {
      final img = await readImage(file);
      if (!mounted) return;
      final r = await chooseSquare(context, img.bytes, img.width, img.height, img.fill);
      if (r == null || !mounted) return;
      frame = r;
      fill = img.fill;
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.photoFailed);
      return;
    }
    setState(() => _progress = 0);
    try {
      final prepared = await prepareImage(file, frame: frame, fill: fill);
      final url = await ref
          .read(adminRepoProvider)
          .uploadImage(
            prepared.bytes,
            prepared.contentType,
            prepared.ext,
            onProgress: (p) => mounted ? setState(() => _progress = p) : null,
          );
      widget.onChanged(url);
    } on StateError catch (e) {
      if (mounted) AppSnackbar.show(context, e.message == 'too big' ? S.photoTooBig : S.photoFailed);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.photoFailed);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: S.photo, optional: true),
        const SizedBox(height: Space.xs),
        const Text(S.photoHelp, style: AppText.bodySmall),
        const SizedBox(height: Space.s),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            FoodImage.square(url: widget.url, semanticLabel: widget.label),
            const SizedBox(width: Space.l),
            Expanded(
              child: busy
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(S.uploading(((_progress ?? 0) * 100).round()), style: AppText.bodySmall),
                        const SizedBox(height: Space.s),
                        LinearProgressIndicator(value: _progress == 0 ? null : _progress),
                      ],
                    )
                  : Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [
                        AppButton.outlined(
                          label: widget.url == null ? S.choosePhoto : S.changePhoto,
                          icon: AppIcons.upload,
                          onPressed: _pick,
                        ),
                        if (widget.url != null)
                          AppButton.text(label: S.removePhoto, onPressed: () => widget.onChanged(null)),
                        if (widget.url != null) NotSquareHint(url: widget.url!),
                      ],
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Wraps an admin write: shows a snackbar on success or a short error.
/// Spec section 4: if another admin changed this record while it was open
/// here, say so before saving over it. [before] and [now] are the fields this
/// form edits, as they were when it opened and as they are now.
Future<bool> okToSaveOver(BuildContext context, List<Object?> before, List<Object?>? now) async {
  if (now == null || listEquals(before, now)) return true;
  return AppDialog.confirm(
    context,
    title: S.changedElsewhereTitle,
    body: S.changedElsewhereBody,
    confirmLabel: S.saveMine,
  );
}

Future<bool> runSave(
  BuildContext context,
  Future<void> Function() action, {
  String done = S.saved,
  VoidCallback? undo,
}) async {
  try {
    await action();
    if (context.mounted) {
      AppSnackbar.show(
        context,
        done,
        actionLabel: undo == null ? null : S.undo,
        onAction: undo,
        duration: undo == null ? Motion.snackbar : Motion.undoWindow,
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
    return false;
  }
}

/// A list row with buttons on the right. On narrow rows the buttons move to
/// a second line so the name keeps its width.
class AdminListRow extends StatelessWidget {
  const AdminListRow({super.key, this.leading, required this.content, required this.controls});
  final Widget? leading;
  final Widget content;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final narrow = box.maxWidth < Breakpoints.compactRow;
      final main = Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: Space.m)],
          Expanded(child: content),
          if (!narrow) ...controls,
        ],
      );
      if (!narrow) return main;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          main,
          Row(mainAxisAlignment: MainAxisAlignment.end, children: controls),
        ],
      );
    },
  );
}

/// Order row up/down buttons.
class ReorderButtons extends StatelessWidget {
  const ReorderButtons({super.key, required this.onUp, required this.onDown});
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppIconButton(icon: AppIcons.arrowUp, label: S.moveUp, onPressed: onUp),
      AppIconButton(icon: AppIcons.arrowDown, label: S.moveDown, onPressed: onDown),
    ],
  );
}

/// A photo thumbnail in admin lists. Without a photo it shows an "Add photo"
/// symbol, because real photos improve the customer page more than anything.
class AdminThumb extends StatelessWidget {
  const AdminThumb({super.key, required this.url, required this.label, required this.size});
  final String? url;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    if ((url ?? '').isNotEmpty) return FoodImage.square(url: url, semanticLabel: label, size: size);
    return Tooltip(
      message: S.addPhotoHint,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: AppColors.primaryContainer, borderRadius: Radii.inputAll),
        child: const Icon(AppIcons.addPhoto, color: AppColors.primary, size: Sizes.iconSmall),
      ),
    );
  }
}

/// "Add photo" label next to a shop or item without one.
class AddPhotoBadge extends StatelessWidget {
  const AddPhotoBadge({super.key});

  @override
  Widget build(BuildContext context) => const AppBadge(label: S.addPhotoHint, icon: AppIcons.addPhoto);
}

/// "Upload again for a better fit" under a photo uploaded before v1.3 that
/// isn't square. Shown whole on the customer side, never cut.
class NotSquareHint extends StatefulWidget {
  const NotSquareHint({super.key, required this.url});
  final String url;

  @override
  State<NotSquareHint> createState() => _NotSquareHintState();
}

class _NotSquareHintState extends State<NotSquareHint> {
  bool _notSquare = false;
  ImageStream? _stream;
  late final _listener = ImageStreamListener((info, _) {
    final w = info.image.width, h = info.image.height;
    if (mounted && (w - h).abs() > 2) setState(() => _notSquare = true);
  }, onError: (_, _) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(NotSquareHint old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _notSquare = false;
      _resolve();
    }
  }

  void _resolve() {
    _stream?.removeListener(_listener);
    _stream = NetworkImage(widget.url).resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _notSquare ? const IconText(icon: AppIcons.info, text: S.photoReupload) : const SizedBox.shrink();
}
