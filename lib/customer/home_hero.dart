import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/store_banner.dart';
import 'location_bar.dart';

typedef _Tile = (IconData icon, Color bg, Color fg);

/// One slide of the hero: its colours, words, button and tiles.
class _Slide {
  const _Slide({
    required this.bg,
    required this.fg,
    required this.title,
    required this.text,
    required this.button,
    required this.buttonBg,
    required this.buttonFg,
    required this.onTap,
    required this.tiles,
  });
  final Color bg;
  final Color fg;
  final String title;
  final String text;
  final String button;
  final Color buttonBg;
  final Color buttonFg;
  final VoidCallback onTap;

  /// Six tiles: the first three on phones (square, wide, square), all six on computers.
  final List<_Tile> tiles;
}

/// The Home hero (v2.0 section 1): up to three slides, changing every 6 seconds.
/// It stops for good after a swipe, a dot, an arrow key or Pause. It waits while a finger,
/// the mouse or keyboard focus is on it, while the tab is hidden and while it is off screen.
/// With reduced motion it never moves by itself. All slides have the height of the tallest.
class HomeHero extends ConsumerStatefulWidget {
  const HomeHero({
    super.key,
    required this.status,
    required this.onSeeShops,
    required this.onParcel,
    required this.onErrand,
  });
  final StoreStatus? status;
  final VoidCallback onSeeShops;
  final VoidCallback onParcel;
  final VoidCallback onErrand;

