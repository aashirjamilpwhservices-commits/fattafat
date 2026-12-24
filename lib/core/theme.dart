import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Material 3 theme built from the exact token colors (no fromSeed).
ThemeData buildTheme({TargetPlatform? platform}) {
  final touch = platform == TargetPlatform.android || platform == TargetPlatform.iOS;
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    secondary: AppColors.primary,
    onSecondary: AppColors.onPrimary,
    secondaryContainer: AppColors.primaryContainer,
    onSecondaryContainer: AppColors.onPrimaryContainer,
    tertiary: AppColors.accent,
    onTertiary: AppColors.onAccent,
    tertiaryContainer: AppColors.accent,
    onTertiaryContainer: AppColors.onAccent,
    error: AppColors.primary,
    onError: AppColors.onPrimary,
    errorContainer: AppColors.primaryContainer,
    onErrorContainer: AppColors.onPrimaryContainer,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textMuted,
    surfaceDim: AppColors.surfaceDim,
    surfaceBright: AppColors.surface,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surfaceDim,
    surfaceContainerHighest: AppColors.surfaceDim,
    outline: AppColors.outline,
    outlineVariant: AppColors.divider,
    shadow: AppColors.shadow,
    scrim: AppColors.scrim,
    inverseSurface: AppColors.text,
    onInverseSurface: AppColors.surface,
    inversePrimary: AppColors.primaryContainer,
    surfaceTint: AppColors.surface,
  );

  const textTheme = TextTheme(
    displayLarge: AppText.display,
    displayMedium: AppText.display,
    displaySmall: AppText.display,
    headlineLarge: AppText.headline,
    headlineMedium: AppText.headline,
    headlineSmall: AppText.headline,
    titleLarge: AppText.title,
    titleMedium: AppText.itemTitle,
    titleSmall: AppText.label,
    bodyLarge: AppText.body,
    bodyMedium: AppText.body,
    bodySmall: AppText.bodySmall,
    labelLarge: AppText.label,
    labelMedium: AppText.caption,
    labelSmall: AppText.caption,
  );

  OutlineInputBorder border(Color c, [double w = Sizes.border]) => OutlineInputBorder(
    borderRadius: Radii.inputAll,
    borderSide: BorderSide(color: c, width: w),
  );

  final pill = WidgetStateProperty.all<OutlinedBorder>(const StadiumBorder());
  final buttonSize = WidgetStateProperty.all(const Size(Sizes.buttonNormal, Sizes.buttonNormal));
  // Keyboard focus shows a clear ring, not only a color change.
  WidgetStateProperty<BorderSide> focusRing(BorderSide normal) => WidgetStateProperty.resolveWith(
    (s) => s.contains(WidgetState.focused) ? const BorderSide(color: AppColors.text, width: Sizes.focusRing) : normal,
  );
  final buttonText = WidgetStateProperty.all(AppText.label);
  final buttonPadding = WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: Sizes.buttonPadNormal));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: textTheme,
    fontFamily: AppText.fontFamily,
    fontFamilyFallback: AppText.fallback,
    scaffoldBackgroundColor: AppColors.surface,
    canvasColor: AppColors.surface,
    dividerColor: AppColors.divider,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    platform: platform,
    // Touch screens keep a 48 px touch area around every button; computers don't need it.
    materialTapTargetSize: touch ? MaterialTapTargetSize.padded : MaterialTapTargetSize.shrinkWrap,
    // Material Symbols Rounded, one weight (400), filled only where asked.
    iconTheme: const IconThemeData(size: Sizes.icon, color: AppColors.text, weight: 400, fill: 0),
    dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: Sizes.border, space: Sizes.border),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: Shadows.elevation,
      shadowColor: AppColors.shadow,
      centerTitle: false,
      titleTextStyle: AppText.title,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.cardAll,
        side: BorderSide(color: AppColors.divider),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        minimumSize: buttonSize,
        textStyle: buttonText,
        padding: buttonPadding,
        side: focusRing(BorderSide.none),
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return AppColors.divider;
          if (s.contains(WidgetState.pressed) || s.contains(WidgetState.hovered)) {
            return AppColors.primaryPressed;
          }
          return AppColors.primary;
        }),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.textMuted : AppColors.onPrimary,
        ),
        iconSize: WidgetStateProperty.all(Sizes.iconInButton),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        minimumSize: buttonSize,
        textStyle: buttonText,
        padding: buttonPadding,
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.textMuted : AppColors.primary,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? const BorderSide(color: AppColors.text, width: Sizes.focusRing)
              : BorderSide(color: s.contains(WidgetState.disabled) ? AppColors.divider : AppColors.outline),
        ),
        iconSize: WidgetStateProperty.all(Sizes.iconInButton),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        minimumSize: buttonSize,
        textStyle: buttonText,
        padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: Space.m)),
        side: focusRing(BorderSide.none),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.textMuted : AppColors.primary,
        ),
        iconSize: WidgetStateProperty.all(Sizes.iconInButton),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: buttonSize,
        side: focusRing(BorderSide.none),
        iconSize: WidgetStateProperty.all(Sizes.icon),
        foregroundColor: WidgetStateProperty.all(AppColors.text),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
      border: border(AppColors.outline),
      enabledBorder: border(AppColors.outline),
      focusedBorder: border(AppColors.primary, Sizes.focusRing),
      errorBorder: border(AppColors.primary),
      focusedErrorBorder: border(AppColors.primary, Sizes.focusRing),
      disabledBorder: border(AppColors.divider),
      hintStyle: AppText.body.copyWith(color: AppColors.textMuted),
      helperStyle: AppText.bodySmall,
      errorStyle: AppText.bodySmall.copyWith(color: AppColors.primary),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    chipTheme: const ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: AppColors.divider)),
      labelStyle: AppText.label,
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryContainer,
      checkmarkColor: AppColors.onPrimaryContainer,
      side: BorderSide(color: AppColors.divider),
      // 36 px high: 20 px label line plus 8 px above and below.
      padding: EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.s - Space.xs),
      labelPadding: EdgeInsets.symmetric(horizontal: Space.xs),
      iconTheme: IconThemeData(size: Sizes.iconSmall),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.onPrimary : AppColors.outline,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.surfaceDim,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.outline,
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: Radii.dialogAll),
      titleTextStyle: AppText.title,
      contentTextStyle: AppText.body,
      elevation: Shadows.elevation,
      shadowColor: AppColors.shadow,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.dialog))),
      showDragHandle: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: AppText.body.copyWith(color: AppColors.surface),
      actionTextColor: AppColors.accent,
      shape: const RoundedRectangleBorder(borderRadius: Radii.inputAll),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      indicatorColor: AppColors.primaryContainer,
      elevation: Shadows.elevation,
      shadowColor: AppColors.shadow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => AppText.caption.copyWith(color: s.contains(WidgetState.selected) ? AppColors.text : AppColors.textMuted),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: Sizes.icon,
          color: s.contains(WidgetState.selected) ? AppColors.onPrimaryContainer : AppColors.textMuted,
        ),
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primaryContainer,
      selectedIconTheme: IconThemeData(color: AppColors.onPrimaryContainer, size: Sizes.icon),
      unselectedIconTheme: IconThemeData(color: AppColors.textMuted, size: Sizes.icon),
      selectedLabelTextStyle: AppText.caption,
      unselectedLabelTextStyle: AppText.caption,
    ),
    navigationDrawerTheme: NavigationDrawerThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      indicatorColor: AppColors.primaryContainer,
      labelTextStyle: WidgetStateProperty.all(AppText.label),
    ),
    tabBarTheme: const TabBarThemeData(
      labelStyle: AppText.label,
      unselectedLabelStyle: AppText.label,
      labelColor: AppColors.primary,
      unselectedLabelColor: AppColors.textMuted,
      indicatorColor: AppColors.primary,
      dividerColor: AppColors.divider,
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      textStyle: AppText.body,
      shape: RoundedRectangleBorder(borderRadius: Radii.inputAll),
      elevation: Shadows.elevation,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
    listTileTheme: const ListTileThemeData(
      titleTextStyle: AppText.itemTitle,
      subtitleTextStyle: AppText.bodySmall,
      contentPadding: EdgeInsets.symmetric(horizontal: Space.l),
      minTileHeight: Sizes.touch,
    ),
    focusColor: AppColors.primaryContainer,
    hoverColor: AppColors.surfaceDim,
  );
}
