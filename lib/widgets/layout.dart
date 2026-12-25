import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import 'breadcrumbs.dart';

/// Card with a 1 px divider border, no shadow, 16 corners and 16 padding.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.cardPadding),
    this.color = AppColors.surface,
    this.borderColor = AppColors.divider,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      container: true,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.cardAll,
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// Section title with optional trailing action. Adds the 12 gap below.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.sectionTitleToContent),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, container: true, child: Text(title, style: AppText.title)),
              if (subtitle != null) Text(subtitle!, style: AppText.bodySmall),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Page title (headline) with optional subtitle and actions.
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.titleToContent),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.m,
      runSpacing: Space.s,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(header: true, container: true, child: Text(title, style: AppText.headline)),
            if (subtitle != null) Text(subtitle!, style: AppText.bodySmall),
          ],
        ),
        if (actions.isNotEmpty) Wrap(spacing: Space.s, runSpacing: Space.s, children: actions),
      ],
    ),
  );
}

/// Horizontal padding that keeps content within [maxWidth], centered,
/// with the page side margin at least.
EdgeInsets pageInsets(double width, double maxWidth, {double top = Space.xl, double bottom = Space.xxl}) {
  final margin = Space.pageMargin(width);
  final side = math.max(margin, (width - maxWidth) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

/// Scrollable page body that owns margins, max width, title and spacing.
///
/// Give [children] for simple pages or [slivers] for long lists.
/// [bottomBar] stays fixed at the bottom with a soft shadow.
/// Gives every [PageScaffold] below it a footer at the end of its scroll.
/// The customer shell provides one; admin pages and checkout don't.
class FooterScope extends InheritedWidget {
  const FooterScope({super.key, required this.footer, required super.child});
  final Widget? footer;

  static Widget? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<FooterScope>()?.footer;

  @override
  bool updateShouldNotify(FooterScope old) => old.footer != footer;
}

/// The floating Call button for phone pages, given by the customer shell; null where a page's
/// main button would be covered (v2.0 section 8).
class CallButtonScope extends InheritedWidget {
  const CallButtonScope({super.key, required this.button, required super.child});
  final Widget? button;

  static Widget? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CallButtonScope>()?.button;

  @override
  bool updateShouldNotify(CallButtonScope old) => old.button != button;
}

/// The footer at the end of a scroll view. On short pages it sits at the
/// bottom of the window instead of floating in the middle.
class SliverFooter extends StatelessWidget {
  const SliverFooter({super.key, required this.footer, this.gap = Space.betweenSections});
  final Widget footer;
  final double gap;

  // Not SliverFillRemaining: that measures its child with intrinsic sizes,
  // which the footer's LayoutBuilder can't give, so long pages lost the footer.
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, c) {
      final left = c.viewportMainAxisExtent - c.precedingScrollExtent;
      return SliverToBoxAdapter(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: left > 0 ? left : 0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: gap),
              footer,
            ],
          ),
        ),
      );
    },
  );
}

