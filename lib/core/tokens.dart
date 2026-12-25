// Every design value lives here. Screens use these tokens, never raw numbers
// or hex codes. See FATTAFAT_BUILD.md section 3.

import 'package:material_ui/material_ui.dart';

/// Brand and neutral colors.
abstract final class AppColors {
  static const primary = Color(0xFFC62F1B);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryPressed = Color(0xFFA3200F);
  static const primaryContainer = Color(0xFFFDE7E3);
  static const onPrimaryContainer = Color(0xFF7A1A0D);
  static const accent = Color(0xFFFFB81C);
  static const onAccent = Color(0xFF2A1F00);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceDim = Color(0xFFF6F3F2);
  static const text = Color(0xFF1F1B1A);
  static const textMuted = Color(0xFF5E5653);
  static const outline = Color(0xFF857B78);
  static const divider = Color(0xFFE7E1DF);

  /// An arrow or button that can't be used right now.
  static const disabled = Color(0xFFBDB4B1);

  /// The light band of the loading shimmer. The only gradient in the app.
  static const shimmerLight = Color(0xFFFFFFFF);

  /// Used only for the soft shadow on sticky bars, menus, sheets and dialogs.
  static const shadow = Color(0x1F1F1B1A);

  /// Modal barrier behind dialogs and sheets.
  static const scrim = Color(0x661F1B1A);

  // Status pairs: background / text.
  static const placedBg = Color(0xFFFFF1CF);
  static const placedFg = Color(0xFF6B4A00);
  static const confirmedBg = Color(0xFFE4EEF9);
  static const confirmedFg = Color(0xFF1D4E89);
  // Out for delivery is purple, so only a new order is red.
  static const outBg = Color(0xFFEFE7FA);
  static const outFg = Color(0xFF4F2E87);
  static const deliveredBg = Color(0xFFE3F4E8);
  static const deliveredFg = Color(0xFF1B6B3A);
  static const cancelledBg = Color(0xFFF6F3F2);
  static const cancelledFg = Color(0xFF5E5653);

  /// Admin: a new order (Placed) is the only red card. Its chip is filled.
  static const newOrderBg = primaryContainer;
  static const newOrderFg = primary;
  static const onNewOrderChip = onPrimary;

  /// Admin: the order open beside the list has a dark outline, not red.
  static const selectedOutline = text;

  /// Last 7 days: the other days are a soft red, today is [primary].
  static const chartSoft = Color(0xFFF0B5AB);

  /// Filled rating stars: at least 3:1 against white, like other icons.
  static const star = Color(0xFFA86F00);

  // Footer: dark band at the bottom of customer pages.
  static const footer = text;
  static const onFooter = Color(0xFFFFFFFF);
  static const footerLink = Color(0xFFD9D1CE);
  static const footerDivider = Color(0xFF3A3432);

  /// Soft background and strong foreground pairs for shops without a photo.
  /// The same shop always gets the same pair (chosen from its id).
  static const shopPairs = [
    (bg: Color(0xFFFDE7E3), fg: Color(0xFF7A1A0D)),
    (bg: Color(0xFFFFF1CF), fg: Color(0xFF6B4A00)),
    (bg: Color(0xFFE3F4E8), fg: Color(0xFF1B6B3A)),
    (bg: Color(0xFFE4EEF9), fg: Color(0xFF1D4E89)),
  ];
}

/// The spacing scale: 4, 8, 12, 16, 24, 32, 48. No other values.
abstract final class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  // The page rhythm, named so every page uses the same values.
  static const double titleToContent = l;
  static const double betweenSections = xxl;
  static const double sectionTitleToContent = m;
  static const double cardPadding = l;
  static const double iconToText = s;
  static const double fieldToField = l;

  /// Gap between cards: 12 on phones, 16 on larger screens.
  static double betweenCards(double width) => width < Breakpoints.medium ? m : l;

  /// Side margin: 16 on phones, 24 above.
  static double pageMargin(double width) => width < Breakpoints.medium ? l : xl;
}

/// Corner radii.
abstract final class Radii {
  static const double input = 12;
  static const double smallImage = 12;
  static const smallImageAll = BorderRadius.all(Radius.circular(smallImage));
  static const double card = 16;
  static const double dialog = 24;
  static const double hero = 24;
  static const double tile = 20;
  static const double pill = 999;
  static const double search = 28;

