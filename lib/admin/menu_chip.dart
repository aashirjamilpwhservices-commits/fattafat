import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../widgets/app_button.dart';

/// One choice in a [MenuChip]. A [dividerBefore] draws a line above it.
class MenuChoice<T> {
  const MenuChoice(this.value, this.label, {this.icon, this.count, this.dividerBefore = false}) : header = false;

  /// A title above a group of choices, such as a shop type. Not a choice.
  const MenuChoice.header(this.value, this.label) : icon = null, count = null, dividerBefore = true, header = true;

  final T value;
  final String label;
  final IconData? icon;
  final int? count;
  final bool dividerBefore;
  final bool header;
}

/// The choices that match a search, keeping each group's title.
List<MenuChoice<T>> _matching<T>(List<MenuChoice<T>> all, String q) {
  final t = q.trim().toLowerCase();
  if (t.isEmpty) return all;
  final out = <MenuChoice<T>>[];
  MenuChoice<T>? header;
  for (final c in all) {
    if (c.header) {
      header = c;
    } else if (c.label.toLowerCase().contains(t)) {
      if (header != null) {
        out.add(header);
        header = null;
      }
      out.add(c);
    }
  }
  return out;
}

/// A filter chip that opens its choices: "All orders ▾". The Material menu
/// on computers, a bottom sheet on phones; one tap chooses and closes it.
/// It turns soft red when its value isn't the default.
/// The same chip is used on every admin list.
class MenuChip<T> extends StatefulWidget {
  const MenuChip({
    super.key,
    required this.icon,
    required this.value,
    required this.choices,
    required this.onSelected,
    required this.isDefault,
    this.label,
    this.searchHint,
  });

  final IconData icon;
  final T value;
  final List<MenuChoice<T>> choices;
  final ValueChanged<T> onSelected;
  final bool isDefault;

  /// What the chip says; the chosen choice's label without it.
  final String? label;

  /// With more than 10 choices, a search field at the top of the menu.
  final String? searchHint;

  bool get _searchable => searchHint != null && choices.where((c) => !c.header).length > 10;

  @override
  State<MenuChip<T>> createState() => _MenuChipState<T>();
}

class _MenuChipState<T> extends State<MenuChip<T>> {
  final _menu = MenuController();
  final _search = TextEditingController();
  bool _open = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _searchField(VoidCallback changed) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, Space.s),
    child: TextField(
      controller: _search,
      autofocus: true,
      onChanged: (_) => changed(),
      decoration: InputDecoration(hintText: widget.searchHint, prefixIcon: const Icon(AppIcons.search), isDense: true),
    ),
  );

  List<Widget> _tiles(List<MenuChoice<T>> list, void Function(MenuChoice<T>) pick, {double? width}) => [
    for (final c in list) ...[
      if (c.dividerBefore) const Divider(height: Space.s),
      if (c.header)
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.xs),
          child: Semantics(header: true, child: Text(c.label, style: AppText.caption)),
        )
      else
        SizedBox(
          width: width,
          child: _ChoiceTile(choice: c, selected: c.value == widget.value, onTap: () => pick(c)),
        ),
    ],
  ];

  String get _label =>
      widget.label ??
      widget.choices.firstWhere((c) => c.value == widget.value, orElse: () => widget.choices.first).label;

  Future<void> _sheet() async {
    setState(() => _open = true);
    _search.clear();
    final picked = await showModalBottomSheet<MenuChoice<T>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: widget._searchable,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: Space.l),
              children: [
                if (widget._searchable) _searchField(() => setSheet(() {})),
                ..._tiles(_matching(widget.choices, _search.text), (c) => Navigator.of(context).pop(c)),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() => _open = false);
    if (picked != null) widget.onSelected(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
    final active = !widget.isDefault;
    final fg = active ? AppColors.onPrimaryContainer : AppColors.text;
    final chip = Semantics(
      button: true,
      expanded: _open,
      child: Material(
        color: active ? AppColors.primaryContainer : AppColors.surface,
        shape: StadiumBorder(side: BorderSide(color: active ? AppColors.primaryContainer : AppColors.outline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (phone) {
              _sheet();
            } else if (_menu.isOpen) {
              _menu.close();
            } else {
              _menu.open();
            }
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: isTouchPlatform(context) ? Sizes.touch : Sizes.buttonNormal),
            child: Padding(
              padding: const EdgeInsets.only(left: Space.m, right: Space.s),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: Sizes.iconInButton, color: fg),
                  const SizedBox(width: Space.s),
                  Flexible(
                    child: Text(
                      _label,
                      style: AppText.label.copyWith(color: fg),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: Space.xs),
                  Icon(_open ? AppIcons.dropUp : AppIcons.dropDown, color: fg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (phone) return chip;
    return MenuAnchor(
      controller: _menu,
      onOpen: () => setState(() {
        _open = true;
        _search.clear();
      }),
      onClose: () => setState(() => _open = false),
      alignmentOffset: const Offset(0, Space.xs),
      menuChildren: [
        StatefulBuilder(
          builder: (context, setMenu) => ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: Sizes.menuChipMaxHeight, maxWidth: Sizes.menuChipWidth),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget._searchable) _searchField(() => setMenu(() {})),
                  ..._tiles(_matching(widget.choices, _search.text), (c) {
                    _menu.close();
                    widget.onSelected(c.value);
                  }, width: Sizes.menuChipWidth),
                ],
              ),
            ),
          ),
        ),
      ],
      child: chip,
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.choice, required this.selected, required this.onTap});
  final MenuChoice<Object?> choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onPrimaryContainer : AppColors.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Material(
        color: selected ? AppColors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.input),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.input),
          onTap: onTap,
          child: Semantics(
            selected: selected,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.touch),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Row(
                  children: [
                    Icon(selected ? AppIcons.check : choice.icon, size: Sizes.iconInButton, color: fg),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Text(choice.label, style: AppText.body.copyWith(color: fg)),
                    ),
                    if (choice.count != null)
                      Text('${choice.count}', style: AppText.tabular(AppText.bodySmall.copyWith(color: fg))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Clear" beside the chips, when any of them isn't the default.
class ClearFiltersButton extends StatelessWidget {
  const ClearFiltersButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AppButton.text(label: S.clear, onPressed: onPressed);
}