class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.children = const [],
    this.slivers,
    this.maxWidth = Sizes.customerMaxWidth,
    this.bottomBar,
    this.controller,
    this.header,
    this.onRefresh,
    this.floating,
    this.breadcrumbs,
  });

  /// "Home › My orders": directly under the header, lined up with the
  /// content, scrolling away with the page.
  final List<(String, String?)>? breadcrumbs;

  /// A slim bar floating at the bottom (full width on phones, bottom right
  /// on larger screens). Space is added after the footer so it never covers
  /// the end of the page.
  final Widget? floating;

  /// Room the floating bar takes, with its margins.
  static const floatingSpace = Sizes.touch + Space.s * 2 + Space.l * 2 + Space.l;

  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final List<Widget>? slivers;
  final double maxWidth;
  final Widget? bottomBar;
  final ScrollController? controller;

  /// Full-width widget above the padded content (such as a header photo).
  final Widget? header;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final insets = pageInsets(c.maxWidth, maxWidth);
        final footer = FooterScope.of(context);
        final phone = c.maxWidth < Breakpoints.medium;
        // On phones the Call button floats above the order bar; room is left for both after the footer.
        final call = phone && bottomBar == null ? CallButtonScope.of(context) : null;
        final endSpace =
            (floating != null ? floatingSpace : 0.0) +
            (call != null ? Sizes.callFab + Space.m + (floating == null ? Space.m : 0) : 0.0);
        Widget scroll = CustomScrollView(
          controller: controller,
          slivers: [
            if (header != null) SliverToBoxAdapter(child: header),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                insets.left,
                breadcrumbs == null ? insets.top : Space.s,
                insets.right,
                slivers == null ? insets.bottom : 0,
              ),
              sliver: SliverList.list(
                children: [
                  if (breadcrumbs != null) ...[Breadcrumbs(parts: breadcrumbs!), const SizedBox(height: Space.s)],
                  if (title != null) PageTitle(title: title!, subtitle: subtitle, actions: actions),
                  ...children,
                ],
              ),
            ),
            if (slivers != null)
              for (final s in slivers!)
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: insets.left),
                  sliver: s,
                ),
            if (slivers != null) SliverToBoxAdapter(child: SizedBox(height: insets.bottom)),
            if (footer != null) SliverFooter(footer: footer, gap: 0),
            if (endSpace > 0)
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: footer != null ? AppColors.footer : Colors.transparent,
                  child: SizedBox(height: endSpace),
                ),
              ),
          ],
        );
        if (onRefresh != null) {
          scroll = RefreshIndicator(onRefresh: onRefresh!, child: scroll);
        }
        if (floating != null || call != null) {
          scroll = Stack(
            children: [
              Positioned.fill(child: FocusTraversalGroup(child: scroll)),
              Positioned(
                left: phone ? insets.left : null,
                right: insets.right,
                bottom: phone ? Space.m : Space.l,
                width: phone ? null : Sizes.floatingBarWidth,
                child: SafeArea(
                  top: false,
                  child: FocusTraversalGroup(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (call != null) Align(alignment: Alignment.centerRight, child: call),
                        if (call != null && floating != null) const SizedBox(height: Space.s),
                        ?floating,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        if (bottomBar == null) return scroll;
        // Two focus groups: Tab goes through the whole page before the bar.
        return Column(
          children: [
            Expanded(child: FocusTraversalGroup(child: scroll)),
            FocusTraversalGroup(
              child: StickyBottomBar(maxWidth: maxWidth, child: bottomBar!),
            ),
          ],
        );
      },
    );
  }
}

/// Bar fixed at the bottom of a page, with a soft shadow.
class StickyBottomBar extends StatelessWidget {
  const StickyBottomBar({super.key, required this.child, this.maxWidth = Sizes.customerMaxWidth});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final insets = pageInsets(c.maxWidth, maxWidth, top: Space.m, bottom: Space.m);
      return DecoratedBox(
        decoration: const BoxDecoration(color: AppColors.surface, boxShadow: Shadows.softUp),
        child: SafeArea(
          top: false,
          child: Padding(padding: insets, child: child),
        ),
      );
    },
  );
}

/// Constrains a form to 560 wide, left aligned within the page.
class FormWidth extends StatelessWidget {
  const FormWidth({super.key, required this.child, this.maxWidth = Sizes.formMaxWidth});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Vertical stack with a fixed gap between children.
class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}

class Spaced extends StatelessWidget {
  const Spaced({
    super.key,
    required this.children,
    this.gap = Space.l,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });
  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: crossAxisAlignment,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
    ],
  );
}

/// Icon followed by text with the 8 gap.
class IconText extends StatelessWidget {
  const IconText({
    super.key,
    required this.icon,
    required this.text,
    this.style = AppText.bodySmall,
    this.color = AppColors.textMuted,
    this.iconSize = Sizes.iconInButton,
  });
  final IconData icon;
  final String text;
  final TextStyle style;
  final Color color;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: Icon(icon, size: iconSize, color: color),
      ),
      const SizedBox(width: Space.iconToText),
      Flexible(
        child: Text(text, style: style.copyWith(color: color)),
      ),
    ],
  );
}

/// Simple label/value row used in bills and detail panels.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({super.key, required this.label, required this.value, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? AppText.itemTitle : AppText.body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: strong ? style : style.copyWith(color: AppColors.textMuted)),
        ),
        const SizedBox(width: Space.l),
        Text(value, style: AppText.tabular(style), textAlign: TextAlign.end),
      ],
    );
  }
}

/// Inline message banner (info, warning or error).
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.text,
    required this.icon,
    this.background = AppColors.surfaceDim,
    this.foreground = AppColors.text,
    this.action,
  });

  const InfoBanner.warning({super.key, required this.text, required this.icon, this.action})
    : background = AppColors.placedBg,
      foreground = AppColors.placedFg;

  const InfoBanner.error({super.key, required this.text, required this.icon, this.action})
    : background = AppColors.primaryContainer,
      foreground = AppColors.onPrimaryContainer;

  const InfoBanner.success({super.key, required this.text, required this.icon, this.action})
    : background = AppColors.deliveredBg,
      foreground = AppColors.deliveredFg;

  final String text;
  final IconData icon;
  final Color background;
  final Color foreground;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: Radii.inputAll),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          runSpacing: Space.s,
          spacing: Space.m,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(icon, color: foreground, size: Sizes.icon),
                ),
                const SizedBox(width: Space.iconToText),
                Flexible(
                  child: Text(text, style: AppText.body.copyWith(color: foreground)),
                ),
              ],
            ),
            ?action,
          ],
        ),
      ),
    ),
  );
}

/// Grid with a fixed number of columns that sizes rows to their content.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, required this.columns, required this.gap});
  final List<Widget> children;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final rowChildren = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) rowChildren.add(SizedBox(width: gap));
        final idx = i + j;
        rowChildren.add(Expanded(child: idx < children.length ? children[idx] : const SizedBox()));
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: rowChildren),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}