  static const inputAll = BorderRadius.all(Radius.circular(input));
  static const cardAll = BorderRadius.all(Radius.circular(card));
  static const dialogAll = BorderRadius.all(Radius.circular(dialog));
  static const pillAll = BorderRadius.all(Radius.circular(pill));
}

/// Fixed sizes.
abstract final class Sizes {
  /// Touch area on touch screens, for every button size.
  static const double touch = 48;

  // Button heights (section 17): small 36, normal 40, main 48.
  static const double buttonSmall = 36;
  static const double buttonNormal = 40;
  static const double mainButton = 48;
  static const double buttonPadSmall = 14;

  /// See shops in the hero's white bar: the Small button with a little more room.
  static const double heroButtonPad = 16;

  /// Below this width a form's bar puts Delete under the other buttons.
  static const double formBarStack = 480;

  /// Height of a page's bar of buttons, kept free for the "Saved" message.
  static const double formBarHeight = buttonNormal + Space.m * 2;
  static const double buttonPadNormal = 20;
  static const double buttonPadMain = 24;

  /// Top navigation pills and chips.
  static const double navPill = 36;
  static const double navPillPad = 14;

  /// Admin side menu rows.
  static const double adminMenuRow = 44;

  /// Text fields.
  static const double field = 48;
  static const double icon = 24;

  static const double iconInButton = 20;
  static const double iconSmall = 20;
  static const double iconLarge = 48;
  static const double menuItemImage = 96;
  static const double menuItemImagePhone = 72;

  // Photo upload: the crop frame, the smallest good photo and the previews.
  static const double cropFrame = 360;
  static const double photoMin = 800;
  static const double cropPreviewCard = 120;
  static const double cropPreviewItem = 56;

  /// Shop page photo, a square beside the name.
  static const double shopPhoto = 128;
  static const double shopPhotoPhone = 88;
  static const double logoInWordmark = 32;
  static const double wordmarkText = 22;
  static const double border = 1;
  static const double focusRing = 2;
  static const double chipHeight = 36;
  static const double spinner = 20;
  static const double spinnerStroke = 2;
  static const double formMaxWidth = 560;
  static const double readingMaxWidth = 680;
  static const double noticeMaxWidth = 480;
  static const double customerMaxWidth = 1200;
  static const double adminMaxWidth = 1400;
  static const double cartPanelWidth = 360;
  static const double floatingBarWidth = 400;

  /// The floating Call button on phone pages (v2.0 section 8).
  static const double callFab = 56;

  /// Items from a file: the preview table (v2.0 section 9).
  static const double importDialogWidth = 1100;

  /// The new order banner that floats over admin pages.
  static const double bannerMaxWidth = 640;

  /// The menu of an admin filter chip.
  static const double menuChipWidth = 280;

  /// Dashboard: the two-column layout from this content width, the right
  /// column, the switches, a live order row and the small count badges.
  static const double dashboardWide = 960;
  static const double dashboardSide = 320;
  static const double dashboardSwitches = 460;
  static const double liveRowLead = 132;
  static const double liveRowButton = 180;
  static const double liveRowMin = 560;
  static const double countBadge = 20;
  static const double chip = 36;
  static const double chartBar = 28;

  /// The item form beside the Items list on computers.
  static const double sideSheetWidth = 480;
  static const double addItemDialog = 400;

  /// The price edited in place in the Items list.
  static const double priceField = 140;
  static const double menuChipMaxHeight = 480;

  /// The dark outline of the admin order that is open beside the list.
  static const double selectedOutline = 2;

  /// The coloured bar on the left of an admin order card.
  static const double statusBar = 6;
  static const double adminListWidth = 420;
  static const double railWidth = 80;
  static const double sideNavWidth = 256;
  static const double sideNavRow = 44;

  /// The label of a side menu row: the width less the padding and symbol.
  static const double sideNavLabel = sideNavWidth - 2 * 12 - 2 * 16 - 20 - 12;
  static const double timelineDot = 24;
  static const double timelineLine = 2;
  static const double skeletonLine = 12;
  static const double bannerImageAspect = 16 / 9;
  static const double headerImageAspect = 21 / 9;

