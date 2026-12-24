import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A sliver [menu] with a box [panel] beside it on the right, such as the
/// cart beside a shop's items.
///
/// The panel's height depends only on its content and the window, never on
/// the scroll position. While the menu scrolls, the panel stays [stick] below
/// the top of the window; when the end of the menu reaches it, the whole panel
/// moves up together with the page. The menu area is always at least as tall
/// as the panel. Everything is worked out during layout, in the same frame as
/// the scroll, so nothing jumps.
class SliverSidePanel extends SlottedMultiChildRenderObjectWidget<SidePanelSlot, RenderObject> {
  const SliverSidePanel({
    super.key,
    required this.menu,
    required this.panel,
    required this.panelWidth,
    required this.gap,
    required this.panelTop,
    required this.stick,
    required this.bottomRoom,
  });

  /// A sliver.
  final Widget menu;

  /// A box; it gets at most the window height less [panelTop] and [bottomRoom].
  final Widget panel;
  final double panelWidth;

  /// Space between the menu and the panel.
  final double gap;

  /// Where the panel starts, from the top of this sliver.
  final double panelTop;

  /// Distance from the top of the window while the panel is stuck.
  final double stick;

  /// Space kept free below the panel inside the window.
  final double bottomRoom;

  @override
  Iterable<SidePanelSlot> get slots => SidePanelSlot.values;

  @override
  Widget? childForSlot(SidePanelSlot slot) => switch (slot) {
    SidePanelSlot.menu => menu,
    SidePanelSlot.panel => panel,
  };

  @override
  RenderSliverSidePanel createRenderObject(BuildContext context) =>
      RenderSliverSidePanel(panelWidth: panelWidth, gap: gap, panelTop: panelTop, stick: stick, bottomRoom: bottomRoom);

  @override
  void updateRenderObject(BuildContext context, RenderSliverSidePanel renderObject) {
    renderObject
      ..panelWidth = panelWidth
      ..gap = gap
      ..panelTop = panelTop
      ..stick = stick
      ..bottomRoom = bottomRoom;
  }
}

enum SidePanelSlot { menu, panel }

class RenderSliverSidePanel extends RenderSliver with SlottedContainerRenderObjectMixin<SidePanelSlot, RenderObject> {
  RenderSliverSidePanel({
    required double panelWidth,
    required double gap,
    required double panelTop,
    required double stick,
    required double bottomRoom,
  }) : _panelWidth = panelWidth, // ignore: prefer_initializing_formals
       _gap = gap, // ignore: prefer_initializing_formals
       _panelTop = panelTop, // ignore: prefer_initializing_formals
       _stick = stick, // ignore: prefer_initializing_formals
       _bottomRoom = bottomRoom; // ignore: prefer_initializing_formals

  double _panelWidth, _gap, _panelTop, _stick, _bottomRoom;

  set panelWidth(double v) => _set(_panelWidth, v, () => _panelWidth = v);
  set gap(double v) => _set(_gap, v, () => _gap = v);
  set panelTop(double v) => _set(_panelTop, v, () => _panelTop = v);
  set stick(double v) => _set(_stick, v, () => _stick = v);
  set bottomRoom(double v) => _set(_bottomRoom, v, () => _bottomRoom = v);

  void _set(double old, double v, VoidCallback apply) {
    if (old == v) return;
    apply();
    markNeedsLayout();
  }

  RenderSliver? get _menu => childForSlot(SidePanelSlot.menu) as RenderSliver?;
  RenderBox? get _panel => childForSlot(SidePanelSlot.panel) as RenderBox?;

  /// The panel's top, in this sliver's scroll coordinates.
  double _panelScrollY = 0;

  /// The panel's top, in paint coordinates (0 is the leading visible edge).
  double _panelPaintY = 0;
  double get _panelX => constraints.crossAxisExtent - _panelWidth;

  @override
  void setupParentData(RenderObject child) {
    if (child is RenderSliver) {
      if (child.parentData is! SliverPhysicalParentData) child.parentData = SliverPhysicalParentData();
    } else if (child.parentData is! BoxParentData) {
      child.parentData = BoxParentData();
    }
  }

  @override
  void performLayout() {
    final c = constraints;
    assert(c.axisDirection == AxisDirection.down, 'SliverSidePanel scrolls down only');
    final menu = _menu!, panel = _panel!;
    final menuWidth = math.max(0.0, c.crossAxisExtent - _panelWidth - _gap);
    menu.layout(c.copyWith(crossAxisExtent: menuWidth), parentUsesSize: true);
    final g = menu.geometry!;
    if (g.scrollOffsetCorrection != null) {
      geometry = SliverGeometry(scrollOffsetCorrection: g.scrollOffsetCorrection);
      return;
    }
    (menu.parentData! as SliverPhysicalParentData).paintOffset = Offset.zero;

    // It fits in the window also where it starts, before any scroll.
    final maxHeight = math.max(0.0, c.viewportMainAxisExtent - math.max(_stick, _panelTop) - _bottomRoom);
    panel.layout(
      BoxConstraints(minWidth: _panelWidth, maxWidth: _panelWidth, maxHeight: maxHeight),
      parentUsesSize: true,
    );
    final h = panel.size.height;

    // The menu area is at least as tall as the panel, so a short menu pushes
    // the footer down instead of letting it reach the panel.
    final extent = math.max(g.scrollExtent, _panelTop + h);
    final s = c.scrollOffset;
    _panelScrollY = clampDouble(s + _stick, _panelTop, math.max(_panelTop, extent - h));
    _panelPaintY = _panelScrollY - s;

    final paintExtent = math.max(g.paintExtent, calculatePaintOffset(c, from: 0, to: extent));
    final cacheExtent = math.max(g.cacheExtent, calculateCacheOffset(c, from: 0, to: extent));
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: math.min(paintExtent, c.remainingPaintExtent),
      cacheExtent: math.min(cacheExtent, c.remainingCacheExtent),
      maxPaintExtent: math.max(g.maxPaintExtent, extent),
      hitTestExtent: math.min(paintExtent, c.remainingPaintExtent),
      hasVisualOverflow: true,
    );
  }

  bool get _panelVisible {
    final h = _panel?.size.height ?? 0;
    return _panelPaintY < geometry!.paintExtent && _panelPaintY + h > 0;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final menu = _menu, panel = _panel;
    if (menu != null && menu.geometry!.visible) context.paintChild(menu, offset);
    if (panel != null && _panelVisible) context.paintChild(panel, offset + Offset(_panelX, _panelPaintY));
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    final panel = _panel;
    if (panel != null && _panelVisible) {
      final hit = BoxHitTestResult.wrap(result).addWithPaintOffset(
        offset: Offset(_panelX, _panelPaintY),
        position: Offset(crossAxisPosition, mainAxisPosition),
        hitTest: (r, p) => panel.size.contains(p) && panel.hitTest(r, position: p),
      );
      if (hit) return true;
    }
    final menu = _menu;
    if (menu != null && menu.geometry!.visible && crossAxisPosition < _panelX - _gap) {
      return menu.hitTest(result, mainAxisPosition: mainAxisPosition, crossAxisPosition: crossAxisPosition);
    }
    return false;
  }

  @override
  double childMainAxisPosition(RenderObject child) => child == _panel ? _panelPaintY : 0;

  @override
  double childCrossAxisPosition(RenderObject child) => child == _panel ? _panelX : 0;

  @override
  double? childScrollOffset(RenderObject child) => child == _panel ? _panelScrollY : 0;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    if (child == _panel) transform.translateByDouble(_panelX, _panelPaintY, 0, 1);
  }
}