  @override
  ConsumerState<HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends ConsumerState<HomeHero> with WidgetsBindingObserver {
  final _pages = PageController();
  Timer? _timer;
  int _index = 0;

  /// Swipe, dot, arrow key or Pause: no more automatic changes on this visit (Play starts them again).
  bool _stopped = false;
  bool _hovered = false;
  bool _focused = false;
  int _fingers = 0;
  bool _tabHidden = false;
  bool _offScreen = false;
  bool _animating = false;
  ScrollPosition? _scroll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(Motion.heroEvery, (_) => _tick());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pos = Scrollable.maybeOf(context)?.position;
    if (pos != _scroll) {
      _scroll?.removeListener(_scrolled);
      _scroll = pos?..addListener(_scrolled);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll?.removeListener(_scrolled);
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _tabHidden = state != AppLifecycleState.resumed;

  void _scrolled() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return;
    // Off screen once its bottom edge has scrolled above the top of the window.
    _offScreen = box.localToGlobal(Offset.zero).dy + box.size.height <= 0;
  }

  List<_Slide> _slides(StoreStatus? s) {
    final rates = s?.rates ?? Rates.defaults;
    return [
      _Slide(
        bg: AppColors.primary,
        fg: AppColors.onPrimary,
        title: S.heroTitle,
        // While customers can't order, the v1.5 line says why.
        text: (s == null ? null : storeMessage(s).line) ?? S.heroText,
        button: S.seeShops,
        buttonBg: AppColors.surface,
        buttonFg: AppColors.primary,
        onTap: widget.onSeeShops,
        tiles: const [
          (AppIcons.lunch, AppColors.accent, AppColors.onAccent),
          (AppIcons.rider, AppColors.surface, AppColors.primary),
          (AppIcons.bakery, AppColors.primaryPressed, AppColors.onPrimary),
          (AppIcons.ramen, AppColors.primaryPressed, AppColors.onPrimary),
          (AppIcons.store, AppColors.primaryContainer, AppColors.primaryPressed),
          (AppIcons.pizza, AppColors.accent, AppColors.onAccent),
        ],
      ),
      if (rates.parcelOn)
        _Slide(
          bg: AppColors.accent,
          fg: AppColors.onAccent,
          title: S.hero2Title,
          text: S.hero2Text,
          button: S.sendParcel,
          buttonBg: AppColors.text,
          buttonFg: AppColors.surface,
          onTap: widget.onParcel,
          tiles: const [
            (AppIcons.locationOn, AppColors.surface, AppColors.primary),
            (AppIcons.rider, AppColors.text, AppColors.accent),
            (AppIcons.parcel, AppColors.surface, AppColors.primary),
            (AppIcons.parcel, AppColors.text, AppColors.accent),
            (AppIcons.store, AppColors.surface, AppColors.primary),
            (AppIcons.locationOn, AppColors.surface, AppColors.primary),
          ],
        ),
      if (rates.errandOn)
        _Slide(
          bg: AppColors.text,
          fg: AppColors.surface,
          title: S.hero3Title,
          text: S.hero3Text,
          button: S.buyForMe,
          buttonBg: AppColors.accent,
          buttonFg: AppColors.onAccent,
          onTap: widget.onErrand,
          tiles: const [
            (AppIcons.checklist, AppColors.accent, AppColors.onAccent),
            (AppIcons.errand, AppColors.primary, AppColors.onPrimary),
            (AppIcons.bag, AppColors.surface, AppColors.primary),
            (AppIcons.store, AppColors.surface, AppColors.primary),
            (AppIcons.checklist, AppColors.accent, AppColors.onAccent),
            (AppIcons.errand, AppColors.primary, AppColors.onPrimary),
          ],
        ),
    ];
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _tick() {
    if (!mounted || _stopped || _hovered || _focused || _fingers > 0 || _tabHidden || _offScreen || _reduced) return;
    final n = _slides(widget.status).length;
    if (n < 2) return;
    _go((_index + 1) % n, user: false);
  }

  Future<void> _go(int i, {required bool user}) async {
    if (user) setState(() => _stopped = true);
    if (!_pages.hasClients) return;
    _animating = true;
    if (_reduced) {
      _pages.jumpToPage(i);
    } else {
      await _pages.animateToPage(i, duration: Motion.heroSlide, curve: Motion.standard);
    }
    _animating = false;
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final n = _slides(widget.status).length;
    if (n < 2) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
      _go((_index + 1) % n, user: true);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _go((_index - 1 + n) % n, user: true);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides(widget.status);
    if (_index >= slides.length) _index = 0;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.expanded;
    final current = slides[_index];

    Widget slideBody(_Slide s, {required bool interactive}) => _SlideBody(
      slide: s,
      status: widget.status,
      wide: wide,
      width: width,
      showControls: slides.length > 1,
      interactive: interactive,
    );

    final controls = slides.length < 2
        ? null
        : _Controls(
            count: slides.length,
            index: _index,
            color: current.fg,
            playing: !_stopped,
            showPause: !_reduced,
            onDot: (i) => _go(i, user: true),
            onPause: () => setState(() => _stopped = !_stopped),
            spread: !wide,
          );

    return Semantics(
      container: true,
      label: S.heroLabel,
      explicitChildNodes: true,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (f) => _focused = f,
        onKeyEvent: _key,
        child: MouseRegion(
          onEnter: (_) => _hovered = true,
          onExit: (_) => _hovered = false,
          child: Listener(
            onPointerDown: (e) {
              if (e.kind == PointerDeviceKind.touch) _fingers++;
            },
            onPointerUp: (e) {
              if (e.kind == PointerDeviceKind.touch && _fingers > 0) _fingers--;
            },
            onPointerCancel: (e) {
              if (e.kind == PointerDeviceKind.touch && _fingers > 0) _fingers--;
            },
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.heroSlide),
              decoration: BoxDecoration(
                color: current.bg,
                borderRadius: const BorderRadius.all(Radius.circular(Radii.hero)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  // Every slide, invisible, so the hero takes the height of the tallest one.
                  for (final s in slides)
                    ExcludeSemantics(
                      child: Visibility(
                        visible: false,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: slideBody(s, interactive: false),
                      ),
                    ),
                  Positioned.fill(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (i) => setState(() {
                        _index = i;
                        // A change the customer made by swiping stops the slides for good.
                        if (!_animating) _stopped = true;
                      }),
                      children: [
                        for (final (i, s) in slides.indexed)
                          ColoredBox(
                            color: s.bg,
                            child: ExcludeSemantics(
                              excluding: i != _index,
                              child: slideBody(s, interactive: i == _index),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (controls != null)
                    Positioned(
                      left: wide ? Space.xxxl : Space.l,
                      right: wide ? null : Space.l,
                      bottom: wide ? Space.xxxl : Space.m,
                      child: controls,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideBody extends ConsumerWidget {
  const _SlideBody({
    required this.slide,
    required this.status,
    required this.wide,
    required this.width,
    required this.showControls,
    required this.interactive,
  });
  final _Slide slide;
  final StoreStatus? status;
  final bool wide;
  final double width;
  final bool showControls;
  final bool interactive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = slide;
    final loc = ref.watch(deliveryLocationProvider);
    final buttons = Wrap(
      spacing: Space.m,
      runSpacing: Space.s,
      children: [
        AppButton(
          label: s.button,
          background: s.buttonBg,
          foreground: s.buttonFg,
          touch48: true,
          onPressed: interactive ? s.onTap : null,
        ),
        // Computers: the location is the outlined button in the hero.
        if (wide)
          AppButton(
            kind: AppButtonKind.outlined,
            label: loc == null ? S.setYourLocation : placeName(loc),
            icon: AppIcons.locationOn,
            semanticLabel: loc == null ? S.setLocationForFees : S.deliverToPlace(placeName(loc)),
            foreground: s.fg,
            touch48: true,
            onPressed: interactive ? () => openLocationPicker(context, ref) : null,
          ),
      ],
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (status != null) StatusPill(status: status!),
        SizedBox(height: wide ? Space.xl : Space.l),
        Semantics(
          header: true,
          container: true,
          child: Text(s.title, style: AppText.hero(width).copyWith(color: s.fg)),
        ),
        SizedBox(height: wide ? Space.m : Space.s),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth - Space.xxxl),
          child: Text(s.text, style: (wide ? AppText.body : AppText.bodySmall).copyWith(color: s.fg)),
        ),
        SizedBox(height: wide ? Space.xl : Space.l),
        buttons,
      ],
    );
    // Room under the slide for the dots and Pause, which stay in place.
    final controlsRoom = showControls ? Sizes.touch : 0.0;
    if (wide) {
      return Padding(
        padding: const EdgeInsets.all(Space.xxxl),
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: Padding(
                padding: EdgeInsets.only(bottom: controlsRoom + Space.m),
                child: text,
              ),
            ),
            const SizedBox(width: Space.xl),
            Expanded(flex: 9, child: _Tiles(tiles: s.tiles, compact: false)),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.m + controlsRoom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          text,
          const SizedBox(height: Space.l),
          _Tiles(tiles: s.tiles, compact: true),
        ],
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.tiles, required this.compact});
  final List<_Tile> tiles;
  final bool compact;

  Widget _tile(_Tile t, {int flex = 1}) {
    final (icon, bg, fg) = t;
    return Expanded(
      flex: flex,
      child: Container(
        height: compact ? Sizes.heroTilePhone : Sizes.heroTile,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(compact ? Radii.input : Radii.tile)),
        child: Icon(icon, fill: 1, color: fg, size: compact ? Sizes.heroTileIconPhone : Sizes.heroTileIcon),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(width: Space.m, height: Space.m);
    return ExcludeSemantics(
      child: compact
          ? Row(children: [_tile(tiles[0]), gap, _tile(tiles[1], flex: 2), gap, _tile(tiles[2])])
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [_tile(tiles[0]), gap, _tile(tiles[1], flex: 2), gap, _tile(tiles[2])]),
                gap,
                Row(children: [_tile(tiles[3]), gap, _tile(tiles[4]), gap, _tile(tiles[5], flex: 2)]),
              ],
            ),
    );
  }
}

/// Dots (one per slide, each labelled "Slide 2 of 3") and Pause / Play.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.count,
    required this.index,
    required this.color,
    required this.playing,
    required this.showPause,
    required this.onDot,
    required this.onPause,
    this.spread = false,
  });

  /// Phones: dots on the left, Pause on the right.
  final bool spread;
  final int count;
  final int index;
  final Color color;
  final bool playing;
  final bool showPause;
  final ValueChanged<int> onDot;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final dots = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: i == index,
            label: S.slideOf(i + 1, count),
            child: InkResponse(
              onTap: () => onDot(i),
              radius: Sizes.touch / 2,
              child: ExcludeSemantics(
                child: SizedBox(
                  width: Sizes.touch * 0.6,
                  height: Sizes.touch,
                  child: Center(
                    child: AnimatedContainer(
                      duration: Motion.of(context, Motion.fast),
                      width: i == index ? Space.l : Space.s,
                      height: Space.s - 2,
                      decoration: BoxDecoration(
                        color: i == index ? color : color.withValues(alpha: 0.45),
                        borderRadius: Radii.pillAll,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return Row(
      mainAxisSize: spread ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: spread ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
      children: [
        dots,
        if (!spread) const SizedBox(width: Space.s),
        if (showPause)
          IconButton(
            onPressed: onPause,
            tooltip: playing ? S.pauseSlides : S.playSlides,
            icon: Icon(playing ? AppIcons.pause : AppIcons.play, color: color, fill: 1),
          ),
      ],
    );
  }
}

/// Open, closed or no rider: on every slide.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});
  final StoreStatus status;

  @override
  Widget build(BuildContext context) {
    final m = storeMessage(status);
    final fg = status.ordering == Ordering.open ? AppColors.deliveredFg : AppColors.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xs + 2),
      decoration: const BoxDecoration(color: AppColors.surface, borderRadius: Radii.pillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(m.icon, fill: 1, size: Sizes.iconSmall - 4, color: fg),
          const SizedBox(width: Space.s),
          Flexible(
            child: Text(m.label, style: AppText.caption.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}
