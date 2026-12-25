import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';

enum AppButtonKind { filled, tonal, outlined, text }

/// Section 17: small 36 (Add, steppers, buttons in rows and small cards),
/// normal 40 (the default), main 48 (the one most important button of a page).
enum AppButtonSize { small, normal, main }

/// True on phones and tablets: buttons then keep a 48 px touch area with
/// invisible space around them. Computers get the visual size only.
bool isTouchPlatform(BuildContext context) {
  final p = Theme.of(context).platform;
  return p == TargetPlatform.android || p == TargetPlatform.iOS;
}

/// One button for the whole app. While [loading] it shows a spinner,
/// keeps its width and ignores taps.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = AppButtonKind.filled,
    this.loading = false,
    this.expand = false,
    this.large = false,
    this.size,
    this.semanticLabel,
    this.padX,
    this.touch48 = false,
    this.background,
    this.foreground,
  });

  const AppButton.tonal({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.large = false,
    this.size,
    this.semanticLabel,
  }) : kind = AppButtonKind.tonal,
       padX = null,
       touch48 = false,
       background = null,
       foreground = null;

  const AppButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.large = false,
    this.size,
    this.semanticLabel,
  }) : kind = AppButtonKind.outlined,
       padX = null,
       touch48 = false,
       background = null,
       foreground = null;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.large = false,
    this.size,
    this.semanticLabel,
  }) : kind = AppButtonKind.text,
       padX = null,
       touch48 = false,
       background = null,
       foreground = null;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonKind kind;
  final bool loading;
  final bool expand;

  /// Same as size: AppButtonSize.main.
  final bool large;

  /// Defaults to normal, or main when [large] is set.
  final AppButtonSize? size;
  final String? semanticLabel;

  /// Side padding instead of the size's own, for one place that needs it.
  final double? padX;

  /// Keeps a 48 px high touch area on computers too, not only on phones.
  final bool touch48;

  /// Only for the hero, whose slides have their own colours: a filled button's fill and text,
  /// or an outlined button's line and text.
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final fg =
        foreground ??
        switch (kind) {
          AppButtonKind.filled => AppColors.onPrimary,
          AppButtonKind.tonal => AppColors.onPrimaryContainer,
          _ => AppColors.primary,
        };
    final content = Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: loading ? 0 : 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: Sizes.iconInButton), const SizedBox(width: Space.s)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1)),
            ],
          ),
        ),
        if (loading)
          SizedBox.square(
            dimension: Sizes.spinner,
            child: CircularProgressIndicator(strokeWidth: Sizes.spinnerStroke, color: fg),
          ),
      ],
    );

    final sz = size ?? (large ? AppButtonSize.main : AppButtonSize.normal);
    final (height, pad, text) = switch (sz) {
      AppButtonSize.small => (Sizes.buttonSmall, Sizes.buttonPadSmall, AppText.label),
      AppButtonSize.normal => (Sizes.buttonNormal, Sizes.buttonPadNormal, AppText.label),
      AppButtonSize.main => (Sizes.mainButton, Sizes.buttonPadMain, AppText.button),
    };
    final style = ButtonStyle(
      minimumSize: WidgetStateProperty.all(Size(expand ? double.infinity : height, height)),
      maximumSize: WidgetStateProperty.all(Size(double.infinity, height)),
      padding: WidgetStateProperty.all(EdgeInsets.symmetric(horizontal: padX ?? pad)),
      textStyle: WidgetStateProperty.all(text),
      visualDensity: VisualDensity.standard,
      tapTargetSize: touch48 || isTouchPlatform(context)
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
    );
    final tap = loading ? () {} : onPressed;

    final Widget button = switch (kind) {
      AppButtonKind.filled => FilledButton(
        onPressed: tap,
        style: background == null
            ? style
            : style.copyWith(
                backgroundColor: WidgetStateProperty.all(background),
                foregroundColor: WidgetStateProperty.all(fg),
                overlayColor: WidgetStateProperty.all(fg.withValues(alpha: 0.08)),
              ),
        child: content,
      ),
      AppButtonKind.tonal => FilledButton(
        onPressed: tap,
        style: style.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return AppColors.surfaceDim;
            if (s.contains(WidgetState.pressed) || s.contains(WidgetState.hovered)) {
              return AppColors.divider;
            }
            return AppColors.primaryContainer;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? AppColors.textMuted : AppColors.onPrimaryContainer,
          ),
        ),
        child: content,
      ),
      AppButtonKind.outlined => OutlinedButton(
        onPressed: tap,
        style: foreground == null
            ? style
            : style.copyWith(
                foregroundColor: WidgetStateProperty.all(fg),
                side: WidgetStateProperty.all(BorderSide(color: fg, width: Sizes.border)),
                overlayColor: WidgetStateProperty.all(fg.withValues(alpha: 0.08)),
              ),
        child: content,
      ),
      AppButtonKind.text => TextButton(onPressed: tap, style: style, child: content),
    };

    if (semanticLabel == null) return button;
    // Keep the tap action when replacing the spoken label.
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      onTap: onPressed == null || loading ? null : onPressed,
      excludeSemantics: true,
      child: button,
    );
  }
}

/// Icon button with a required semantic label and 48 × 48 target.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon, color: onPressed == null ? AppColors.disabled : color),
    tooltip: label,
    onPressed: onPressed,
    style: filled ? IconButton.styleFrom(backgroundColor: AppColors.primaryContainer) : null,
  );
}