  // Home
  static const double heroMaxPhone = 440;
  static const double heroTile = 96;
  static const double heroTilePhone = 52;
  static const double heroTileIcon = 48;
  static const double heroTileIconPhone = 28;
  static const double shopCardImage = 120;
  static const double shopHeaderMax = 160;
  static const double shopHeaderPhone = 120;
  static const double shopLetter = 44;
  static const double shopLetterSmall = 32;
  static const double shopSmallBelow = 100;
  static const double shopTinyBelow = 72;
  static const double breadcrumb = 32;
  static const double stepDot = 28;
  static const double orderThumb = 56;
  static const double activeThumb = 48;
  static const double ordersTwoColumns = 960;
  static const double ordersSide = 360;

  /// Cart panel height without items (title, shop, Deliver to, bill,
  /// Checkout), one item line, and one notice: to tell if 2 items fit.
  static const double cartPanelFixed = 380;
  static const double cartLineEstimate = 125;
  static const double noticeEstimate = 72;
  static const double stepIcon = 40;
  static const double pickCardWidth = 220;
  static const double pickImage = 120;
  static const double itemSheetImage = 200;

  /// The errand receipt photo on tracking and admin (v2.0).
  static const double receiptThumb = 160;
  static const double footerColumn = 200;
  static const double footerFiveColumns = 1000;

  static const double footerLink = 32;
}

/// Layout widths. Design at 360 first.
abstract final class Breakpoints {
  static const double medium = 600;
  static const double expanded = 840;
  static const double large = 1200;

  /// Below this width a list row puts its buttons on a second line.
  static const double compactRow = 480;
}

/// Motion: 150 to 250 ms with standard Material easing.
abstract final class Motion {
  static const fast = Duration(milliseconds: 150);

  /// The Home hero changes slide this often, with a slide this long (v2.0 section 1).
  static const heroEvery = Duration(seconds: 6);
  static const heroSlide = Duration(milliseconds: 300);
  static const normal = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 250);
  static const snackbar = Duration(seconds: 4);

  /// Send out and Mark delivered can be undone this long.
  static const undoWindow = Duration(seconds: 8);

  /// One beat of a new order card's border; it beats 3 times, then stays.
  static const pulse = Duration(milliseconds: 450);

  /// Loading shimmer: one sweep every 1.4 s, shown only after 200 ms.
  static const shimmer = Duration(milliseconds: 1400);
  static const loadingDelay = Duration(milliseconds: 200);

  /// After a filter change the old list stays, faded, for this long before
  /// the shimmer shows.
  static const filterDelay = Duration(milliseconds: 300);

  /// Never an endless shimmer: after this, show the error with Try again.
  static const loadTimeout = Duration(seconds: 10);
  static const curve = Curves.easeInOutCubicEmphasized;
  static const standard = Curves.easeInOut;

  static Duration of(BuildContext context, Duration d) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

/// Soft shadow for sticky bars, menus, sheets and dialogs only.
abstract final class Shadows {
  static const soft = [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 4))];
  static const softUp = [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, -4))];
  static const double elevation = 3;
}

/// The eight allowed text styles.
abstract final class AppText {
  static const fontFamily = 'GoogleSansFlex';
  static const fallback = ['Roboto', 'Arial', 'sans-serif'];
  static const _tabular = [FontFeature.tabularFigures()];

  static const display = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
    fontFeatures: _tabular,
  );
  static const headline = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
  static const title = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
  static const itemTitle = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
    color: AppColors.text,
  );
  static const body = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
    color: AppColors.text,
  );
  static const bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
  );
  static const label = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: AppColors.text,
  );
  static const caption = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
  );

  /// Main buttons only: 15 / 500.
  static const button = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w500,
    color: AppColors.text,
  );

  /// Home hero headline only: 48 / 56 on large screens, 32 / 40 on phones.
  static const heroLarge = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 48,
    height: 56 / 48,
    fontWeight: FontWeight.w700,
    color: AppColors.onPrimary,
  );
  static const heroSmall = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w700,
    color: AppColors.onPrimary,
  );
  static TextStyle hero(double width) => width >= Breakpoints.expanded ? heroLarge : heroSmall;

  /// Wordmark only: "FattaFat" at 22 / 700.
  static const wordmark = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fallback,
    fontSize: Sizes.wordmarkText,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );

  /// Adds tabular figures for prices and tables.
  static TextStyle tabular(TextStyle s) => s.copyWith(fontFeatures: _tabular);
}
